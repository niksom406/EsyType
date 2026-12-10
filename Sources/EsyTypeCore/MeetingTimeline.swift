import Foundation

public enum MeetingTrack: String, Codable, Sendable { case you, others }

/// A stretch of one track to transcribe. `start` is seconds from the start of the meeting.
public struct MeetingPiece: Sendable, Equatable {
    public let track: MeetingTrack
    public let start: Double
    public let samples: [Float]
}

/// One track of a meeting, 16 kHz mono, in memory only. Places each chunk by the capture time of its first sample
/// (not by when it arrived), fills gaps with silence, and cuts the audio into pieces at pauses (ADR-31).
public struct MeetingTimeline: Sendable {
    static let rate = Int(AudioRecorder.sampleRate)
    static let window = rate / 10 // 100 ms, the level meter's window
    /// Cut at a pause once a piece is this long. Longer pieces cost Turbo less (ADR-29: ~1.3 s per piece).
    static let minPiece = 5 * rate
    static let pause = rate / 2
    static let maxPiece = 30 * rate // Whisper's window
    /// Timestamps wobble a little; only a gap or overlap bigger than this moves the audio.
    static let tolerance = rate / 20

    public let track: MeetingTrack
    /// Samples placed so far, i.e. the timeline position in samples since the meeting started.
    public private(set) var position = 0
    /// Diagnostics: samples of silence put into gaps, and samples dropped because their time was already filled.
    public private(set) var filled = 0, dropped = 0
    private var pending: [Float] = []

    public init(track: MeetingTrack) { self.track = track }

    /// Adds a chunk captured `time` seconds after the meeting started. Returns the pieces it completes;
    /// pieces without speech are dropped, so silence and room noise are never transcribed.
    public mutating func add(_ chunk: [Float], at time: Double) -> [MeetingPiece] {
        let offset = Int((time * Double(Self.rate)).rounded()) - position
        var chunk = chunk[...]
        if offset > Self.tolerance { // missed audio, or a source that sends nothing while quiet
            append(repeatElement(0, count: offset))
            filled += offset
        } else if offset < -Self.tolerance { // already placed (e.g. filled with silence): keep the newest only
            dropped += min(-offset, chunk.count)
            chunk = chunk.dropFirst(-offset)
        }
        append(chunk)
        return cut()
    }

    /// Fills with silence up to `time`, so a track that sends nothing still ends its piece at a pause.
    public mutating func fill(until time: Double) -> [MeetingPiece] { add([], at: time) }

    /// The last piece, when the meeting stops.
    public mutating func finish() -> [MeetingPiece] {
        defer { pending = [] }
        return piece(pending.count)
    }

    private mutating func append<C: Collection<Float>>(_ samples: C) {
        pending.append(contentsOf: samples)
        position += samples.count
    }

    private mutating func cut() -> [MeetingPiece] {
        var pieces: [MeetingPiece] = []
        while true {
            if pending.count >= Self.maxPiece {
                pieces += piece(quietestCut())
            } else if pending.count >= Self.minPiece, Self.isQuiet(pending.suffix(Self.pause)) {
                pieces += piece(pending.count)
            } else {
                return pieces
            }
        }
    }

    /// Removes the first `count` pending samples, as a piece only if they hold speech: dictation's test (0.25 s at
    /// -45 dBFS). Room noise just above silence made Whisper write text in random scripts (ADR-40).
    private mutating func piece(_ count: Int) -> [MeetingPiece] {
        let samples = Array(pending.prefix(count))
        let start = Double(position - pending.count) / Double(Self.rate)
        pending.removeFirst(count)
        guard case .working = MicrophoneCheck(samples) else { return [] }
        return [MeetingPiece(track: track, start: start, samples: samples)]
    }

    /// For a piece that reached 30 s without a pause: the end of its quietest 100 ms in the last 5 s,
    /// so a word is less likely to be split.
    private func quietestCut() -> Int {
        let windows = stride(from: Self.maxPiece - 5 * Self.rate, to: Self.maxPiece, by: Self.window)
        let quietest = windows.min { AudioRecorder.rms(Array(pending[$0..<$0 + Self.window])) <
                                     AudioRecorder.rms(Array(pending[$1..<$1 + Self.window])) }!
        return quietest + Self.window
    }

    static func isQuiet(_ samples: ArraySlice<Float>) -> Bool {
        !stride(from: samples.startIndex, to: samples.endIndex, by: window).contains { start in
            LevelMeter.normalized(rms: AudioRecorder.rms(Array(samples[start..<min(start + window, samples.endIndex)]))) > 0
        }
    }
}
