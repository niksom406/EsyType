@testable import EsyTypeCore
import Foundation
import Testing

@Test func problemLogKeepsFoldersAndDevicesOut() throws {
    let url = FileManager.default.temporaryDirectory.appending(path: "problems-\(UUID()).log")
    defer { try? FileManager.default.removeItem(at: url) }
    let log = ProblemLog(url: url)
    log.note("Couldn’t open \(NSHomeDirectory().uppercased())/Library/x.bin on Sam’s AirPods Pro\nsecond line",
             devices: ["Sam’s AirPods Pro"])
    let line = try #require(log.recent().last)
    #expect(line.hasSuffix("Couldn’t open <folder>/Library/x.bin on <device> second line"))
    #expect(!line.contains(NSHomeDirectory()))
    for index in 0..<60 { log.note("problem \(index)") }
    #expect(log.recent().count == ProblemLog.keep)
    #expect(log.recent().last?.hasSuffix("problem 59") == true)
    #expect(String(log.recent().last!.split(separator: " ").first!).count == 10) // 2026-12-10
}

@Test func contactMessageIsCheckedAndShapedLikeTheWebsites() throws {
    let message = try Contact.message(name: " Sam  Lee ", email: "sam@example.com", topic: "problem", text: " It froze. ",
                                      report: "EsyType problem report", version: "0.4.0")
    #expect(message == ["firstName": "Sam", "lastName": "Lee", "email": "sam@example.com", "service": "other",
                        "message": "[EsyType for Mac 0.4.0 · Report a problem]\n\nIt froze.\n\n----------\nEsyType problem report"])
    #expect(try Contact.message(name: "Sam", email: "s@x.io", topic: "idea", text: "Hi", report: nil, version: "0.4.0")["lastName"] == "-")
    for (name, email, topic, text) in [("", "s@x.io", "idea", "Hi"), ("Sam", "sam", "idea", "Hi"), ("Sam", "@x.io", "idea", "Hi"),
                                       ("Sam", "s@x", "idea", "Hi"), ("Sam", "s@x.", "idea", "Hi"), ("Sam", "s @x.io", "idea", "Hi"),
                                       ("Sam", "s@x.io", "idea", "  "), ("Sam", "s@x.io", "spam", "Hi"),
                                       ("Sam", "s@x.io", "idea", String(repeating: "a", count: 5001))] {
        #expect(throws: Contact.Invalid.self) { try Contact.message(name: name, email: email, topic: topic, text: text, report: nil, version: "0") }
    }
}

@Test func contactEmailIsAMailtoWithTheTextKeptWhole() throws {
    let url = Contact.email(topic: "problem", text: " A & B = C+D? ", report: "report", version: "0.7.2")
    let parts = try #require(URLComponents(url: url, resolvingAgainstBaseURL: false))
    #expect(parts.scheme == "mailto" && parts.path == "info@esyai.co.uk")
    let items = Dictionary(uniqueKeysWithValues: (parts.queryItems ?? []).map { ($0.name, $0.value ?? "") })
    #expect(items == ["subject": "EsyType for Mac 0.7.2 · Report a problem", "body": "A & B = C+D?\n\n----------\nreport"])
}
