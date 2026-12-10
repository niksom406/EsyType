import AVFoundation
import EsyTypeCore
import Foundation
import os

enum MeetingError: LocalizedError {
    case noModel
    var errorDescription: String? { "Download a speech model in Settings ▸ Models." }
}

/// One EsyMeet session: records "You" and "Others" (MeetingCapture), transcribes each piece in order and saves the
/// transcript as it grows; also the list of past meetings (ADR-34). Audio is never kept. Only stages and counts are logged, never words.
@MainActor @Observable
final class MeetingModel {
    enum State { case idle, recording, paused }

    private(set) var state = State.idle
    private(set) var lines: [MeetingLine] = []
    private(set) var you = LevelHistory(count: 32)
    private(set) var others = LevelHistory(count: 32)
    /// Pieces recorded but not transcribed yet.
    private(set) var waiting = 0
    private(set) var problem: String? { didSet { if let problem { ProblemReport.note(problem) } } }
    /// False before macOS 14.2 or when the system-sound tap couldn't be made.
    private(set) var recordsOthers = true
    private(set) var othersHeard = false
    /// "You" lines left out because they were the speakers' sound heard by the microphone (ADR-33).
    private(set) var echoes = 0
    /// When recording last started or resumed, and the recorded seconds before that.
    private(set) var since: Date?
    private(set) var banked: Double = 0
    /// When the last piece with speech was recorded, for "Meeting finished?" (ADR-41).
    @ObservationIgnored private(set) var lastSpeech: Date?

    /// Saved meetings, newest first, matching `search`; `pastTotal` counts them all.
    private(set) var past: [MeetingRecord] = []
    private(set) var pastTotal = 0
    var search = "" { didSet { reload() } }
    /// The current meeting's saved row, once it has a line.
    private(set) var savedID: Int64?

    /// Set by the app: transcribes one piece (DictationController.transcribeMeetingPiece).
    @ObservationIgnored var transcribe: ([Float]) async throws -> String = { _ in "" }
    /// Set by the app: whether a speech model is installed. Without one, a meeting's audio would be recorded and lost.
    @ObservationIgnored var hasModel: () -> Bool = { true }
    /// Set by the app: the menu-bar icon turns red while this is true.
    @ObservationIgnored var onRecording: (Bool) -> Void = { _ in }
    @ObservationIgnored private var capture: MeetingCapture?
    @ObservationIgnored private let pieces: AsyncStream<(MeetingPiece, Double)>.Continuation
    @ObservationIgnored private var worker: Task<Void, Never>?
    @ObservationIgnored private let store: HistoryStore?
    @ObservationIgnored private var startedAt = Date()
    /// Saves run one after another, so a meeting's row is created once and updated in order.
    @ObservationIgnored private var saving: Task<Void, Never>?
    @ObservationIgnored private var loading: Task<Void, Never>?
    private static let log = Logger(subsystem: "co.uk.esyai.esytype", category: "meeting")

    init(url: URL = HistoryStore.defaultURL) {
        store = try? HistoryStore(url: url)
        if store == nil { problem = "Past meetings couldn’t be opened, so meetings aren’t being saved." }
        let (stream, continuation) = AsyncStream.makeStream(of: (MeetingPiece, Double).self)
        pieces = continuation
        // One piece at a time, in the order recorded.
        worker = Task { [weak self] in
            for await (piece, offset) in stream {
                guard let self else { return }
                do {
                    let text = try await self.transcribe(piece.samples)
                    Self.log.notice("Piece transcribed: \(piece.track.rawValue, privacy: .public), \(piece.samples.count / 16_000) s, \(text.isEmpty ? "no words" : "text", privacy: .public)")
                    let start = offset + piece.start
                    if !text.isEmpty { self.insert(MeetingLine(track: piece.track, start: start, end: start + Double(piece.samples.count) / 16_000,
                                                                text: text, levels: MeetingEcho.levels(piece.samples))) }
                } catch {
                    Self.log.error("Meeting piece failed: \(error.localizedDescription, privacy: .public)")
                    self.problem = error.localizedDescription
                }
                self.waiting -= 1
            }
        }
        reload()
    }

    /// History's "Keep history" setting covers meetings too: -1 saves nothing, 0 keeps them forever.
    private static var days: Int { UserDefaults.standard.integer(forKey: Pref.historyDays) }
    var savesMeetings: Bool { store != nil && Self.days >= 0 }

    /// Seconds recorded so far, pauses left out.
    func elapsed(at now: Date) -> Double { banked + (since.map { now.timeIntervalSince($0) } ?? 0) }

    func start() {
        guard state == .idle, waiting <= 0 else { return } // the last meeting's pieces still belong to it
        guard AVCaptureDevice.authorizationStatus(for: .audio) == .authorized else {
            problem = "Allow the microphone in Settings ▸ Permissions, then start again."
            return
        }
        guard hasModel() else { problem = MeetingError.noModel.localizedDescription; return }
        lines = []
        startedAt = Date()
        let previous = saving
        saving = Task { await previous?.value; savedID = nil } // after the last meeting's final save
        banked = 0
        othersHeard = false
        echoes = 0
        problem = nil
        lastSpeech = nil
        resume()
    }

    func resume() {
        guard state != .recording else { return }
        let capture = MeetingCapture()
        capture.microphoneUID = UserDefaults.standard.string(forKey: Pref.microphoneUID) ?? ""
        let offset = banked, pieces = pieces
        capture.onPiece = { piece in
            pieces.yield((piece, offset)) // right away, so the last pieces are queued before shutDown closes the queue
            Task { @MainActor [weak self] in // may land after the worker's -1; the total is right
                self?.waiting += 1
                self?.lastSpeech = Date() // pieces hold speech (ADR-40)
            }
        }
        capture.onLevel = { track, level in
            Task { @MainActor [weak self] in self?.level(level, track) }
        }
        do { try capture.start() } catch {
            Self.log.error("Meeting didn't start: \(error.localizedDescription, privacy: .public)")
            problem = error.localizedDescription
            return
        }
        self.capture = capture
        recordsOthers = capture.recordsOthers
        since = Date()
        state = .recording
        onRecording(true)
        Self.log.notice("Meeting recording (others \(capture.recordsOthers, privacy: .public))")
    }

    /// Stops the microphone and system sound; what was said before the pause is still transcribed.
    func pause() {
        guard state == .recording else { return }
        endCapture()
        state = .paused
        save()
    }

    func stop() {
        guard state != .idle else { return }
        endCapture()
        state = .idle
        save()
        Self.log.notice("Meeting stopped: \(self.lines.count) lines so far, \(self.waiting) pieces waiting")
    }

    /// Quitting: stop recording and finish the pieces already recorded, so whisper isn't running at exit.
    func shutDown() async {
        stop()
        pieces.finish()
        await worker?.value
        await saving?.value
    }

    /// The transcript as plain text: "[0:12] You: …" per line.
    var transcript: String { MeetingRecord.transcript(lines) }

    /// The meeting being recorded or still transcribed: it can't be deleted yet.
    func isLive(_ record: MeetingRecord) -> Bool { record.id == savedID && (state != .idle || waiting > 0) }

    func reload() {
        loading?.cancel()
        let search = search, days = Self.days
        loading = Task {
            guard let store else { return }
            if days > 0 { try? await store.deleteMeetings(olderThan: Date.now.addingTimeInterval(-Double(days) * 86_400)) }
            let found = (try? await store.meetings(search: search)) ?? []
            let all = search.isEmpty ? found.count : (try? await store.meetings().count) ?? found.count
            if !Task.isCancelled { (past, pastTotal) = (found, all) } // a newer search may have started
        }
    }

    func rename(_ record: MeetingRecord, to title: String) {
        change { try await $0.renameMeeting(id: record.id, title: title.trimmingCharacters(in: .whitespacesAndNewlines)) }
    }

    func delete(_ record: MeetingRecord) { change { try await $0.deleteMeeting(id: record.id) } }

    /// Settings ▸ Delete All Data. A meeting still recording is saved again from its next line.
    func deleteAllPast() { change { try await $0.deleteAllMeetings(); self.savedID = nil } }

    private func change(_ work: @escaping @MainActor (HistoryStore) async throws -> Void) {
        guard let store else { return }
        let previous = saving
        saving = Task {
            await previous?.value
            do { try await work(store) } catch {
                Self.log.error("Past meetings: \(error.localizedDescription, privacy: .public)")
                problem = "Past meetings couldn’t be updated. Copy the transcript to keep it."
            }
            reload()
        }
    }

    /// Saves the transcript when it gets its first line, after every change, and on Pause and Stop.
    private func save() {
        guard savesMeetings, !lines.isEmpty else { return }
        let lines = lines, seconds = elapsed(at: Date()), date = startedAt
        change { store in
            if let id = self.savedID { try await store.updateMeeting(id: id, seconds: seconds, lines: lines) }
            else { self.savedID = try await store.addMeeting(at: date, seconds: seconds, lines: lines) }
        }
    }

    private func endCapture() {
        capture?.stop() // sends the last pieces
        capture = nil
        banked = elapsed(at: Date())
        since = nil
        onRecording(false)
    }

    private func level(_ value: Float, _ track: MeetingTrack) {
        guard state == .recording else { return }
        if value == 0, (track == .you ? you : others).values.allSatisfy({ $0 == 0 }) { return } // nothing would change on screen
        if track == .you { you.append(value) } else { others.append(value); if value > 0 { othersHeard = true } }
    }

    /// Pieces of the two tracks finish out of order; the transcript stays in time order. A "You" line that echoes
    /// "Others" is left out, whichever of the two was transcribed first.
    private func insert(_ line: MeetingLine) {
        if line.track == .you, isEcho(line) { echoes += 1; return }
        lines.insert(line, at: lines.firstIndex { $0.start > line.start } ?? lines.endIndex)
        defer { save() }
        guard line.track == .others else { return }
        // Found first, then removed: isEcho reads `lines`, which removeAll is still changing.
        let echoed = Set(lines.filter { $0.track == .you && $0.start < line.end + 1 && line.start < $0.end + 1 && isEcho($0) }.map(\.id))
        lines.removeAll { echoed.contains($0.id) }
        echoes += echoed.count
    }

    /// Compared with everything "Others" said from 1 s before to 1 s after the line, as pieces are cut separately.
    /// Same words aren't enough: the microphone must also have heard the speakers (ADR-38).
    private func isEcho(_ you: MeetingLine) -> Bool {
        let others = lines.filter { $0.track == .others && $0.start < you.end + 1 && you.start < $0.end + 1 }
        guard !others.isEmpty, MeetingEcho.isEcho(you.text, of: others.map(\.text).joined(separator: " ")) else { return false }
        let match = MeetingEcho.soundMatch(you, others)
        Self.log.notice("Same words as Others, sound match \(match, format: .fixed(precision: 2), privacy: .public)")
        return match >= MeetingEcho.heard
    }
}
