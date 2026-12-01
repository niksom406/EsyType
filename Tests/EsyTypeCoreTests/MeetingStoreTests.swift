import Foundation
import Testing
import EsyTypeCore

struct MeetingStoreTests {
    let url = FileManager.default.temporaryDirectory.appending(path: "EsyTypeTests-\(UUID().uuidString)/history.sqlite")
    let lines = [MeetingLine(track: .you, start: 0, end: 4, text: "Shall we move the budget review?"),
                 MeetingLine(track: .others, start: 5.5, end: 9, text: "Thursday works for the 'design' team.")]

    @Test func savesUpdatesSearchesAndDeletes() async throws {
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let store = try HistoryStore(url: url)
        let old = try await store.addMeeting(at: Date(timeIntervalSince1970: 1_000), seconds: 9, lines: lines)
        let new = try await store.addMeeting(at: Date(timeIntervalSince1970: 2_000), seconds: 4, lines: [lines[0]])
        try await store.updateMeeting(id: new, seconds: 9, lines: lines) // a line transcribed after Stop
        try await store.renameMeeting(id: old, title: "Budget sync")
        try await store.add(text: "a dictation", language: "en", durationMs: 1, modelID: "m", appBundleID: nil)

        let all = try await store.meetings()
        #expect(all.map(\.id) == [new, old])
        #expect(all[0].lines == lines && all[0].seconds == 9)
        #expect(all[1].name == "Budget sync" && all[0].name.hasPrefix("Meeting, "))
        #expect(try await store.meetings(search: "THURSDAY").count == 2) // line text, any case
        #expect(try await store.meetings(search: "sync").map(\.id) == [old]) // title
        #expect(try await store.meetings(search: "'design'").count == 2) // quotes are just text
        #expect(try await store.meetings(search: "others").isEmpty) // the JSON's own words don't match
        #expect(try await HistoryStore(url: url).meetings().count == 2) // kept on disk

        try await store.deleteMeetings(olderThan: Date(timeIntervalSince1970: 1_500))
        #expect(try await store.meetings().map(\.id) == [new])
        try await store.deleteAll() // Clear History leaves meetings
        #expect(try await store.meetings().count == 1)
        try await store.deleteAllMeetings()
        #expect(try await store.meetings().isEmpty)
    }

    @Test func textFormats() {
        let record = MeetingRecord(id: 1, createdAt: Date(timeIntervalSince1970: 0), title: "Sync", seconds: 3_723, lines: lines)
        #expect(record.transcript == "[0:00] You: Shall we move the budget review?\n[0:05] Others: Thursday works for the 'design' team.")
        #expect(record.forAI.hasPrefix("Meeting transcript: Sync\n") && record.forAI.contains("length 1:02:03") && record.forAI.hasSuffix(record.transcript))
        #expect(record.markdown.hasPrefix("# Sync\n") && record.markdown.contains("**Others** 0:05: Thursday"))
    }
}

struct MeetingStoreLockTests {
    @Test func twoConnectionsCanDeleteAtOnce() async throws { // Delete All Data: History's and EsyMeet's stores together
        let url = FileManager.default.temporaryDirectory.appending(path: "EsyTypeTests-\(UUID().uuidString)/history.sqlite")
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let (history, meetings) = (try HistoryStore(url: url), try HistoryStore(url: url))
        for i in 0..<300 {
            try await history.add(text: "entry \(i)", language: "en", durationMs: 1, modelID: "m", appBundleID: nil)
            try await meetings.addMeeting(at: .now, seconds: 1, lines: [MeetingLine(track: .you, start: 0, end: 1, text: "line \(i)")])
        }
        async let a: Void = history.deleteAll()
        async let b: Void = meetings.deleteAllMeetings()
        _ = try await (a, b)
        #expect(try await history.meetings().isEmpty)
        #expect(try await history.entries().isEmpty)
    }
}
