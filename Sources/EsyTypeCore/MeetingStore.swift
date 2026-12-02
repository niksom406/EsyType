import Foundation
import SQLite3

/// One line of a meeting transcript. `start` and `end` are seconds of recording, pauses left out.
public struct MeetingLine: Codable, Identifiable, Equatable, Sendable {
    public let id = UUID()
    public let track: MeetingTrack
    public let start: Double
    public let end: Double
    public let text: String
    /// Loudness every 20 ms (MeetingEcho.levels), for the echo check. In memory only: never saved.
    public var levels: [Float] = []

    public init(track: MeetingTrack, start: Double, end: Double, text: String, levels: [Float] = []) {
        (self.track, self.start, self.end, self.text, self.levels) = (track, start, end, text, levels)
    }

    private enum CodingKeys: String, CodingKey { case track, start, end, text }
    public static func == (a: Self, b: Self) -> Bool { (a.track, a.start, a.end, a.text) == (b.track, b.start, b.end, b.text) }
}

/// A saved EsyMeet transcript (text only, never audio).
public struct MeetingRecord: Identifiable, Equatable, Sendable {
    public let id: Int64
    public let createdAt: Date
    /// Empty until renamed: `name` then shows the date.
    public let title: String
    public let seconds: Double
    public let lines: [MeetingLine]

    public init(id: Int64, createdAt: Date, title: String, seconds: Double, lines: [MeetingLine]) {
        (self.id, self.createdAt, self.title, self.seconds, self.lines) = (id, createdAt, title, seconds, lines)
    }

    public var name: String {
        title.isEmpty ? "Meeting, \(createdAt.formatted(.dateTime.day().month(.abbreviated).year().hour().minute()))" : title
    }

    /// Copy: "[0:12] You: …" per line.
    public var transcript: String { Self.transcript(lines) }

    /// Copy for AI and the .txt export: the transcript with a short header saying who "You" and "Others" are.
    public var forAI: String {
        """
        Meeting transcript: \(name)
        Date: \(createdAt.formatted(date: .long, time: .shortened)), length \(Self.clock(seconds))
        "You" is me (my microphone). "Others" is everyone else on the call. Times are from the start of the recording.

        \(transcript)
        """
    }

    public var markdown: String {
        "# \(name)\n\n*\(createdAt.formatted(date: .long, time: .shortened)) · \(Self.clock(seconds))*\n\n"
            + lines.map { "**\($0.track == .you ? "You" : "Others")** \(Self.clock($0.start)): \($0.text)" }.joined(separator: "\n\n") + "\n"
    }

    public static func transcript(_ lines: [MeetingLine]) -> String {
        lines.map { "[\(clock($0.start))] \($0.track == .you ? "You" : "Others"): \($0.text)" }.joined(separator: "\n")
    }

    /// "0:12", "12:05", "1:02:03".
    public static func clock(_ seconds: Double) -> String {
        let s = Int(seconds)
        return s >= 3600 ? String(format: "%d:%02d:%02d", s / 3600, s / 60 % 60, s % 60) : String(format: "%d:%02d", s / 60, s % 60)
    }
}

extension HistoryStore {
    @discardableResult
    public func addMeeting(at date: Date, seconds: Double, lines: [MeetingLine]) throws -> Int64 {
        try run("INSERT INTO meetings (created_at, seconds, lines) VALUES (?, ?, ?)", [date.timeIntervalSince1970, seconds, try Self.json(lines)])
        return sqlite3_last_insert_rowid(db)
    }

    public func updateMeeting(id: Int64, seconds: Double, lines: [MeetingLine]) throws {
        try run("UPDATE meetings SET seconds = ?, lines = ? WHERE id = ?", [seconds, try Self.json(lines), id])
    }

    public func renameMeeting(id: Int64, title: String) throws { try run("UPDATE meetings SET title = ? WHERE id = ?", [title, id]) }

    /// Newest first. `search` matches the title or any line (same matching as `entries`).
    // shortcut: a full scan through each meeting's JSON, fine for thousands of meetings; add FTS5 if that gets slow.
    public func meetings(search: String = "", limit: Int = 500) throws -> [MeetingRecord] {
        let statement = try prepare("""
            SELECT id, created_at, title, seconds, lines FROM meetings
            WHERE ?1 = '' OR instr(lower(title), lower(?1)) > 0
               OR EXISTS (SELECT 1 FROM json_each(meetings.lines) WHERE instr(lower(json_extract(value, '$.text')), lower(?1)) > 0)
            ORDER BY created_at DESC, id DESC LIMIT ?2
            """, [search, Int64(limit)])
        defer { sqlite3_finalize(statement) }
        var rows: [MeetingRecord] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            let json = Data(String(cString: sqlite3_column_text(statement, 4)).utf8)
            rows.append(MeetingRecord(
                id: sqlite3_column_int64(statement, 0),
                createdAt: Date(timeIntervalSince1970: sqlite3_column_double(statement, 1)),
                title: String(cString: sqlite3_column_text(statement, 2)),
                seconds: sqlite3_column_double(statement, 3),
                lines: (try? JSONDecoder().decode([MeetingLine].self, from: json)) ?? []))
        }
        return rows
    }

    public func deleteMeeting(id: Int64) throws { try run("DELETE FROM meetings WHERE id = ?", [id]) }

    public func deleteAllMeetings() throws { try run("DELETE FROM meetings", []) }

    public func deleteMeetings(olderThan date: Date) throws {
        try run("DELETE FROM meetings WHERE created_at < ?", [date.timeIntervalSince1970])
    }

    private static func json(_ lines: [MeetingLine]) throws -> String { String(decoding: try JSONEncoder().encode(lines), as: UTF8.self) }
}
