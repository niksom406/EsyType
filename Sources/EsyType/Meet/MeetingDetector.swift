import AppKit
import EsyTypeCore
import SwiftUI

/// Shows "Meeting detected" (Start / Not now) when a call app or browser starts using the microphone (ADR-35).
/// It only asks: a meeting starts only when you press Start. While recording, asks "Meeting finished?" when the call
/// ends or no one has spoken for 3 minutes, and ends the meeting after a countdown unless you keep recording (ADR-41).
@MainActor
final class MeetingDetector {
    private let meeting: MeetingModel
    private let openMeet: () -> Void
    private var timer: Timer?
    private var before: Set<String> = []
    /// The app the prompt names, while it shows.
    private var asking: String?
    /// While recording; nil otherwise.
    private var ending: MeetingEndCheck?
    private var askingEnd = false
    private lazy var panel = makePanel()
    /// Clear space around a prompt for the pill's shadow.
    static let shadowRoom: CGFloat = 24

    init(meeting: MeetingModel, openMeet: @escaping () -> Void) {
        self.meeting = meeting
        self.openMeet = openMeet
    }

    func start() {
        // shortcut: polls every 2 s (a few Core Audio reads); move to property listeners if it shows in Energy use.
        timer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.check() }
        }
    }

    private func check() {
        #if DEBUG
        let extra = UserDefaults.standard.string(forKey: "testCallApp") // lets a test count another process as a call app
        #else
        let extra: String? = nil
        #endif
        let detect = UserDefaults.standard.bool(forKey: Pref.detectMeetings)
        let calls = detect || meeting.state == .recording ? CallApps.usingMicrophone(extraID: extra) : []
        let now = detect ? calls : []
        defer { before = now }
        checkEnd(callActive: !calls.isEmpty)
        if let asking, !now.contains(asking) || meeting.state != .idle { hide() } // the call ended, or a meeting started
        guard asking == nil, meeting.state == .idle, let app = now.subtracting(before).sorted().first else { return }
        asking = app
        show(MeetingPrompt(app: app, start: { [weak self] in self?.startMeeting() }, dismiss: { [weak self] in self?.hide() }),
             announcement: "Meeting detected in \(app). Transcribe it with EsyMeet?")
    }

    private func checkEnd(callActive: Bool) {
        let defaults = UserDefaults.standard
        guard meeting.state == .recording, defaults.bool(forKey: Pref.meetingEndAsk) else { // stopped, paused or switched off: counts afresh
            ending = nil
            if askingEnd { hide() }
            return
        }
        let time = Date().timeIntervalSinceReferenceDate
        let minutes = defaults.integer(forKey: Pref.meetingQuietMinutes)
        if ending == nil { ending = MeetingEndCheck(at: time, quietLimit: TimeInterval(minutes * 60)) }
        guard !askingEnd, let reason = ending?.check(callActive: callActive,
                                                     lastSpeech: meeting.lastSpeech?.timeIntervalSinceReferenceDate, at: time) else { return }
        askingEnd = true
        let seconds = defaults.integer(forKey: Pref.meetingEndCountdown)
        let why = reason == .callEnded ? "The call has stopped using the microphone."
            : "No one has spoken for \(minutes) minute\(minutes == 1 ? "" : "s")."

        show(MeetingEndPrompt(why: why, seconds: seconds,
                              end: { [weak self] in
                                  guard let self, askingEnd else { return } // only from the popup that is showing
                                  hide()
                                  meeting.stop()
                              },
                              keep: { [weak self] in self?.hide(); self?.ending?.keepRecording(at: Date().timeIntervalSinceReferenceDate) },
                              // The panel never becomes key, so SwiftUI's onHover doesn't fire: ask where the pointer is.
                              pointerOver: { [weak self] in
                                  guard let panel = self?.panel else { return false }
                                  return panel.frame.insetBy(dx: Self.shadowRoom, dy: Self.shadowRoom).contains(NSEvent.mouseLocation)
                              }),
             announcement: "Meeting finished? \(why) Transcription stops in \(seconds) seconds unless you choose Not finished.")
    }

    /// At the top centre of the screen (under the notch, wherever the Dock is), just below the menu bar.
    private func show(_ prompt: some View, announcement: String) {
        panel.contentView = NSHostingView(rootView: prompt)
        panel.setContentSize(panel.contentView!.fittingSize)
        if let screen = NSScreen.main {
            panel.setFrameOrigin(NSPoint(x: screen.frame.midX - panel.frame.width / 2,
                                         y: screen.visibleFrame.maxY - panel.frame.height + Self.shadowRoom - 8))
        }
        // Like the pill: hidden from screen sharing unless you turned that off, so others on the call don't see it.
        panel.sharingType = UserDefaults.standard.bool(forKey: OverlayController.hideFromCaptureKey) ? .none : .readOnly
        panel.orderFrontRegardless()
        NSAccessibility.post(element: panel, notification: .announcementRequested,
                             userInfo: [.announcement: announcement, .priority: NSAccessibilityPriorityLevel.high.rawValue])
    }

    private func startMeeting() {
        hide()
        meeting.start()
        if meeting.state != .recording { openMeet() } // shows why it couldn't start
    }

    private func hide() {
        asking = nil
        askingEnd = false
        panel.orderOut(nil)
        panel.contentView = nil // a hidden countdown would otherwise keep running and end the meeting
    }

    private func makePanel() -> NSPanel {
        let panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 360, height: 120),
                            styleMask: [.nonactivatingPanel, .borderless], backing: .buffered, defer: true)
        panel.isFloatingPanel = true
        panel.level = .screenSaver // above full-screen apps and their own always-on-top windows (status-bar level can sit under them)
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = false // the pill draws its own soft shadow; a window shadow outlined it as a second background
        panel.hidesOnDeactivate = false
        panel.becomesKeyOnlyIfNeeded = true // the call app keeps the keyboard
        return panel
    }
}

/// "Meeting detected · Zoom": the recording pill's glass in one row, as on Windows.
struct MeetingPrompt: View {
    let app: String
    let start: () -> Void
    let dismiss: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Text("Meeting detected · \(app)").font(.esy(13, .semibold)).lineLimit(1).accessibilityAddTraits(.isHeader)
            HStack(spacing: 6) {
                CapsuleButton(title: "Start transcription", prominent: true, action: start)
                CapsuleButton(title: "Not now", action: dismiss)
            }
        }
        .meetingPill(leading: 18)
    }
}

/// "Meeting finished?": Stop transcription fills with the wave's colours over the countdown and stops the meeting
/// when full; the countdown waits while the pointer is over the pill (ADR-41).
struct MeetingEndPrompt: View {
    let why: String
    let seconds: Int
    let end: () -> Void
    let keep: () -> Void
    var pointerOver: () -> Bool = { false }
    @State private var left: Double
    private let tick = Timer.publish(every: 0.1, on: .main, in: .common).autoconnect()

    init(why: String, seconds: Int, end: @escaping () -> Void, keep: @escaping () -> Void, pointerOver: @escaping () -> Bool = { false }) {
        (self.why, self.seconds, self.end, self.keep, self.pointerOver) = (why, max(1, seconds), end, keep, pointerOver)
        _left = State(initialValue: Double(max(1, seconds)))
    }

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "person.wave.2").font(.system(size: 13))
                .frame(width: 32, height: 32).background(.white.opacity(0.1), in: Circle()).overlay(Circle().stroke(.white.opacity(0.12)))
                .accessibilityHidden(true)
            Text("Meeting finished?").font(.esy(13, .semibold)).lineLimit(1).accessibilityAddTraits(.isHeader)
            HStack(spacing: 6) {
                CapsuleButton(title: "Stop transcription", prominent: true, fill: 1 - left / Double(seconds), action: end)
                    .accessibilityValue("Stops in \(Int(left.rounded(.up))) seconds")
                CapsuleButton(title: "Not finished", action: keep)
            }
        }
        .help(why)
        .meetingPill(leading: 7)
        .onReceive(tick) { _ in
            guard !pointerOver(), left > 0 else { return }
            left = max(0, left - 0.1)
            if left == 0 { end() }
        }
    }
}

extension View {
    /// The meeting prompts' pill: the recording pill's size, glass and dark text colours, with room for its shadow.
    fileprivate func meetingPill(leading: CGFloat) -> some View {
        fixedSize()
            .foregroundStyle(Brand.ink)
            .padding(.leading, leading).padding(.trailing, 7)
            .frame(height: 46)
            .background { PillGlass() }
            .padding(MeetingDetector.shadowRoom)
            .environment(\.colorScheme, .dark)
    }
}
