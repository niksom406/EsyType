import EsyTypeCore
import Foundation

/// The problem report for Help & contact (from Windows 0.10.0): what EsyAI needs to help, and nothing personal:
/// no dictations, meetings, notes, paths or device names.
enum ProblemReport {
    /// Writes an error message to the problem log, without folder or audio device names.
    static func note(_ message: String) {
        Task.detached { ProblemLog.shared.note(message, devices: AudioInputs.all().map(\.name)) } // listing devices takes a moment
    }

    @MainActor static func text() -> String {
        let d = UserDefaults.standard, mac = HardwareDetector.current()
        let on = { (key: String) in d.bool(forKey: key) ? "on" : "off" }
        let model = d.string(forKey: Pref.modelID).flatMap { $0.isEmpty ? nil : $0 } ?? "none"
        let language = d.string(forKey: Pref.language).flatMap { $0.isEmpty ? nil : $0 } ?? "automatic"
        let problems = ProblemLog.shared.recent().suffix(20)
        return """
        EsyType problem report
        EsyType for Mac \(AboutTab.version)
        macOS \(mac.macOSVersion) · \(mac.chip)\(mac.isTranslated ? " (Rosetta)" : "") · \(HardwareDetector.physicalCores) cores
        Memory: \(mac.memoryGB) GB
        Speech model: \(model) · language \(language)\(d.bool(forKey: Pref.translate) ? " · translate" : "")
        Text: \(d.bool(forKey: Pref.verbatim) ? "Verbatim" : "Clean") · Dictionary hints \(on(Pref.dictionaryHints)) · Built-in names \(on(Pref.builtInNames))
        Shortcuts: hold \(HoldKey.current.title) · start/stop \(d.string(forKey: Pref.toggleShortcut) ?? "")
        Microphone: \(d.string(forKey: Pref.microphoneUID)?.isEmpty == false ? "chosen in Settings" : "Mac default")
        History \(d.integer(forKey: Pref.historyDays)) days · Meetings: offer to start \(on(Pref.detectMeetings)) · ask when finished \(on(Pref.meetingEndAsk)) · Update check \(on(Pref.checkUpdates))
        Theme \(d.string(forKey: Appearance.defaultsKey) ?? "system")

        Recent problems:
        \(problems.isEmpty ? "none" : problems.joined(separator: "\n"))
        """
    }
}
