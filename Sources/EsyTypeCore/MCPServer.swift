import Foundation

/// EsyType's MCP server (ARCHITECTURE ADR-30): JSON-RPC 2.0 over stdio, one message per line, launched by the AI app.
/// Read-only. Its only data is `SharedCalendar`: nothing from History, Scratchpad, Dictionary, Snippets or audio.
/// Speaks the initialize-based protocol (2025-11-25 and earlier); 2026-07-28 clients probe with `server/discover`,
/// get "method not found" and fall back to initialize, as that spec says.
public struct MCPServer: Sendable {
    public static let versions = ["2025-11-25", "2025-06-18", "2025-03-26", "2024-11-05"]
    static let notSharing = "EsyType isn’t sharing calendar events. In EsyType, open Settings ▸ Connections, connect Google Calendar and turn on sharing with AI apps."

    let share: SharedCalendar
    let now: @Sendable () -> Date
    let timeZone: TimeZone

    public init(share: SharedCalendar, now: @escaping @Sendable () -> Date = Date.init, timeZone: TimeZone = .current) {
        (self.share, self.now, self.timeZone) = (share, now, timeZone)
    }

    /// One line in; at most one line out (nil for notifications and replies).
    public func reply(to line: String) -> String? {
        guard let object = try? JSONSerialization.jsonObject(with: Data(line.utf8)) else { return error(NSNull(), -32700, "Parse error") }
        guard let message = object as? [String: Any], message["jsonrpc"] as? String == "2.0" else {
            return error(NSNull(), -32600, "Invalid Request") // batches included: MCP sends one message per line
        }
        guard let method = message["method"] as? String else { return nil } // a reply; this server never asks anything
        guard let id = message["id"], id is String || id is NSNumber else { return nil } // a notification, e.g. initialized
        let params = message["params"] as? [String: Any] ?? [:]
        switch method {
        case "initialize":
            let asked = params["protocolVersion"] as? String ?? ""
            return result(id, [
                "protocolVersion": Self.versions.contains(asked) ? asked : Self.versions[0],
                "capabilities": ["tools": [String: Any]()],
                "serverInfo": ["name": "esytype", "title": "EsyType", "version": Self.version],
                "instructions": "Read-only access to upcoming Google Calendar events the user chose to share in EsyType. Titles and times only, unless the user also chose to share details.",
            ])
        case "ping": return result(id, [String: Any]())
        case "tools/list": return result(id, ["tools": Self.tools])
        case "tools/call": return call(id, params)
        default: return error(id, -32601, "Method not found")
        }
    }

    static var tools: [[String: Any]] {
        let readOnly: [String: Any] = ["readOnlyHint": true, "destructiveHint": false, "idempotentHint": true, "openWorldHint": false]
        return [
            ["name": "list_upcoming_events", "title": "Upcoming calendar events",
             "description": "Upcoming events (next 7 days) from the Google Calendar the user connected to EsyType and chose to share, soonest first. Titles and times; location, notes, attendees and meeting link only if the user chose to share details.",
             "inputSchema": ["type": "object", "additionalProperties": false,
                             "properties": ["limit": ["type": "integer", "minimum": 1, "maximum": 20, "description": "At most this many events (default 10)."]]],
             "annotations": readOnly],
            ["name": "get_event", "title": "One calendar event",
             "description": "One shared upcoming event by the id from list_upcoming_events.",
             "inputSchema": ["type": "object", "additionalProperties": false, "required": ["id"],
                             "properties": ["id": ["type": "string", "maxLength": 1024]]],
             "annotations": readOnly],
        ]
    }

    private func call(_ id: Any, _ params: [String: Any]) -> String {
        let name = params["name"] as? String ?? ""
        let arguments = params["arguments"] as? [String: Any] ?? [:]
        guard Self.tools.contains(where: { $0["name"] as? String == name }) else { return error(id, -32602, "Unknown tool: \(name.prefix(100))") }
        guard let file = share.load() else { return toolResult(id, text: Self.notSharing) }
        // Ended events are no longer shared; details only if the user opted in, even if the file says otherwise.
        let events = file.events.filter { $0.end > now() }.map { file.details ? $0 : $0.withoutDetails }
        var content: [String: Any] = ["sharedAt": dates.string(from: file.sharedAt), "detailsShared": file.details]
        if name == "get_event" {
            guard let wanted = arguments["id"] as? String, let event = events.first(where: { $0.id == wanted }) else {
                return toolResult(id, text: "No shared upcoming event has that id.")
            }
            content["event"] = json(event)
        } else {
            let limit = min(max(arguments["limit"] as? Int ?? 10, 1), 20)
            content["events"] = events.prefix(limit).map(json)
        }
        return toolResult(id, structured: content)
    }

    /// Times in this Mac's time zone, with its offset, so AI apps get the user's day right (all-day events are local midnight).
    private var dates: DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = timeZone
        formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ssXXXXX"
        return formatter
    }

    private func json(_ event: CalendarEvent) -> Any {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .formatted(dates)
        return (try? encoder.encode(event)).flatMap { try? JSONSerialization.jsonObject(with: $0) } ?? [String: Any]()
    }

    private func toolResult(_ id: Any, text: String) -> String {
        result(id, ["content": [["type": "text", "text": text]], "isError": true])
    }

    private func toolResult(_ id: Any, structured: [String: Any]) -> String {
        result(id, ["content": [["type": "text", "text": Self.encode(structured)]], "structuredContent": structured, "isError": false])
    }

    private func result(_ id: Any, _ result: Any) -> String { Self.encode(["jsonrpc": "2.0", "id": id, "result": result]) }
    private func error(_ id: Any, _ code: Int, _ message: String) -> String {
        Self.encode(["jsonrpc": "2.0", "id": id, "error": ["code": code, "message": message]])
    }

    /// One line: JSONSerialization escapes newlines inside strings.
    static func encode(_ object: Any) -> String {
        (try? JSONSerialization.data(withJSONObject: object, options: [.sortedKeys, .withoutEscapingSlashes]))
            .map { String(decoding: $0, as: UTF8.self) } ?? #"{"jsonrpc":"2.0","id":null,"error":{"code":-32603,"message":"Internal error"}}"#
    }

    static var version: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "development" }

    /// Setup text for AI apps that launch local stdio servers. `executable` is EsyType's own binary.
    public static func setup(for app: String, executable: String) -> String {
        let quoted = (try? JSONEncoder.slashless.encode(executable)).map { String(decoding: $0, as: UTF8.self) } ?? "\"\""
        switch app {
        case "Claude Code":
            return "claude mcp add --transport stdio esytype -- '\(executable.replacingOccurrences(of: "'", with: #"'\''"#))' --mcp"
        case "Cursor":
            return "{\n  \"mcpServers\": {\n    \"esytype\": {\n      \"type\": \"stdio\",\n      \"command\": \(quoted),\n      \"args\": [\"--mcp\"]\n    }\n  }\n}"
        default:
            return "{\n  \"mcpServers\": {\n    \"esytype\": {\n      \"command\": \(quoted),\n      \"args\": [\"--mcp\"]\n    }\n  }\n}"
        }
    }
}

private extension JSONEncoder {
    static var slashless: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .withoutEscapingSlashes
        return encoder
    }
}
