import EsyTypeCore
import SwiftUI

/// EsyMeet: record a meeting and watch its transcript grow, "You" (microphone) and "Others" (the Mac's sound).
struct EsyMeetPage: View {
    @Bindable var meeting: MeetingModel
    @AppStorage(Pref.detectMeetings) private var detect = true
    @State private var open: Int64?
    @State private var renaming: MeetingRecord?
    @State private var newName = ""
    @State private var deleting: MeetingRecord?
    @State private var status: (text: String, file: URL?)?

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 10) { PageTitle("EsyMeet"); PreviewBadge(text: "Beta") }
            Text("Transcribes a meeting on this Mac: your microphone as “You”, everything the Mac plays as “Others”. Audio isn’t kept.")
                .font(.esy(15, .light)).foregroundStyle(Brand.inkSecondary).fixedSize(horizontal: false, vertical: true)
            controls
            if let notice { Label(notice, systemImage: "exclamationmark.triangle").font(.esy(13)).foregroundStyle(Brand.warning)
                .fixedSize(horizontal: false, vertical: true) }
            transcript
            pastMeetings
        }
        .onAppear { meeting.reload() } // applies Keep history's limit
        .alert("Rename meeting", isPresented: Binding(get: { renaming != nil }, set: { if !$0 { renaming = nil } }), presenting: renaming) { record in
            TextField("Name", text: $newName)
            Button("Rename") { meeting.rename(record, to: newName) }
            Button("Cancel", role: .cancel) {}
        }
        .confirmationDialog("Delete this meeting?", isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }),
                            presenting: deleting) { record in
            Button("Delete", role: .destructive) { meeting.delete(record) }
        } message: { record in
            Text("“\(record.name)” is deleted from this Mac. This can’t be undone.")
        }
    }

    private var controls: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 14) {
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    let seconds = meeting.elapsed(at: context.date)
                    HStack(spacing: 8) {
                        Circle().fill(meeting.state == .recording ? Brand.recording : Brand.inkTertiary).frame(width: 10, height: 10)
                        Text(MeetingRecord.clock(seconds)).font(.esy(28, .semibold)).monospacedDigit()
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(statusText), \(Duration.seconds(Int(seconds)).formatted(.units(allowed: [.hours, .minutes, .seconds], width: .wide)))")
                }
                Spacer()
                switch meeting.state {
                case .idle:
                    Button("Start", action: meeting.start).buttonStyle(PrimaryButtonStyle())
                        .disabled(meeting.waiting > 0).help(meeting.waiting > 0 ? "Finishing the last meeting’s transcript…" : "")
                case .recording:
                    Button("Pause", action: meeting.pause).buttonStyle(GlassButtonStyle())
                    Button("Stop", action: meeting.stop).buttonStyle(PrimaryButtonStyle())
                case .paused:
                    Button("Resume", action: meeting.resume).buttonStyle(GlassButtonStyle())
                    Button("Stop", action: meeting.stop).buttonStyle(PrimaryButtonStyle())
                }
            }
            HStack(spacing: 28) {
                MeetingMeter(meeting: meeting, track: .you)
                MeetingMeter(meeting: meeting, track: .others)
            }
            Text("Tell everyone you’re transcribing: getting their consent is up to you.")
                .font(.esy(12.5)).foregroundStyle(Brand.inkTertiary)
            Toggle("Ask to transcribe when a call starts in Zoom, Teams, FaceTime, Slack or a browser", isOn: $detect)
                .toggleStyle(.waveLabelled).controlSize(.small).font(.esy(12.5)).foregroundStyle(Brand.inkSecondary)
                .accessibilityLabel("Ask to transcribe when a call starts") // the switch itself has no name otherwise
            if meeting.echoes > 0 {
                Label("The microphone hears your speakers, so \(meeting.echoes == 1 ? "1 repeated line was" : "\(meeting.echoes) repeated lines were") left out. Headphones give a cleaner transcript.",
                      systemImage: "headphones")
                    .font(.esy(12.5)).foregroundStyle(Brand.inkSecondary).fixedSize(horizontal: false, vertical: true)
            }
        }
        .esyCard()
    }

    private var transcript: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Transcript").font(.esy(15, .semibold)).accessibilityAddTraits(.isHeader)
                if meeting.waiting > 0 { // can briefly be -1, see MeetingModel.resume
                    Text("Transcribing…").font(.esy(12.5)).foregroundStyle(Brand.inkTertiary)
                }
                Spacer()
                Button("Copy") { Clipboard.write(meeting.transcript) }
                    .buttonStyle(GlassButtonStyle()).disabled(meeting.lines.isEmpty)
            }
            if meeting.lines.isEmpty {
                Text(meeting.state == .idle ? "Press Start when the meeting begins. Text appears a few seconds after each pause."
                                            : "Listening. Text appears a few seconds after each pause.")
                    .font(.esy(13)).foregroundStyle(Brand.inkSecondary)
            }
            ForEach(meeting.lines, content: lineView)
            if !meeting.lines.isEmpty, meeting.state == .idle {
                Text(meeting.savesMeetings ? "Saved in Past meetings."
                                           : "Not saved: Settings ▸ History & Privacy is set to “Don’t keep history”. Copy the transcript to keep it.")
                    .font(.esy(12.5)).foregroundStyle(Brand.inkTertiary)
            }
        }
        .esyCard()
    }

    private func lineView(_ line: MeetingLine) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(MeetingRecord.clock(line.start)).font(.esy(12)).monospacedDigit().foregroundStyle(Brand.inkTertiary)
                .frame(width: 44, alignment: .trailing)
            Text(line.track == .you ? "You" : "Others").font(.esy(13, .semibold))
                .foregroundStyle(line.track == .you ? Brand.accentInk : Brand.ink).frame(width: 52, alignment: .leading)
            Text(line.text).font(.esy(14)).textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var pastMeetings: some View {
        if meeting.pastTotal > 0 {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("Past meetings").font(.esy(15, .semibold)).accessibilityAddTraits(.isHeader)
                    Text("\(meeting.pastTotal)").font(.esy(12.5)).foregroundStyle(Brand.inkTertiary)
                    Spacer()
                    TextField("Search meetings", text: $meeting.search).textFieldStyle(.roundedBorder).frame(width: 220)
                }
                if let status { StatusLine(text: status.text, file: status.file) }
                if meeting.past.isEmpty { Text("No meetings match “\(meeting.search)”.").font(.esy(13)).foregroundStyle(Brand.inkTertiary) }
                ForEach(meeting.past) { record in
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 10) {
                            Button { withAnimation(.easeInOut(duration: 0.2)) { open = open == record.id ? nil : record.id } } label: {
                                HStack(spacing: 10) {
                                    Image(systemName: open == record.id ? "chevron.down" : "chevron.right").font(.system(size: 11, weight: .semibold))
                                        .foregroundStyle(Brand.inkTertiary).frame(width: 14)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(record.name).font(.esy(14, .semibold)).foregroundStyle(Brand.ink)
                                        Text("\(record.createdAt.formatted(date: .abbreviated, time: .shortened)) · \(MeetingRecord.clock(record.seconds)) · \(record.lines.count) lines")
                                            .font(.esy(12)).foregroundStyle(Brand.inkTertiary)
                                    }
                                    Spacer(minLength: 0)
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityValue(open == record.id ? "open" : "closed")
                            Menu {
                                Button("Copy") { Clipboard.write(record.transcript) }
                                Button("Copy for AI") { Clipboard.write(record.forAI) }
                                Divider()
                                Button("Export as Text") { export(record, record.forAI, "txt") }
                                Button("Export as Markdown") { export(record, record.markdown, "md") }
                                Divider()
                                Button("Rename…") { newName = record.title; renaming = record }
                                Button("Delete…", role: .destructive) { deleting = record }.disabled(meeting.isLive(record))
                            } label: { Image(systemName: "ellipsis.circle") }
                                .menuStyle(.borderlessButton).fixedSize().accessibilityLabel("Actions for \(record.name)")
                        }
                        if open == record.id { ForEach(record.lines, content: lineView).padding(.leading, 14) }
                    }
                }
            }
            .esyCard()
        }
    }

    private func export(_ record: MeetingRecord, _ text: String, _ ext: String) {
        let name = record.name.replacingOccurrences(of: "[/:]", with: "-", options: .regularExpression)
        if let url = Downloads.save(Data(text.utf8), name: name, extension: ext) {
            status = ("Saved \(url.lastPathComponent) to Downloads.", url)
        } else { status = ("Couldn’t save to Downloads.", nil) }
    }

    private var statusText: String {
        switch meeting.state {
        case .idle: "Not recording"
        case .recording: "Recording"
        case .paused: "Paused"
        }
    }

    private var notice: String? {
        if let problem = meeting.problem { return problem }
        guard meeting.state != .idle else { return nil }
        if !meeting.recordsOthers { return "Only your microphone is recorded: the Mac’s sound needs macOS 14.2 or later." }
        if !meeting.othersHeard, meeting.elapsed(at: Date()) > 30 {
            return "No sound from the Mac yet. If the meeting is playing, allow EsyType in System Settings ▸ Privacy & Security ▸ Screen & System Audio Recording."
        }
        return nil
    }
}

/// Its own view so a level change redraws the meter only, not the whole page (QA H2).
private struct MeetingMeter: View {
    let meeting: MeetingModel
    let track: MeetingTrack

    var body: some View {
        let title = track == .you ? "You" : "Others"
        let levels = track == .you ? meeting.you : meeting.recordsOthers ? meeting.others : LevelHistory(count: 32)
        HStack(spacing: 10) {
            Text(title).font(.esy(13, .semibold)).frame(width: 52, alignment: .leading)
            LevelBars(levels: levels.values, barWidth: 3, spacing: 2, height: 22)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title) level")
        .accessibilityValue(meeting.state == .recording ? "\(Int((levels.values.last ?? 0) * 100)) percent" : "off")
    }
}
