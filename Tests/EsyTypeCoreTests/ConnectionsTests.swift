import EsyTypeCore
import Foundation
import Testing

// All Simulated: made-up OAuth clients, tokens and Google replies through a fake transport and an in-memory
// credential store. No network, no Keychain, no live credentials. Real sign-in is a manual check (TESTING.md).

private final class MemoryStore: CredentialStore, @unchecked Sendable {
    private let lock = NSLock()
    private var data: Data?
    var failDelete = false
    init(_ tokens: GoogleTokens? = nil) { data = tokens.flatMap { try? JSONEncoder().encode($0) } }
    func read() throws -> Data? { lock.withLock { data } }
    func write(_ data: Data) throws { lock.withLock { self.data = data } }
    func delete() throws {
        if failDelete { throw KeychainStore.Failure(status: -1) }
        lock.withLock { data = nil }
    }
    var tokens: GoogleTokens? { lock.withLock { data }.flatMap { try? JSONDecoder().decode(GoogleTokens.self, from: $0) } }
}

/// Answers by path, in order; records every request.
private final class FakeGoogle: @unchecked Sendable {
    private let lock = NSLock()
    private var replies: [String: [(Int, String)]]
    private(set) var requests: [URLRequest] = []
    var offline = false
    init(_ replies: [String: [(Int, String)]]) { self.replies = replies }

    var transport: HTTPTransport {
        { request in
            try self.lock.withLock {
                self.requests.append(request)
                if self.offline { throw URLError(.notConnectedToInternet) }
                let path = request.url!.path
                guard var queue = self.replies[path], !queue.isEmpty else { throw URLError(.badServerResponse) }
                let (status, body) = queue.removeFirst()
                self.replies[path] = queue
                return (Data(body.utf8), HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: nil)!)
            }
        }
    }
    func bodies(_ path: String) -> [String] {
        lock.withLock { requests.filter { $0.url!.path == path }.map { String(decoding: $0.httpBody ?? Data(), as: UTF8.self) } }
    }
}

private let client = OAuthClient(clientID: "123-abc.apps.googleusercontent.com", clientSecret: "not-really-secret")
private let t0 = Date(timeIntervalSince1970: 1_800_000_000)
private let fresh = GoogleTokens(refreshToken: "r1", accessToken: "a1", expiresAt: t0 + 3_000)
private let expired = GoogleTokens(refreshToken: "r1", accessToken: "a0", expiresAt: t0 - 10)
private let tokenOK = #"{"access_token":"a2","expires_in":3599,"refresh_token":"r2","scope":"\#(GoogleCalendar.scope)","token_type":"Bearer"}"#
private let eventsJSON = #"""
{"kind":"calendar#events","items":[
 {"id":"e1","status":"confirmed","summary":"Design review","start":{"dateTime":"2027-01-15T10:00:00Z"},"end":{"dateTime":"2027-01-15T11:00:00Z"},
  "description":"<b>Agenda</b><br>Budget   and\nhiring","location":"Room 4","hangoutLink":"https://meet.google.com/abc-defg-hij",
  "attendees":[{"email":"a@example.com","displayName":"Asha"},{"email":"room@resource.calendar.google.com","resource":true},{"email":"b@example.com"}]},
 {"id":"e2","summary":"Holiday","start":{"date":"2027-01-16"},"end":{"date":"2027-01-17"}},
 {"id":"e3","status":"cancelled","summary":"Gone","start":{"dateTime":"2027-01-15T12:00:00Z"},"end":{"dateTime":"2027-01-15T13:00:00Z"}},
 {"id":"e4","start":{"dateTime":"2027-01-15T14:00:00.000+01:00"},"end":{"dateTime":"2027-01-15T15:00:00.000+01:00"},
  "conferenceData":{"entryPoints":[{"entryPointType":"phone","uri":"tel:+44"},{"entryPointType":"video","uri":"https://zoom.example/j/1"}]}},
 {"id":"e5","summary":"No times"}
]}
"""#

private func folder() -> URL {
    let url = FileManager.default.temporaryDirectory.appending(path: "connections-\(UUID().uuidString)")
    try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    return url
}
private func json(_ line: String?) -> [String: Any] {
    (try? JSONSerialization.jsonObject(with: Data((line ?? "").utf8))) as? [String: Any] ?? [:]
}
private func call(_ server: MCPServer, _ tool: String, _ arguments: [String: Any] = [:]) -> [String: Any] {
    let request = try! JSONSerialization.data(withJSONObject: ["jsonrpc": "2.0", "id": 7, "method": "tools/call",
                                                                "params": ["name": tool, "arguments": arguments]])
    return json(server.reply(to: String(decoding: request, as: UTF8.self)))["result"] as? [String: Any] ?? [:]
}
private let meeting = CalendarEvent(id: "e1", title: "Design review", start: t0 + 3_600, end: t0 + 7_200, allDay: false,
                                    location: "Room 4", notes: "Budget", attendees: ["Asha"], meetingLink: "https://meet.google.com/x")

// MARK: OAuth configuration and state

@Test func oauthClientFileIsValidated() throws {
    let installed = #"{"installed":{"client_id":"123-abc.apps.googleusercontent.com","client_secret":"s","redirect_uris":["http://localhost"]}}"#
    #expect(try OAuthClient.parse(Data(installed.utf8)) == OAuthClient(clientID: "123-abc.apps.googleusercontent.com", clientSecret: "s"))
    let noSecret = #"{"installed":{"client_id":"123-abc.apps.googleusercontent.com"}}"#
    #expect(try OAuthClient.parse(Data(noSecret.utf8)).clientSecret == nil)
    for bad in [#"{"web":{"client_id":"123-abc.apps.googleusercontent.com","client_secret":"s"}}"#,
                #"{"installed":{"client_id":"evil.example.com"}}"#,
                #"{"installed":{"client_id":"a b&x=1.apps.googleusercontent.com"}}"#, "not json", "[]"] {
        #expect(throws: CalendarError.self) { try OAuthClient.parse(Data(bad.utf8)) }
    }
    let missing = OAuthClient.load(from: folder().appending(path: "none.json"))
    guard case .failure(.notConfigured) = missing else { Issue.record("missing file must mean not configured"); return }
}

@Test func pkceMatchesRFC7636AndIsFreshEachTime() {
    #expect(PKCE.challenge(for: "dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk") == "E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM")
    let a = PKCE(), b = PKCE()
    #expect(a.verifier.count == 43 && a.verifier != b.verifier && a.state != b.state)
    #expect(a.challenge == PKCE.challenge(for: a.verifier))
}

@Test func authorizationURLAsksOnlyForReadOnlyCalendarWithPKCE() throws {
    let pkce = PKCE()
    let url = GoogleCalendar.authorizationURL(client: client, redirect: "http://127.0.0.1:5000", pkce: pkce)
    let items = Dictionary(uniqueKeysWithValues: URLComponents(url: url, resolvingAgainstBaseURL: false)!.queryItems!.map { ($0.name, $0.value!) })
    #expect(url.host() == "accounts.google.com")
    #expect(items["scope"] == "https://www.googleapis.com/auth/calendar.events.owned.readonly")
    #expect(items["code_challenge_method"] == "S256" && items["code_challenge"] == pkce.challenge && items["state"] == pkce.state)
    #expect(items["redirect_uri"] == "http://127.0.0.1:5000" && items["response_type"] == "code")
    #expect(items["client_secret"] == nil && !url.absoluteString.contains(pkce.verifier))
}

@Test func redirectRequestIsCheckedForState() throws {
    let get = { (target: String) in "GET \(target) HTTP/1.1\r\nHost: 127.0.0.1\r\n\r\n" }
    #expect(try GoogleCalendar.authorizationCode(fromRequest: get("/?state=s1&code=4/abc&scope=x"), state: "s1") == "4/abc")
    #expect(throws: CalendarError.stateMismatch) { try GoogleCalendar.authorizationCode(fromRequest: get("/?state=other&code=c"), state: "s1") }
    #expect(throws: CalendarError.stateMismatch) { try GoogleCalendar.authorizationCode(fromRequest: get("/?code=c"), state: "s1") }
    #expect(throws: CalendarError.denied) { try GoogleCalendar.authorizationCode(fromRequest: get("/?error=access_denied&state=s1"), state: "s1") }
    #expect(throws: CalendarError.malformed) { try GoogleCalendar.authorizationCode(fromRequest: get("/?state=s1"), state: "s1") }
    #expect(try GoogleCalendar.authorizationCode(fromRequest: get("/favicon.ico"), state: "s1") == nil)
    #expect(try GoogleCalendar.authorizationCode(fromRequest: "", state: "s1") == nil)
    #expect(try GoogleCalendar.authorizationCode(fromRequest: "POST /?state=s1&code=c HTTP/1.1", state: "s1") == nil)
}

// MARK: Tokens (in-memory store)

@Test func exchangeKeepsTokensOnlyWhenCalendarWasGranted() async throws {
    let store = MemoryStore()
    let google = FakeGoogle(["/token": [(200, tokenOK)]])
    try await GoogleCalendarClient(client: client, store: store, transport: google.transport, now: { t0 })
        .exchange(code: "c", verifier: "v", redirect: "http://127.0.0.1:1")
    #expect(store.tokens == GoogleTokens(refreshToken: "r2", accessToken: "a2", expiresAt: t0 + 3599))
    let body = google.bodies("/token")[0]
    #expect(body.contains("code_verifier=v") && body.contains("grant_type=authorization_code") && body.contains("redirect_uri=http%3A%2F%2F127.0.0.1%3A1"))

    let unticked = MemoryStore()
    let partial = FakeGoogle(["/token": [(200, #"{"access_token":"a","expires_in":10,"refresh_token":"r","scope":"openid"}"#)]])
    await #expect(throws: CalendarError.denied) {
        try await GoogleCalendarClient(client: client, store: unticked, transport: partial.transport).exchange(code: "c", verifier: "v", redirect: "r")
    }
    #expect(unticked.tokens == nil)

    let refused = FakeGoogle(["/token": [(400, #"{"error":"invalid_grant"}"#)]])
    await #expect(throws: CalendarError.oauth("invalid_grant")) {
        try await GoogleCalendarClient(client: client, store: unticked, transport: refused.transport).exchange(code: "c", verifier: "v", redirect: "r")
    }
}

@Test func expiredAccessTokenIsRefreshedAndKept() async throws {
    let store = MemoryStore(expired)
    let google = FakeGoogle(["/token": [(200, #"{"access_token":"a9","expires_in":3600,"scope":"x"}"#)],
                             "/calendar/v3/calendars/primary/events": [(200, eventsJSON)]])
    let events = try await GoogleCalendarClient(client: client, store: store, transport: google.transport, now: { t0 }).upcomingEvents()
    #expect(events.map(\.id) == ["e1", "e2", "e4"])
    #expect(store.tokens == GoogleTokens(refreshToken: "r1", accessToken: "a9", expiresAt: t0 + 3600)) // refresh token kept
    #expect(google.requests.last?.value(forHTTPHeaderField: "Authorization") == "Bearer a9")
    let query = google.requests.last!.url!.query()!
    #expect(query.contains("singleEvents=true") && query.contains("orderBy=startTime") && query.contains("maxResults=20"))
}

@Test func revokedGrantNeedsReconnectAndForgetsTokens() async throws {
    let store = MemoryStore(expired)
    let google = FakeGoogle(["/token": [(400, #"{"error":"invalid_grant","error_description":"Token has been expired or revoked."}"#)]])
    await #expect(throws: CalendarError.needsReconnect) {
        try await GoogleCalendarClient(client: client, store: store, transport: google.transport, now: { t0 }).upcomingEvents()
    }
    #expect(store.tokens == nil)
    await #expect(throws: CalendarError.needsReconnect) { // nothing stored: never connected
        try await GoogleCalendarClient(client: client, store: MemoryStore(), transport: google.transport).upcomingEvents()
    }
}

@Test func earlyRevokedAccessTokenIsRefreshedOnce() async throws {
    let google = FakeGoogle(["/token": [(200, #"{"access_token":"a3","expires_in":3600}"#)],
                             "/calendar/v3/calendars/primary/events": [(401, "{}"), (200, #"{"items":[]}"#)]])
    let events = try await GoogleCalendarClient(client: client, store: MemoryStore(fresh), transport: google.transport, now: { t0 }).upcomingEvents()
    #expect(events.isEmpty && google.bodies("/token").count == 1)
}

@Test func offlineAndAPIErrorsAreReported() async {
    let offline = FakeGoogle([:])
    offline.offline = true
    await #expect(throws: CalendarError.offline) {
        try await GoogleCalendarClient(client: client, store: MemoryStore(fresh), transport: offline.transport, now: { t0 }).upcomingEvents()
    }
    let failing = FakeGoogle(["/calendar/v3/calendars/primary/events": [(403, #"{"error":{"code":403,"message":"insufficient"}}"#)]])
    await #expect(throws: CalendarError.http(403)) {
        try await GoogleCalendarClient(client: client, store: MemoryStore(fresh), transport: failing.transport, now: { t0 }).upcomingEvents()
    }
    let garbled = FakeGoogle(["/calendar/v3/calendars/primary/events": [(200, "<html>")]])
    await #expect(throws: CalendarError.malformed) {
        try await GoogleCalendarClient(client: client, store: MemoryStore(fresh), transport: garbled.transport, now: { t0 }).upcomingEvents()
    }
}

// MARK: Decoding and safe details

@Test func eventsAreDecodedBoundedAndCleaned() throws {
    let events = try GoogleCalendar.decodeEvents(Data(eventsJSON.utf8))
    #expect(events.map(\.id) == ["e1", "e2", "e4"]) // cancelled and time-less items skipped
    let e1 = events[0]
    #expect(e1.title == "Design review" && !e1.allDay && e1.start == ISO8601DateFormatter().date(from: "2027-01-15T10:00:00Z"))
    #expect(e1.notes == "Agenda Budget and hiring") // HTML and runs of whitespace removed
    #expect(e1.attendees == ["Asha", "b@example.com"]) // rooms aren't people
    #expect(e1.meetingLink == "https://meet.google.com/abc-defg-hij" && e1.location == "Room 4")
    #expect(events[1].allDay && events[1].title == "Holiday")
    #expect(events[2].title == "(No title)" && events[2].meetingLink == "https://zoom.example/j/1")
    let long = #"{"items":[{"id":"x","summary":"\#(String(repeating: "a", count: 900))","start":{"date":"2027-01-01"},"end":{"date":"2027-01-02"}}]}"#
    #expect(try GoogleCalendar.decodeEvents(Data(long.utf8))[0].title.count == 200)
    #expect(try GoogleCalendar.decodeEvents(Data("{}".utf8)).isEmpty)
    #expect(throws: CalendarError.malformed) { try GoogleCalendar.decodeEvents(Data(#"{"items":[{"summary":"no id"}]}"#.utf8)) }
}

@Test func sharedFileHoldsTitleAndTimeUnlessDetailsAreChosen() throws {
    let share = SharedCalendar(url: folder().appending(path: "mcp-calendar.json"))
    try share.write([meeting], details: false, now: t0)
    #expect(share.load()?.events == [meeting.withoutDetails] && share.load()?.details == false)
    #expect(try FileManager.default.attributesOfItem(atPath: share.url.path)[.posixPermissions] as? Int == 0o600)
    let raw = try String(contentsOf: share.url, encoding: .utf8)
    #expect(!raw.contains("Room 4") && !raw.contains("Asha") && !raw.contains("meet.google"))
    try share.write([meeting], details: true, now: t0)
    #expect(share.load()?.events == [meeting])
    try share.delete()
    try share.delete() // already gone is fine
    #expect(share.load() == nil)
}

// MARK: MCP gate, defaults, opt-in, disconnect

@Test func mcpFailsClosedWithoutSharedData() {
    let server = MCPServer(share: SharedCalendar(url: folder().appending(path: "mcp-calendar.json")), now: { t0 })
    for tool in ["list_upcoming_events", "get_event"] {
        let result = call(server, tool, ["id": "e1"])
        #expect(result["isError"] as? Bool == true && result["structuredContent"] == nil)
        #expect((result["content"] as? [[String: Any]])?.first?["text"] as? String == "EsyType isn’t sharing calendar events. In EsyType, open Settings ▸ Connections, connect Google Calendar and turn on sharing with AI apps.")
    }
}

@Test func mcpDefaultsToTitleAndTimeOnly() throws {
    let share = SharedCalendar(url: folder().appending(path: "mcp-calendar.json"))
    try share.write([meeting], details: false, now: t0)
    let server = MCPServer(share: share, now: { t0 })
    let content = call(server, "list_upcoming_events")["structuredContent"] as! [String: Any]
    let event = (content["events"] as! [[String: Any]])[0]
    #expect(Set(event.keys) == ["id", "title", "start", "end", "allDay"])
    #expect(event["title"] as? String == "Design review" && content["detailsShared"] as? Bool == false)
    let one = call(server, "get_event", ["id": "e1"])["structuredContent"] as! [String: Any]
    #expect(Set((one["event"] as! [String: Any]).keys) == ["id", "title", "start", "end", "allDay"])

    // A file that says "no details" but holds them (edited by hand) still shares none.
    var tampered = share.load()!
    tampered.events = [meeting]
    let encoder = JSONEncoder()
    encoder.dateEncodingStrategy = .iso8601
    try encoder.encode(tampered).write(to: share.url)
    #expect(Set(((call(server, "list_upcoming_events")["structuredContent"] as! [String: Any])["events"] as! [[String: Any]])[0].keys)
            == ["id", "title", "start", "end", "allDay"])
}

@Test func mcpSharesDetailsOnlyAfterOptIn() throws {
    let share = SharedCalendar(url: folder().appending(path: "mcp-calendar.json"))
    try share.write([meeting], details: true, now: t0)
    let content = call(MCPServer(share: share, now: { t0 }), "list_upcoming_events")["structuredContent"] as! [String: Any]
    let event = (content["events"] as! [[String: Any]])[0]
    #expect(event["location"] as? String == "Room 4" && event["attendees"] as? [String] == ["Asha"] && content["detailsShared"] as? Bool == true)
}

@Test func mcpTimesKeepTheMacsTimeZone() throws {
    // All-day 16 Jan parsed in Kolkata is 15 Jan 18:30 UTC; AI apps must still see 16 Jan.
    let kolkata = TimeZone(identifier: "Asia/Kolkata")!
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = kolkata
    let day = calendar.date(from: DateComponents(year: 2027, month: 1, day: 16))!
    let share = SharedCalendar(url: folder().appending(path: "mcp-calendar.json"))
    try share.write([CalendarEvent(id: "h", title: "Holiday", start: day, end: day + 86_400, allDay: true)], details: false, now: t0)
    let content = call(MCPServer(share: share, now: { t0 }, timeZone: kolkata), "list_upcoming_events")["structuredContent"] as! [String: Any]
    let event = (content["events"] as! [[String: Any]])[0]
    #expect(event["start"] as? String == "2027-01-16T00:00:00+05:30" && event["end"] as? String == "2027-01-17T00:00:00+05:30")
    #expect((content["sharedAt"] as? String)?.hasSuffix("+05:30") == true)
    let utc = call(MCPServer(share: share, now: { t0 }, timeZone: TimeZone(identifier: "UTC")!), "get_event", ["id": "h"])["structuredContent"] as! [String: Any]
    #expect((utc["event"] as! [String: Any])["start"] as? String == "2027-01-15T18:30:00Z")
}

@Test func mcpDropsEndedEventsAndBoundsTheList() throws {
    let share = SharedCalendar(url: folder().appending(path: "mcp-calendar.json"))
    let many = (0..<30).map { CalendarEvent(id: "e\($0)", title: "M\($0)", start: t0 + Double($0) * 60, end: t0 + Double($0) * 60 + 30, allDay: false) }
    try share.write(many, details: false, now: t0)
    let server = MCPServer(share: share, now: { t0 + 100 }) // e0 and e1 have ended
    let ids = { (args: [String: Any]) in
        ((call(server, "list_upcoming_events", args)["structuredContent"] as! [String: Any])["events"] as! [[String: Any]]).map { $0["id"] as! String }
    }
    #expect(ids([:]).first == "e2" && ids([:]).count == 10)
    #expect(ids(["limit": 500]).count == 20 && ids(["limit": 0]).count == 1)
    #expect(call(server, "get_event", ["id": "e0"])["isError"] as? Bool == true)
    #expect(call(server, "get_event", ["id": "e5"])["isError"] as? Bool == false)
}

@Test func disconnectRemovesLocalAccessEvenIfRevokeFails() async throws {
    let share = SharedCalendar(url: folder().appending(path: "mcp-calendar.json"))
    try share.write([meeting], details: true, now: t0)
    let store = MemoryStore(fresh)
    let google = FakeGoogle([:]) // revoke fails: no reply
    try await GoogleCalendarClient.disconnect(store: store, share: share, transport: google.transport)
    #expect(store.tokens == nil && share.load() == nil)
    #expect(google.bodies("/revoke") == ["token=r1"])
    #expect(call(MCPServer(share: share, now: { t0 }), "list_upcoming_events")["isError"] as? Bool == true)
    await #expect(throws: CalendarError.needsReconnect) {
        try await GoogleCalendarClient(client: client, store: store, transport: google.transport).upcomingEvents()
    }

    // If the Keychain refuses, the shared events are still gone and the failure is reported.
    try share.write([meeting], details: false, now: t0)
    let stuck = MemoryStore(fresh)
    stuck.failDelete = true
    await #expect(throws: KeychainStore.Failure.self) { try await GoogleCalendarClient.disconnect(store: stuck, share: share, transport: google.transport) }
    #expect(share.load() == nil)
}

// MARK: Protocol

@Test func mcpProtocolSmokeTest() throws {
    let share = SharedCalendar(url: folder().appending(path: "mcp-calendar.json"))
    try share.write([meeting], details: false, now: t0)
    let server = MCPServer(share: share, now: { t0 })
    let start = json(server.reply(to: #"{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-06-18","capabilities":{},"clientInfo":{"name":"test","version":"1"}}}"#))
    let result = start["result"] as! [String: Any]
    #expect(start["id"] as? Int == 1 && result["protocolVersion"] as? String == "2025-06-18")
    #expect(Set((result["capabilities"] as! [String: Any]).keys) == ["tools"]) // no resources, prompts or sampling
    #expect((result["serverInfo"] as! [String: Any])["name"] as? String == "esytype")
    let unknownVersion = json(server.reply(to: #"{"jsonrpc":"2.0","id":"a","method":"initialize","params":{"protocolVersion":"1999-01-01"}}"#))
    #expect(unknownVersion["id"] as? String == "a" && (unknownVersion["result"] as! [String: Any])["protocolVersion"] as? String == "2025-11-25")
    #expect(server.reply(to: #"{"jsonrpc":"2.0","method":"notifications/initialized"}"#) == nil)
    #expect(json(server.reply(to: #"{"jsonrpc":"2.0","id":2,"method":"ping"}"#))["result"] as? [String: Any] != nil)

    let tools = (json(server.reply(to: #"{"jsonrpc":"2.0","id":3,"method":"tools/list"}"#))["result"] as! [String: Any])["tools"] as! [[String: Any]]
    #expect(tools.map { $0["name"] as! String } == ["list_upcoming_events", "get_event"])
    #expect(tools.allSatisfy { ($0["annotations"] as! [String: Any])["readOnlyHint"] as? Bool == true })

    let listed = call(server, "list_upcoming_events")
    let text = ((listed["content"] as! [[String: Any]])[0]["text"] as! String)
    #expect(json(text)["events"] != nil) // the text block carries the same JSON
    let reply = server.reply(to: #"{"jsonrpc":"2.0","id":4,"method":"tools/call","params":{"name":"list_upcoming_events"}}"#)!
    #expect(!reply.contains("\n")) // one message per line on stdio

    let code = { (line: String) in (json(server.reply(to: line))["error"] as? [String: Any])?["code"] as? Int }
    #expect(code(#"{"jsonrpc":"2.0","id":5,"method":"server/discover"}"#) == -32601) // 2026 clients fall back to initialize
    #expect(code(#"{"jsonrpc":"2.0","id":6,"method":"tools/call","params":{"name":"create_event"}}"#) == -32602)
    #expect(code("{not json") == -32700)
    #expect(code(#"[{"jsonrpc":"2.0","id":8,"method":"ping"}]"#) == -32600)
    #expect(server.reply(to: #"{"jsonrpc":"2.0","id":9,"result":{}}"#) == nil)
}

/// Regression: MCP can't reach History, Scratchpad, Dictionary, Snippets or audio, even sitting next to them.
@Test func mcpNeverReturnsOtherEsyTypeData() throws {
    let dir = folder()
    let marker = "SECRET-DICTATION-7f3a"
    for name in ["history.sqlite", "notes.json", "scratchpad.txt", "dictionary.json", "snippets.json", "insights.json", "audio.wav"] {
        try Data("\(marker) \(name)".utf8).write(to: dir.appending(path: name))
    }
    let share = SharedCalendar(url: dir.appending(path: "mcp-calendar.json"))
    try share.write([meeting], details: true, now: t0)
    let server = MCPServer(share: share, now: { t0 })
    var replies: [String] = []
    for method in ["initialize", "tools/list", "resources/list", "resources/read", "prompts/list", "prompts/get", "history/list",
                   "completion/complete", "logging/setLevel", "sampling/createMessage"] {
        replies.append(server.reply(to: #"{"jsonrpc":"2.0","id":1,"method":"\#(method)","params":{"uri":"file://\#(dir.path)/history.sqlite","name":"history"}}"#) ?? "")
    }
    for tool in ["list_upcoming_events", "get_event", "history", "read_file", "scratchpad", "dictionary", "snippets"] {
        for args: [String: Any] in [[:], ["id": "../history.sqlite"], ["id": dir.appending(path: "notes.json").path], ["limit": 20]] {
            let request = try JSONSerialization.data(withJSONObject: ["jsonrpc": "2.0", "id": 1, "method": "tools/call", "params": ["name": tool, "arguments": args]])
            replies.append(server.reply(to: String(decoding: request, as: UTF8.self)) ?? "")
        }
    }
    #expect(!replies.joined().contains(marker))
    #expect(!replies.joined().contains(dir.path)) // no file paths leak
}

@Test func setupSnippetsAreValidAndQuoted() throws {
    let path = "/Applications/Esy Type's.app/Contents/MacOS/EsyType"
    for app in ["Claude Desktop", "Cursor"] {
        let config = json(MCPServer.setup(for: app, executable: path))
        let server = (config["mcpServers"] as! [String: Any])["esytype"] as! [String: Any]
        #expect(server["command"] as? String == path && server["args"] as? [String] == ["--mcp"])
    }
    #expect(((json(MCPServer.setup(for: "Cursor", executable: path))["mcpServers"] as! [String: Any])["esytype"] as! [String: Any])["type"] as? String == "stdio")
    #expect(MCPServer.setup(for: "Claude Code", executable: path)
            == #"claude mcp add --transport stdio esytype -- '/Applications/Esy Type'\''s.app/Contents/MacOS/EsyType' --mcp"#)
}
