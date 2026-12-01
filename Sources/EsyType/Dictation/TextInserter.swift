import AppKit
import Carbon.HIToolbox
import ApplicationServices
import EsyTypeCore
import os

/// Puts a transcript into the app the user was in: borrow the clipboard, send ⌘V, put the clipboard back.
/// Falls back to leaving the text on the clipboard when pasting isn't safe (ARCHITECTURE §4, ADR-6).
@MainActor
enum TextInserter {
    enum Outcome { case inserted, copied }
    private static let log = Logger(subsystem: "co.uk.esyai.esytype", category: "insertion")

    // shortcut: one fixed delay for every app; tune per app from the Phase 6 compatibility matrix.
    static let restoreDelay = Duration.milliseconds(500)

    /// `target` is the app that was frontmost when recording started.
    static func insert(_ text: String, into target: pid_t?) async -> Outcome {
        let frontmost = NSWorkspace.shared.frontmostApplication?.processIdentifier
        var focus = target.flatMap { frontmost == $0 && AXIsProcessTrusted() ? editableFocus($0) : nil }
        // A Chrome-like app still waking up (see wake): give it up to 3 s from the switch to answer.
        while focus == nil, let target, let woken, woken.pid == target, ContinuousClock.now < woken.at + .seconds(3),
              NSWorkspace.shared.frontmostApplication?.processIdentifier == target {
            try? await Task.sleep(for: .milliseconds(100))
            focus = editableFocus(target)
        }
        let reason: String? = if target == nil { "no target app" }
            else if frontmost != target { "you switched apps" }
            else if !AXIsProcessTrusted() { "Accessibility not allowed" }
            else if focus == nil { "no editable text focus" }
            else { nil }
        guard let target, reason == nil else {
            last = nil
            log.notice("Copied instead of pasting: \(reason ?? "", privacy: .public)")
            Clipboard.write(text)
            return .copied
        }
        let pasteboard = NSPasteboard.general
        let snapshot = PasteboardSnapshot(pasteboard)
        let cursor = selectedRange(focus!)
        let typed = TextCleanup.spaced(text, after: cursor.flatMap { character(at: $0.location - 1, in: focus!) },
                                       before: cursor.flatMap { character(at: $0.location + $0.length, in: focus!) })
        last = Insertion.before(typing: typed, into: focus!, app: target)
        let ours = Clipboard.write(typed, to: pasteboard)
        let key = Clipboard.pasteKeyCode()
        for down in [true, false] {
            let event = CGEvent(keyboardEventSource: CGEventSource(stateID: .privateState), virtualKey: key, keyDown: down)
            event?.flags = .maskCommand // ignore modifiers the user may still be holding
            event?.postToPid(target)
        }
        try? await Task.sleep(for: restoreDelay)
        if pasteboard.changeCount == ours { snapshot.restore(to: pasteboard) } // never undo the user's own copy
        return .inserted
    }

    // MARK: Undo

    /// The last text EsyType typed, in memory only: where it went and what it replaced. Never saved to disk.
    struct Insertion {
        let id = UUID()
        let app: pid_t
        let element: AXUIElement
        let location: Int // UTF-16, as Accessibility counts
        let typed: String
        let replaced: String

        @MainActor static func before(typing text: String, into element: AXUIElement, app: pid_t) -> Insertion? {
            guard let range = selectedRange(element) else { return nil } // the app doesn't say where: no undo
            var selected: CFTypeRef?
            AXUIElementCopyAttributeValue(element, kAXSelectedTextAttribute as CFString, &selected)
            return Insertion(app: app, element: element, location: range.location, typed: text,
                             replaced: range.length > 0 ? selected as? String ?? "" : "")
        }
    }

    enum UndoResult: Equatable { case undone, unavailable(String) }

    private(set) static var last: Insertion?

    /// Removes the last dictation only if it's still exactly where EsyType typed it, then puts back any text it
    /// replaced. Never sends ⌘Z (that would undo whatever the app did last, maybe the user's own typing).
    static func undoLast() -> UndoResult {
        guard let insertion = last else { return .unavailable("Nothing to undo: the last dictation wasn’t typed by EsyType") }
        guard NSWorkspace.shared.frontmostApplication?.processIdentifier == insertion.app else {
            return .unavailable("Go back to the app you dictated into, then undo")
        }
        let length = (insertion.typed as NSString).length
        guard let before = value(insertion.element), NSMaxRange(NSRange(location: insertion.location, length: length)) <= (before as NSString).length,
              (before as NSString).substring(with: NSRange(location: insertion.location, length: length)) == insertion.typed
        else {
            last = nil
            return .unavailable("Can’t undo: the dictated text was edited or moved")
        }
        let expected = (before as NSString).replacingCharacters(in: NSRange(location: insertion.location, length: length),
                                                                with: insertion.replaced)
        var range = CFRange(location: insertion.location, length: length)
        let wanted = range
        guard let rangeValue = AXValueCreate(.cfRange, &range),
              AXUIElementSetAttributeValue(insertion.element, kAXSelectedTextRangeAttribute as CFString, rangeValue) == .success,
              settles({ selectedRange(insertion.element).map { $0.location == wanted.location && $0.length == wanted.length } == true })
        else { return .unavailable("Can’t undo in this app: it doesn’t let EsyType select text") }
        // Replace just that selection. Apps that refuse get a Delete key, but only for exactly that selection.
        if AXUIElementSetAttributeValue(insertion.element, kAXSelectedTextAttribute as CFString, insertion.replaced as CFString) != .success
            || !settles({ value(insertion.element) == expected }) {
            guard insertion.replaced.isEmpty, value(insertion.element) == before else {
                return value(insertion.element) == expected ? done() : .unavailable("Can’t undo in this app")
            }
            for down in [true, false] {
                CGEvent(keyboardEventSource: CGEventSource(stateID: .privateState), virtualKey: CGKeyCode(kVK_Delete), keyDown: down)?
                    .postToPid(insertion.app)
            }
            guard settles({ value(insertion.element) == expected }) else { return .unavailable("Can’t undo in this app") }
        }
        return done()
    }

    /// Chrome applies Accessibility changes a few ms later (ADR-36): checks for up to 200 ms; native apps pass at once.
    private static func settles(_ check: () -> Bool) -> Bool {
        for _ in 0..<20 {
            if check() { return true }
            usleep(10_000)
        }
        return check()
    }

    /// The text of the field `insertion` went into, while it is still the last dictation and its app is in front
    /// (memory only: for spotting a word you fix, ADR-37).
    static func fieldText(_ insertion: Insertion) -> String? {
        guard last?.id == insertion.id, NSWorkspace.shared.frontmostApplication?.processIdentifier == insertion.app else { return nil }
        return value(insertion.element)
    }

    private static func done() -> UndoResult {
        last = nil
        return .undone
    }

    private static func value(_ element: AXUIElement) -> String? {
        var value: CFTypeRef?
        return AXUIElementCopyAttributeValue(element, kAXValueAttribute as CFString, &value) == .success ? value as? String : nil
    }

    private static func selectedRange(_ element: AXUIElement) -> CFRange? {
        var value: CFTypeRef?
        var range = CFRange()
        guard AXUIElementCopyAttributeValue(element, kAXSelectedTextRangeAttribute as CFString, &value) == .success,
              let value, CFGetTypeID(value) == AXValueGetTypeID(), AXValueGetValue(value as! AXValue, .cfRange, &range)
        else { return nil }
        return range
    }

    /// Whether `target` is in front with a password field focused: such dictations aren't saved to History.
    static func isPasswordField(_ target: pid_t?) -> Bool {
        guard let target, NSWorkspace.shared.frontmostApplication?.processIdentifier == target else { return false }
        let element = AXIsProcessTrusted() ? focusedElement(target) : nil
        return Clipboard.isPassword(subrole: element.map(subrole), secureInput: IsSecureEventInputEnabled())
    }

    private static func focusedElement(_ pid: pid_t) -> AXUIElement? {
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 0.5) // a hung app must not hang dictation (default is 6 s)
        var focused: CFTypeRef?
        let error = AXUIElementCopyAttributeValue(app, kAXFocusedUIElementAttribute as CFString, &focused)
        guard error == .success, let focused, CFGetTypeID(focused) == AXUIElementGetTypeID() else {
            log.notice("Focused element unavailable: AXError \(error.rawValue, privacy: .public)")
            if error == .noValue { wake(app, pid) }
            return nil
        }
        return (focused as! AXUIElement)
    }

    /// The app whose accessibility EsyType switched on, and when.
    private static var woken: (pid: pid_t, at: ContinuousClock.Instant)?
    private static var sleeper: NSObjectProtocol?

    /// Chrome, Edge, Brave and Electron apps build their accessibility tree only for assistive apps, so until then
    /// they can't say what has focus (-25212). VoiceOver's switch wakes them in about 2 s (ADR-36). It's switched off
    /// again when you leave the app: while on, window managers move its windows badly and big pages run slower.
    private static func wake(_ app: AXUIElement, _ pid: pid_t) {
        guard woken?.pid != pid else { return }
        AXUIElementSetAttributeValue(app, "AXEnhancedUserInterface" as CFString, kCFBooleanTrue) // reports -25208 even when it works
        woken = (pid, .now)
        log.notice("Asked the app to turn on its accessibility")
        sleeper = sleeper ?? NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { note in
            let active = (note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication)?.processIdentifier
            MainActor.assumeIsolated {
                guard let woken, woken.pid != active else { return }
                AXUIElementSetAttributeValue(AXUIElementCreateApplication(woken.pid), "AXEnhancedUserInterface" as CFString, kCFBooleanFalse)
                Self.woken = nil
            }
        }
    }

    private static func subrole(_ element: AXUIElement) -> String {
        var subrole: CFTypeRef?
        AXUIElementCopyAttributeValue(element, kAXSubroleAttribute as CFString, &subrole)
        return subrole as? String ?? ""
    }

    /// The focused element, if it takes typed text (not a page, window, button, list or password field).
    private static func editableFocus(_ pid: pid_t) -> AXUIElement? {
        guard let element = focusedElement(pid) else { return nil }
        var role: CFTypeRef?
        var valueSettable: DarwinBoolean = false
        AXUIElementCopyAttributeValue(element, kAXRoleAttribute as CFString, &role)
        AXUIElementIsAttributeSettable(element, kAXValueAttribute as CFString, &valueSettable)
        let roleName = role as? String ?? "", subroleName = subrole(element)
        guard Clipboard.acceptsText(role: roleName, subrole: subroleName, valueSettable: valueSettable.boolValue) else {
            log.notice("Focus doesn’t take text: \(roleName, privacy: .public) \(subroleName, privacy: .public)")
            return nil
        }
        return element
    }

    /// The character at a UTF-16 offset (as Accessibility counts), or nil at either end of the text or when the app
    /// doesn't expose it (then no space is added).
    private static func character(at location: Int, in element: AXUIElement) -> Character? {
        var one = CFRange(location: location, length: 1)
        guard location >= 0, let range = AXValueCreate(.cfRange, &one) else { return nil }
        var string: CFTypeRef?
        AXUIElementCopyParameterizedAttributeValue(element, kAXStringForRangeParameterizedAttribute as CFString, range, &string)
        return (string as? String)?.last
    }
}
