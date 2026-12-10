import AppKit
import EsyTypeCore
import Carbon.HIToolbox

/// UserDefaults keys for every preference. Nothing sensitive is stored in UserDefaults.
enum Pref {
    static let modelID = "modelID" // "" = the recommended model
    static let language = "language" // "" = auto-detect
    static let translate = "translateToEnglish"
    static let verbatim = "verbatim" // Style ▸ Verbatim: no Clean rules, without changing their switches
    static let removeFillers = "removeFillers" // Text Cleanup ▸ fillers (key kept from Phase 7)
    static let cleanRepeatedWords = "cleanRepeatedWords"
    static let cleanRepeatedPhrases = "cleanRepeatedPhrases"
    static let cleanPunctuation = "cleanPunctuation"
    static let cleanCapitalisation = "cleanCapitalisation"
    static let cleanSpelling = "cleanSpelling" // Clean ▸ common misspellings (ADR-37)
    static let suggestWords = "suggestWordsFromEdits" // ADR-37: offer a word you fix by hand for the dictionary
    static let historyDays = "historyDays" // 0 = forever, -1 = don't keep history
    static let saveSourceApp = "saveSourceApp"
    static let holdKey = "holdKey"
    static let toggleShortcut = "toggleShortcut"
    static let doubleTap = "doubleTapHandsFree"
    static let typingWPM = "insightsTypingWPM"
    static let dictionaryHints = "dictionaryHints" // off by default, as on Windows (slower, sometimes misplaced words)
    static let builtInNames = "builtInProductNames"
    static let userName = "userName" // About you: labels your lines in meeting transcripts
    static let meetingName = "meetingName"
    static let microphoneUID = "microphoneUID" // "" = system default
    static let startSound = "startSound"
    static let stopSound = "stopSound"
    static let soundVolume = "soundVolume" // 0...1
    static let noSpeechWarning = "noSpeechWarning"
    static let silenceSeconds = "silenceSeconds"
    static let maxRecordingSeconds = "maxRecordingSeconds" // ADR-17: 20 min default, 30 min hard cap
    static let detectMeetings = "detectMeetings" // ADR-35: ask when a call app starts using the microphone
    static let meetingEndAsk = "meetingEndAsk" // ask "Meeting finished?" at all (Windows 0.8.0)
    static let meetingQuietMinutes = "meetingQuietMinutes" // no speech this long → "Meeting finished?"
    static let meetingEndCountdown = "meetingEndCountdown" // ADR-41: seconds before "Meeting finished?" ends the meeting
    static let overlayGlass = "overlayGlass" // ADR-39: how solid the pill and meeting prompt are, 0.4...1
    static let overlayGlassRecommended = 0.7 // the look the pill's 4.5:1 text contrast was checked at
    static let checkUpdates = "checkUpdates" // daily look at download/latest.json (owner, 10 Dec 2026: on by default)
    static let updateDismissed = "updateDismissed" // the version you chose Not now for
    static let mcpSharing = "mcpShareCalendar" // ADR-30: AI apps may read upcoming events (off by default)
    static let mcpShareDetails = "mcpShareCalendarDetails" // location, notes, attendees, links (off by default)

    static var cleanupOptions: CleanupOptions {
        let d = UserDefaults.standard
        if d.bool(forKey: verbatim) { return .none }
        return CleanupOptions(fillers: d.bool(forKey: removeFillers), repeatedWords: d.bool(forKey: cleanRepeatedWords),
                              repeatedPhrases: d.bool(forKey: cleanRepeatedPhrases), punctuation: d.bool(forKey: cleanPunctuation),
                              capitalisation: d.bool(forKey: cleanCapitalisation), spelling: d.bool(forKey: cleanSpelling))
    }

    static func registerDefaults() {
        UserDefaults.standard.register(defaults: [
            modelID: "", language: "", translate: false, verbatim: false, removeFillers: true,
            cleanRepeatedWords: true, cleanRepeatedPhrases: true, cleanPunctuation: true, cleanCapitalisation: true, cleanSpelling: true, suggestWords: true,
            historyDays: 30, saveSourceApp: true, detectMeetings: true, meetingEndAsk: true, meetingQuietMinutes: 3, meetingEndCountdown: 15, overlayGlass: overlayGlassRecommended,
            holdKey: HoldKey.rightOption.rawValue, toggleShortcut: ToggleShortcut.controlOptionSpace.rawValue,
            doubleTap: true, typingWPM: 40.0, dictionaryHints: false, builtInNames: true, userName: "", meetingName: "", microphoneUID: "", startSound: false, stopSound: false, soundVolume: 0.5,
            noSpeechWarning: true, silenceSeconds: 5, maxRecordingSeconds: 20 * 60, mcpSharing: false, mcpShareDetails: false, checkUpdates: true,
        ])
    }
}

/// The key held for push-to-talk. Watched by a listen-only event tap (Input Monitoring).
enum HoldKey: String, CaseIterable, Identifiable {
    case rightOption, rightCommand, rightShift, off
    var id: Self { self }

    static var current: HoldKey { HoldKey(rawValue: UserDefaults.standard.string(forKey: Pref.holdKey) ?? "") ?? .rightOption }

    var title: String {
        switch self {
        case .rightOption: "Right ⌥ Option"
        case .rightCommand: "Right ⌘ Command"
        case .rightShift: "Right ⇧ Shift"
        case .off: "Off"
        }
    }
    var keyCap: String? {
        switch self {
        case .rightOption: "Right ⌥"
        case .rightCommand: "Right ⌘"
        case .rightShift: "Right ⇧"
        case .off: nil
        }
    }
    var keyCode: Int64 { Int64(self == .rightCommand ? kVK_RightCommand : self == .rightShift ? kVK_RightShift : kVK_RightOption) }
    /// NX_DEVICE*KEYMASK bits: this key, and the same key on the left.
    var deviceMask: UInt64 { self == .rightCommand ? 0x10 : self == .rightShift ? 0x04 : 0x40 }
    var leftDeviceMask: UInt64 { self == .rightCommand ? 0x08 : self == .rightShift ? 0x02 : 0x20 }
    var flag: CGEventFlags { self == .rightCommand ? .maskCommand : self == .rightShift ? .maskShift : .maskAlternate }
}

/// The press-to-start, press-to-stop shortcut. A Carbon hot key (no permission needed).
enum ToggleShortcut: String, CaseIterable, Identifiable {
    case controlOptionSpace, controlShiftSpace, optionSpace, off
    var id: Self { self }

    static var current: ToggleShortcut {
        ToggleShortcut(rawValue: UserDefaults.standard.string(forKey: Pref.toggleShortcut) ?? "") ?? .controlOptionSpace
    }

    var title: String {
        switch self {
        case .controlOptionSpace: "⌃⌥Space"
        case .controlShiftSpace: "⌃⇧Space"
        case .optionSpace: "⌥Space"
        case .off: "Off"
        }
    }
    var keyCap: String? { self == .off ? nil : title }
    var carbonModifiers: UInt32 {
        switch self {
        case .controlOptionSpace: UInt32(controlKey | optionKey)
        case .controlShiftSpace: UInt32(controlKey | shiftKey)
        case .optionSpace: UInt32(optionKey)
        case .off: 0
        }
    }
}
