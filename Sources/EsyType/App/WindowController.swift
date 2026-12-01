import AppKit
import SwiftUI

/// Creates each window once and brings it forward on request.
@MainActor
final class WindowController {
    enum Kind { case main, onboarding }

    private let permissions: Permissions
    private let models: ModelLibrary
    private let history: HistoryModel
    private let dictionary: DictionaryModel
    private let snippets: SnippetModel
    private let insights: InsightsModel
    private let meeting: MeetingModel
    private var windows: [Kind: NSWindow] = [:]
    private let settings = SettingsPresenter()

    init(permissions: Permissions, models: ModelLibrary, history: HistoryModel, dictionary: DictionaryModel, snippets: SnippetModel,
         insights: InsightsModel, meeting: MeetingModel) {
        self.meeting = meeting
        self.insights = insights
        self.history = history
        self.dictionary = dictionary
        self.snippets = snippets
        self.permissions = permissions
        self.models = models
    }

    /// Settings is a panel inside the main window, not a window of its own.
    func showSettings() {
        show(.main)
        settings.open()
    }

    func show(_ kind: Kind) {
        let window = windows[kind] ?? make(kind)
        windows[kind] = window
        if !window.isVisible { window.center() }
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
    }

    private func make(_ kind: Kind) -> NSWindow {
        let window: NSWindow
        switch kind {
        case .main:
            window = hosting(MainWindowView(models: models, history: history, dictionary: dictionary, snippets: snippets, insights: insights, permissions: permissions, settings: settings, meeting: meeting),
                             title: "EsyType", size: NSSize(width: 1120, height: 740), minSize: NSSize(width: 860, height: 600))
            window.styleMask.insert(.resizable)
            window.styleMask.insert(.fullSizeContentView)
            window.titlebarAppearsTransparent = true
        case .onboarding:
            window = hosting(OnboardingView(permissions: permissions, models: models, onFinish: { [weak self] in
                UserDefaults.standard.set(true, forKey: AppDelegate.onboardingDoneKey)
                self?.windows[.onboarding]?.close()
                self?.show(.main)
            }), title: "Welcome to EsyType", size: NSSize(width: 640, height: 500))
            window.styleMask.insert(.fullSizeContentView)
            window.titlebarAppearsTransparent = true
            window.titleVisibility = .hidden
        }
        window.isReleasedWhenClosed = false
        return window
    }


    /// `minSize` is how small the window may get (default: the opening size); it can always grow.
    private func hosting(_ view: some View, title: String, size: NSSize, minSize: NSSize? = nil) -> NSWindow {
        let window = NSWindow(contentRect: NSRect(origin: .zero, size: size),
                              styleMask: [.titled, .closable, .miniaturizable], backing: .buffered, defer: false)
        window.title = title
        let minimum = minSize ?? size
        let hosting = NSHostingView(rootView: view
            .frame(minWidth: minimum.width, maxWidth: .infinity, minHeight: minimum.height, maxHeight: .infinity)
            .background(WindowBackground()))
        hosting.sizingOptions = [] // the window holds the minimum size; measuring the page on every frame made it lag
        // As the content view itself, a hosting view resets the window's minimum size to zero once on screen.
        let container = NSView(frame: NSRect(origin: .zero, size: size))
        hosting.frame = container.bounds
        hosting.autoresizingMask = [.width, .height]
        container.addSubview(hosting)
        window.contentView = container
        window.contentMinSize = minimum
        return window
    }
}
