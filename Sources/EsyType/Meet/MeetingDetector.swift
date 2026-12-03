import AppKit
import EsyTypeCore
import SwiftUI

/// Shows "Meeting detected" (Start / Not now) when a call app or browser starts using the microphone (ADR-35).
/// It only asks: a meeting starts only when you press Start.
@MainActor
final class MeetingDetector {
    private let meeting: MeetingModel
    private let openMeet: () -> Void
    private var timer: Timer?
    private var before: Set<String> = []
    /// The app the prompt names, while it shows.
    private var asking: String?
    private lazy var panel = makePanel()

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
        let now = UserDefaults.standard.bool(forKey: Pref.detectMeetings) ? CallApps.usingMicrophone(extraID: extra) : []
        defer { before = now }
        if let asking, !now.contains(asking) || meeting.state != .idle { hide() } // the call ended, or a meeting started
        guard asking == nil, meeting.state == .idle, let app = now.subtracting(before).sorted().first else { return }
        asking = app
        panel.contentView = NSHostingView(rootView: MeetingPrompt(app: app, start: { [weak self] in self?.startMeeting() },
                                                                 dismiss: { [weak self] in self?.hide() }))
        panel.setContentSize(panel.contentView!.fittingSize)
        if let screen = NSScreen.main {
            panel.setFrameOrigin(NSPoint(x: screen.visibleFrame.maxX - panel.frame.width - 16, y: screen.visibleFrame.maxY - panel.frame.height - 16))
        }
        // Like the pill: hidden from screen sharing unless you turned that off, so others on the call don't see it.
        panel.sharingType = UserDefaults.standard.bool(forKey: OverlayController.hideFromCaptureKey) ? .none : .readOnly
        panel.orderFrontRegardless()
        NSAccessibility.post(element: panel, notification: .announcementRequested,
                             userInfo: [.announcement: "Meeting detected in \(app). Transcribe it with EsyMeet?",
                                        .priority: NSAccessibilityPriorityLevel.high.rawValue])
    }

    private func startMeeting() {
        hide()
        meeting.start()
        if meeting.state != .recording { openMeet() } // shows why it couldn't start
    }

    private func hide() {
        asking = nil
        panel.orderOut(nil)
    }

    private func makePanel() -> NSPanel {
        let panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 360, height: 120),
                            styleMask: [.nonactivatingPanel, .borderless], backing: .buffered, defer: true)
        panel.isFloatingPanel = true
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = true
        panel.hidesOnDeactivate = false
        panel.becomesKeyOnlyIfNeeded = true // the call app keeps the keyboard
        return panel
    }
}

private struct MeetingPrompt: View {
    let app: String
    let start: () -> Void
    let dismiss: () -> Void
    @AppStorage(Pref.overlayGlass) private var glass = Pref.overlayGlassRecommended
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "person.2.wave.2").font(.system(size: 18)).foregroundStyle(Brand.accentInk).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Meeting detected").font(.esy(14, .semibold)).accessibilityAddTraits(.isHeader)
                    Text("\(app) is using the microphone. Transcribe it with EsyMeet?")
                        .font(.esy(12.5)).foregroundStyle(Brand.inkSecondary).fixedSize(horizontal: false, vertical: true)
                }
            }
            HStack(spacing: 8) {
                Spacer()
                Button("Not now", action: dismiss).buttonStyle(GlassButtonStyle())
                Button("Start", action: start).buttonStyle(PrimaryButtonStyle())
            }
        }
        .frame(width: 320)
        .padding(.vertical, 18).padding(.horizontal, 20)
        // The card look (esyCard) with Settings ▸ General ▸ Pill and prompt glass as its opacity.
        .background(Brand.surface.opacity(reduceTransparency ? 1 : glass), in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Brand.hairline))
        .shadow(color: .black.opacity(0.06), radius: 10, y: 3)
        .padding(8) // room for the card's shadow
    }
}
