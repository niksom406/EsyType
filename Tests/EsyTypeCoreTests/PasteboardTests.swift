import AppKit
import Carbon.HIToolbox
import Testing
@testable import EsyTypeCore

@Test func snapshotRestoresEveryItemAndType() {
    let pasteboard = NSPasteboard(name: NSPasteboard.Name("EsyTypeTests-\(UUID().uuidString)"))
    defer { pasteboard.releaseGlobally() }
    let first = NSPasteboardItem(), second = NSPasteboardItem()
    first.setString("hello", forType: .string)
    first.setData(Data([1, 2, 3]), forType: .rtf)
    second.setString("https://example.com", forType: .URL)
    pasteboard.clearContents()
    pasteboard.writeObjects([first, second])

    let snapshot = PasteboardSnapshot(pasteboard)
    let count = Clipboard.write("dictated text", to: pasteboard)
    #expect(pasteboard.string(forType: .string) == "dictated text")
    #expect(pasteboard.types?.contains(NSPasteboard.PasteboardType("org.nspasteboard.ConcealedType")) == true)
    #expect(pasteboard.changeCount == count)

    snapshot.restore(to: pasteboard)
    let items = pasteboard.pasteboardItems ?? []
    #expect(items.count == 2)
    #expect(items.first?.string(forType: .string) == "hello")
    #expect(items.first?.data(forType: .rtf) == Data([1, 2, 3]))
    #expect(items.last?.string(forType: .URL) == "https://example.com")
}

@Test func emptyClipboardStaysEmpty() {
    let pasteboard = NSPasteboard(name: NSPasteboard.Name("EsyTypeTests-\(UUID().uuidString)"))
    defer { pasteboard.releaseGlobally() }
    pasteboard.clearContents()
    let snapshot = PasteboardSnapshot(pasteboard)
    Clipboard.write("dictated text", to: pasteboard)
    snapshot.restore(to: pasteboard)
    #expect(pasteboard.string(forType: .string) == nil)
}

@Test func pasteKeyIsVOnThisMacsLayout() {
    // Real device: ABC/British/US layouts put V at the ANSI position; other layouts would differ by design.
    #expect(Clipboard.pasteKeyCode() == CGKeyCode(kVK_ANSI_V))
}

/// Roles and flags as reported by Safari, Chrome, Terminal, Finder and EsyType (2026-11-24).
@Test func onlyTextFocusAcceptsText() {
    func accepts(_ role: String, _ subrole: String = "", settable: Bool) -> Bool {
        Clipboard.acceptsText(role: role, subrole: subrole, valueSettable: settable)
    }
    #expect(accepts("AXTextArea", settable: true))
    #expect(accepts("AXTextArea", settable: false)) // Terminal
    #expect(accepts("AXTextField", settable: true))
    #expect(accepts("AXTextField", "AXSearchField", settable: true))
    #expect(accepts("AXComboBox", settable: true))
    #expect(!accepts("AXTextField", "AXSecureTextField", settable: true))
    #expect(!accepts("AXTextField", settable: false)) // read-only
    #expect(!accepts("AXCheckBox", settable: true)) // Chrome says its value and selection can be set
    for role in ["AXWebArea", "AXWindow", "AXGroup", "AXButton", "AXLink", "AXHeading", "AXPopUpButton", "AXImage", ""] {
        #expect(!accepts(role, settable: false))
    }
}

@Test func passwordFieldsAreRecognised() {
    #expect(Clipboard.isPassword(subrole: "AXSecureTextField", secureInput: false))
    #expect(!Clipboard.isPassword(subrole: "", secureInput: true)) // Terminal with Secure Keyboard Entry
    #expect(!Clipboard.isPassword(subrole: "AXSearchField", secureInput: true))
    #expect(Clipboard.isPassword(subrole: nil, secureInput: true)) // the app doesn't say what has focus
    #expect(!Clipboard.isPassword(subrole: nil, secureInput: false))
}
