import AppKit
import EsyTypeCore
import OSLog

/// The update notification (from Windows 0.9.0): about a minute after launch, then once a day, while
/// Settings ▸ About ▸ Check for updates is on. Offline or a bad file: nothing is shown; it tries again tomorrow.
@MainActor @Observable
final class Updates {
    static let shared = Updates()
    /// A newer release, unless you chose Not now for it.
    var offered: String? { latest == dismissed ? nil : latest }
    private(set) var latest: String?
    private var dismissed = UserDefaults.standard.string(forKey: Pref.updateDismissed)
    private(set) var status = ""
    private var started = false

    func start() {
        guard !started else { return }
        started = true
        Task {
            try? await Task.sleep(for: .seconds(60))
            while !Task.isCancelled {
                if UserDefaults.standard.bool(forKey: Pref.checkUpdates) { await checkNow() }
                try? await Task.sleep(for: .seconds(24 * 60 * 60))
            }
        }
    }

    func checkNow() async {
        status = "Checking…"
        do {
            latest = try await UpdateCheck.check(current: AboutTab.release)
            status = latest.map { "EsyType \($0) is available." } ?? "EsyType \(AboutTab.release) is the latest version."
        } catch {
            Logger(subsystem: "co.uk.esyai.esytype", category: "updates").info("Update check failed: \(error.localizedDescription, privacy: .public)")
            status = "Couldn’t check. EsyType will try again tomorrow."
        }
    }

    func download() { if let latest { NSWorkspace.shared.open(UpdateCheck.downloadURL(latest)) } }
    func whatsNew() { if let latest { NSWorkspace.shared.open(UpdateCheck.notesURL(latest)) } }
    /// Not now: hidden until the next version.
    func dismiss() { dismissed = latest; UserDefaults.standard.set(latest, forKey: Pref.updateDismissed) }

    #if DEBUG
    func preview(_ version: String) { latest = version } // Snapshots only
    #endif
}
