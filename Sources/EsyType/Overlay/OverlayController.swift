import AppKit
import EsyTypeCore
import Observation
import SwiftUI

@MainActor @Observable
final class OverlayModel {
    enum Phase: Equatable { case listening, handsFree, transcribing, typed(into: String), copied, undone, error(String), suggest(String), added }

    var phase = Phase.listening
    var isVisible = false
    var elapsed: TimeInterval = 0
    var levels = LevelHistory(count: 28)
    /// A warning shown while recording continues (no speech, time limit).
    var notice: String?
    @ObservationIgnored var onCancel: () -> Void = {}
    @ObservationIgnored var onStop: () -> Void = {}
    @ObservationIgnored var onUndo: () -> Void = {}
    @ObservationIgnored var onCopy: () -> Void = {}
    @ObservationIgnored var onOriginal: () -> Void = {}
    @ObservationIgnored var onAdd: () -> Void = {}
    /// The typed text differs from what the speech engine heard, so "Use original" is offered.
    var hasOriginal = false
}

/// The floating recording pill. A non-activating panel, so the app you are typing in keeps focus.
@MainActor
final class OverlayController {
    static let hideFromCaptureKey = "hideOverlayFromScreenSharing"

    /// ✕ and ■ during a real dictation. The preview handles its own buttons.
    var onCancel: () -> Void = {}
    var onStop: () -> Void = {}
    /// Undo, Copy and Use original in the "Typed into …" pill.
    var onUndo: () -> Void = {}
    var onCopy: () -> Void = {}
    var onOriginal: () -> Void = {}

    private let model = OverlayModel()
    private lazy var panel = makePanel()
    private var preview: Task<Void, Never>?
    private var clock: Task<Void, Never>?
    private var hiding: Task<Void, Never>?

    init() {
        model.onCancel = { [weak self] in
            guard let self else { return }
            if preview != nil { return stopPreview() }
            switch model.phase { // ✕ on a finished pill just dismisses it
            case .listening, .handsFree, .transcribing: onCancel()
            default: hide()
            }
        }
        model.onStop = { [weak self] in self?.preview == nil ? self?.onStop() : self?.playPreview(from: 2) }
        model.onUndo = { [weak self] in self?.onUndo() }
        model.onCopy = { [weak self] in self?.onCopy() }
        model.onOriginal = { [weak self] in self?.onOriginal() }
    }

    // MARK: Real dictation

    func begin(handsFree: Bool) {
        stopPreview()
        model.levels = LevelHistory(count: 28)
        model.elapsed = 0
        model.notice = nil
        set(handsFree ? .handsFree : .listening)
        show()
        let started = Date()
        clock = Task { [weak self] in
            while !Task.isCancelled {
                self?.model.elapsed = Date().timeIntervalSince(started)
                try? await Task.sleep(for: .milliseconds(200))
            }
        }
    }

    func addLevel(_ level: Float) { model.levels.append(level) }

    func notice(_ text: String?) {
        model.notice = text
        if let text { announce(.error(text)) }
    }

    func set(_ phase: OverlayModel.Phase) {
        if phase != .listening, phase != .handsFree { clock?.cancel() }
        model.phase = phase
        announce(phase)
    }

    /// Shows a final state (copied, error) briefly, then hides.
    func finish(_ phase: OverlayModel.Phase, hasOriginal: Bool = false) {
        if case .error(let message) = phase { ProblemReport.note(message) }
        model.hasOriginal = hasOriginal
        set(phase)
        show()
        hiding = Task { [weak self] in
            // "Typed into …" keeps its Undo button for 60 s, as in the Windows design; a new dictation replaces it.
            let seconds: Double = switch phase {
            case .typed: 60
            case .suggest: 10
            case .copied: 1.6
            default: 2.4
            }
            try? await Task.sleep(for: .seconds(seconds))
            if !Task.isCancelled { self?.hide() }
        }
    }

    /// Offers a word you fixed for the dictionary (ADR-37): Add, or ✕ to keep it in Suggestions.
    func suggest(_ wanted: String, add: @escaping () -> Void) {
        model.onAdd = { [weak self] in
            add()
            self?.finish(.added)
        }
        finish(.suggest(wanted))
    }

    // MARK: Preview

    // The menu's scripted demo with simulated levels.
    private static let script: [(OverlayModel.Phase, TimeInterval)] = [
        (.listening, 3), (.handsFree, 3), (.transcribing, 1.8), (.typed(into: "Notes"), 1.2),
        (.copied, 2.2), (.error("No speech detected"), 2.2),
    ]

    func playPreview() { playPreview(from: 0) }

    private func playPreview(from start: Int) {
        preview?.cancel()
        show()
        preview = Task { [weak self] in
            let started = Date()
            for (phase, seconds) in Self.script.dropFirst(start) {
                guard let self, !Task.isCancelled else { return }
                self.model.phase = phase
                self.announce(phase)
                let end = Date().addingTimeInterval(seconds)
                while Date() < end {
                    try? await Task.sleep(for: .milliseconds(33))
                    if Task.isCancelled { return }
                    self.tick(elapsed: Date().timeIntervalSince(started))
                }
            }
            self?.preview = nil
            self?.hide()
        }
    }

    private func stopPreview() {
        guard let preview else { return }
        preview.cancel()
        self.preview = nil
        hide()
    }

    private func tick(elapsed: TimeInterval) {
        model.elapsed = elapsed
        let speaking = model.phase == .listening || model.phase == .handsFree
        // Syllable-like bursts inside slower phrases, roughly how speech loudness moves.
        let syllable = max(0, sin(elapsed * 9)), phrase = 0.5 + 0.5 * sin(elapsed * 1.3)
        let rms = speaking ? Float(0.003 + 0.25 * syllable * phrase) * .random(in: 0.6...1) : 0
        model.levels.append(LevelMeter.normalized(rms: rms))
    }

    private func show() {
        hiding?.cancel() // an earlier pill's timer never hides this one
        let mouse = NSEvent.mouseLocation
        if let screen = NSScreen.screens.first(where: { NSMouseInRect(mouse, $0.frame, false) }) ?? NSScreen.main {
            // Centred on the screen, not beside a left or right Dock; the capsule's middle is 64 pt up.
            panel.setFrameOrigin(NSPoint(x: screen.frame.midX - panel.frame.width / 2, y: screen.visibleFrame.minY + 64 - panel.frame.height / 2))
        }
        panel.sharingType = UserDefaults.standard.bool(forKey: Self.hideFromCaptureKey) ? .none : .readOnly
        panel.orderFrontRegardless()
        withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) { model.isVisible = true }
    }

    func hide() {
        clock?.cancel()
        hiding?.cancel()
        withAnimation(.easeOut(duration: 0.25)) { model.isVisible = false }
        Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(300))
            if self?.model.isVisible == false { self?.panel.orderOut(nil) }
        }
    }

    private func announce(_ phase: OverlayModel.Phase) {
        let text = switch phase {
        case .listening: "Recording"
        case .handsFree: "Recording hands-free"
        case .transcribing: "Transcribing"
        case .typed(let app): "Typed into \(app)"
        case .undone: "Dictation undone"
        case .suggest(let wanted): "Add \(wanted) to your dictionary? Add button, or dismiss to keep it in Suggestions."
        case .added: "Added to your dictionary"
        case .copied: "Copied to clipboard. Press Command V to paste."
        case .error(let message): message
        }
        NSAccessibility.post(element: panel, notification: .announcementRequested,
                             userInfo: [.announcement: text, .priority: NSAccessibilityPriorityLevel.high.rawValue])
    }

    private func makePanel() -> NSPanel {
        let panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 680, height: 148),
                            styleMask: [.nonactivatingPanel, .borderless], backing: .buffered, defer: true)
        panel.isFloatingPanel = true
        panel.level = .screenSaver // above full-screen apps and their own always-on-top windows (status-bar level can sit under them)
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = false // the pill draws its own soft shadow
        panel.appearance = NSAppearance(named: .darkAqua) // a dark capsule in both themes
        panel.canHide = false // Hide EsyType must not need unhiding its window to show the pill
        panel.hidesOnDeactivate = false
        panel.becomesKeyOnlyIfNeeded = true
        panel.contentView = NSHostingView(rootView: OverlayView(model: model))
        return panel
    }
}
