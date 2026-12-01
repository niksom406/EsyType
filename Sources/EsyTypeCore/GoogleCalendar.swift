import CryptoKit
import Foundation
import Security

/// Google Calendar, read-only (ARCHITECTURE ADR-30): OAuth 2.0 authorization code + PKCE with a loopback redirect,
/// tokens in the Keychain, upcoming events of the primary calendar fetched only when the app asks.
public enum GoogleCalendar {
    /// The narrowest scope that reads events on calendars the user owns (their primary calendar included).
    public static let scope = "https://www.googleapis.com/auth/calendar.events.owned.readonly"
    static let authURL = URL(string: "https://accounts.google.com/o/oauth2/v2/auth")!
    static let tokenURL = URL(string: "https://oauth2.googleapis.com/token")!
    static let revokeURL = URL(string: "https://oauth2.googleapis.com/revoke")!
    static let eventsURL = URL(string: "https://www.googleapis.com/calendar/v3/calendars/primary/events")!

    public static func authorizationURL(client: OAuthClient, redirect: String, pkce: PKCE) -> URL {
        var components = URLComponents(url: authURL, resolvingAgainstBaseURL: false)!
        components.queryItems = [
            .init(name: "client_id", value: client.clientID), .init(name: "redirect_uri", value: redirect),
            .init(name: "response_type", value: "code"), .init(name: "scope", value: scope),
            .init(name: "code_challenge", value: pkce.challenge), .init(name: "code_challenge_method", value: "S256"),
            .init(name: "state", value: pkce.state),
        ]
        return components.url!
    }

    /// The code from the browser's request to the loopback redirect ("GET /?code=…&state=… HTTP/1.1").
    /// nil: not the redirect (a favicon or an empty pre-connection), keep waiting.
    public static func authorizationCode(fromRequest request: String, state: String) throws -> String? {
        let parts = request.prefix { $0 != "\r" && $0 != "\n" }.split(separator: " ")
        guard parts.count >= 2, parts[0] == "GET", let target = URLComponents(string: String(parts[1])),
              target.path == "/" else { return nil }
        let items = target.queryItems ?? []
        func value(_ name: String) -> String? { items.first { $0.name == name }?.value }
        guard value("state") == state else { throw CalendarError.stateMismatch }
        if let error = value("error") { throw error == "access_denied" ? CalendarError.denied : CalendarError.oauth(error) }
        guard let code = value("code"), !code.isEmpty else { throw CalendarError.malformed }
        return code
    }

    /// Google's events list → safe, bounded events. Cancelled events and items without a usable time are skipped.
    public static func decodeEvents(_ data: Data) throws -> [CalendarEvent] {
        struct List: Decodable { var items: [Item]? }
        struct Item: Decodable {
            var id: String; var status: String?; var summary: String?; var description: String?; var location: String?
            var start: Time?; var end: Time?; var attendees: [Person]?; var hangoutLink: String?; var conferenceData: Conference?
        }
        struct Time: Decodable { var dateTime: String?; var date: String? }
        struct Person: Decodable { var email: String?; var displayName: String?; var resource: Bool? }
        struct Conference: Decodable { var entryPoints: [Entry]? }
        struct Entry: Decodable { var entryPointType: String?; var uri: String? }

        guard let list = try? JSONDecoder().decode(List.self, from: data) else { throw CalendarError.malformed }
        let instant = ISO8601DateFormatter()
        let fractional = ISO8601DateFormatter()
        fractional.formatOptions.insert(.withFractionalSeconds)
        let day = DateFormatter()
        day.calendar = Calendar(identifier: .gregorian)
        day.locale = Locale(identifier: "en_US_POSIX")
        day.dateFormat = "yyyy-MM-dd" // all-day events: midnight in this Mac's time zone
        func date(_ time: Time?) -> (Date, Bool)? {
            if let s = time?.dateTime, let d = instant.date(from: s) ?? fractional.date(from: s) { return (d, false) }
            if let s = time?.date, let d = day.date(from: s) { return (d, true) }
            return nil
        }
        func text(_ s: String?, _ limit: Int) -> String? {
            let t = s?.replacingOccurrences(of: "<[^>]+>", with: " ", options: .regularExpression) // descriptions can be HTML
                .split(whereSeparator: \.isWhitespace).joined(separator: " ")
            return t.flatMap { $0.isEmpty ? nil : String($0.prefix(limit)) }
        }
        return (list.items ?? []).compactMap { item in
            guard item.status != "cancelled", let (start, allDay) = date(item.start), let (end, _) = date(item.end) else { return nil }
            let video = item.conferenceData?.entryPoints?.first { $0.entryPointType == "video" }?.uri
            let link = [item.hangoutLink, video].compactMap { $0 }.first { $0.hasPrefix("https://") }
            let people = (item.attendees ?? []).filter { $0.resource != true }.compactMap { text($0.displayName ?? $0.email, 200) }
            return CalendarEvent(id: String(item.id.prefix(1024)), title: text(item.summary, 200) ?? "(No title)",
                                 start: start, end: end, allDay: allDay,
                                 location: text(item.location, 300), notes: text(item.description, 1000),
                                 attendees: people.isEmpty ? nil : Array(people.prefix(20)), meetingLink: link.flatMap { text($0, 500) })
        }
    }
}

/// An upcoming event. Everything after `allDay` is sensitive and shared with AI apps only if the user opts in.
public struct CalendarEvent: Codable, Equatable, Sendable, Identifiable {
    public var id: String
    public var title: String
    public var start: Date
    public var end: Date
    public var allDay: Bool
    public var location: String?
    public var notes: String?
    public var attendees: [String]?
    public var meetingLink: String?

    public init(id: String, title: String, start: Date, end: Date, allDay: Bool, location: String? = nil,
                notes: String? = nil, attendees: [String]? = nil, meetingLink: String? = nil) {
        (self.id, self.title, self.start, self.end, self.allDay) = (id, title, start, end, allDay)
        (self.location, self.notes, self.attendees, self.meetingLink) = (location, notes, attendees, meetingLink)
    }

    /// Title and time only: the default for AI apps.
    public var withoutDetails: CalendarEvent { CalendarEvent(id: id, title: title, start: start, end: end, allDay: allDay) }
}

public enum CalendarError: Error, Equatable, LocalizedError {
    case notConfigured(String)
    case denied
    case stateMismatch
    case oauth(String)
    case timedOut
    case offline
    case needsReconnect
    case http(Int)
    case malformed

    public var errorDescription: String? {
        switch self {
        case .notConfigured(let reason): reason
        case .denied: "Calendar access wasn’t allowed in Google’s consent screen."
        case .stateMismatch: "The sign-in reply didn’t match this request, so it was ignored. Try again."
        case .oauth(let code): "Google sign-in failed (\(code))."
        case .timedOut: "Sign-in timed out. Try again."
        case .offline: "You’re offline. Connect to the internet and try again."
        case .needsReconnect: "Google Calendar access expired or was removed. Connect again."
        case .http(let status): "Google Calendar returned an error (HTTP \(status)). Try again later."
        case .malformed: "Google sent a reply EsyType couldn’t read."
        }
    }
}

/// The owner's Google OAuth client for a Desktop app, from Google Cloud Console's "Download JSON".
/// Kept in ~/Library/Application Support/EsyType/google-oauth-client.json (0600), never in the app or the repository.
public struct OAuthClient: Equatable, Sendable {
    public let clientID: String
    /// Google issues one for Desktop clients but says such apps can't keep it secret; optional in the token request.
    public let clientSecret: String?

    public init(clientID: String, clientSecret: String?) { (self.clientID, self.clientSecret) = (clientID, clientSecret) }

    public static var fileURL: URL { ListFile<String>.inSupportFolder("google-oauth-client.json") }

    public static func parse(_ data: Data) throws -> OAuthClient {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw CalendarError.notConfigured("That file isn’t a Google OAuth client file (JSON).")
        }
        guard let installed = root["installed"] as? [String: Any] else {
            throw CalendarError.notConfigured(root["web"] != nil
                ? "That’s a Web application client. Create an OAuth client of type Desktop app."
                : "That file isn’t a Google OAuth client for a Desktop app.")
        }
        let id = installed["client_id"] as? String ?? ""
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: ".-_"))
        guard id.hasSuffix(".apps.googleusercontent.com"), id.count < 200,
              id.unicodeScalars.allSatisfy({ allowed.contains($0) && $0.isASCII }) else {
            throw CalendarError.notConfigured("The client file has no valid Google client ID.")
        }
        let secret = (installed["client_secret"] as? String).flatMap { $0.isEmpty ? nil : $0 }
        return OAuthClient(clientID: id, clientSecret: secret)
    }

    public static func load(from url: URL = fileURL) -> Result<OAuthClient, CalendarError> {
        guard let data = try? Data(contentsOf: url) else {
            return .failure(.notConfigured("Google Calendar needs an OAuth client for a Desktop app from your Google Cloud project. EsyType doesn’t include one."))
        }
        return Result { try parse(data) }.mapError { $0 as? CalendarError ?? .malformed }
    }
}

/// PKCE (RFC 7636, S256) and the CSRF `state`, new for every sign-in.
public struct PKCE: Sendable {
    public let verifier: String
    public let challenge: String
    public let state: String

    public init() { self.init(verifier: Self.random(32), state: Self.random(16)) }
    init(verifier: String, state: String) { (self.verifier, self.state, challenge) = (verifier, state, Self.challenge(for: verifier)) }

    public static func challenge(for verifier: String) -> String { Data(SHA256.hash(data: Data(verifier.utf8))).base64URL }

    static func random(_ count: Int) -> String {
        var bytes = [UInt8](repeating: 0, count: count)
        precondition(SecRandomCopyBytes(kSecRandomDefault, count, &bytes) == errSecSuccess, "no secure random bytes")
        return Data(bytes).base64URL
    }
}

extension Data {
    var base64URL: String {
        base64EncodedString().replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}

public struct GoogleTokens: Codable, Equatable, Sendable {
    public var refreshToken: String
    public var accessToken: String
    public var expiresAt: Date

    public init(refreshToken: String, accessToken: String, expiresAt: Date) {
        (self.refreshToken, self.accessToken, self.expiresAt) = (refreshToken, accessToken, expiresAt)
    }
}

/// Where the tokens live. The app uses the Keychain; tests use an in-memory double.
public protocol CredentialStore: Sendable {
    func read() throws -> Data?
    func write(_ data: Data) throws
    func delete() throws
}

/// One generic-password item in the login Keychain, this Mac only.
public struct KeychainStore: CredentialStore {
    public struct Failure: Error, Equatable { public let status: OSStatus; public init(status: OSStatus) { self.status = status } }
    let service: String
    let account: String

    public init(service: String, account: String) { (self.service, self.account) = (service, account) }

    private var query: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service, kSecAttrAccount as String: account]
    }

    public func read() throws -> Data? {
        var item: CFTypeRef?
        let status = SecItemCopyMatching(query.merging([kSecReturnData as String: true, kSecMatchLimit as String: kSecMatchLimitOne]) { $1 } as CFDictionary, &item)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess else { throw Failure(status: status) }
        return item as? Data
    }

    public func write(_ data: Data) throws {
        try delete()
        let status = SecItemAdd(query.merging([kSecValueData as String: data, kSecAttrSynchronizable as String: false]) { $1 } as CFDictionary, nil)
        guard status == errSecSuccess else { throw Failure(status: status) }
    }

    public func delete() throws {
        let status = SecItemDelete(query as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else { throw Failure(status: status) }
    }
}

public typealias HTTPTransport = @Sendable (URLRequest) async throws -> (Data, URLResponse)

/// Token exchange, refresh, events and revocation. Network only through `transport`.
public struct GoogleCalendarClient: Sendable {
    /// Ephemeral: no cookies, no cache on disk.
    public static let session = URLSession(configuration: .ephemeral)
    public static let liveTransport: HTTPTransport = { try await session.data(for: $0) }

    let client: OAuthClient
    let store: any CredentialStore
    let transport: HTTPTransport
    let now: @Sendable () -> Date

    public init(client: OAuthClient, store: any CredentialStore, transport: @escaping HTTPTransport = liveTransport,
                now: @escaping @Sendable () -> Date = Date.init) {
        (self.client, self.store, self.transport, self.now) = (client, store, transport, now)
    }

    public static func isConnected(_ store: any CredentialStore) -> Bool { ((try? store.read()) ?? nil) != nil }

    /// Swaps the authorization code for tokens and keeps them only if calendar access was really granted.
    public func exchange(code: String, verifier: String, redirect: String) async throws {
        let reply = try await token(["grant_type": "authorization_code", "code": code, "code_verifier": verifier,
                                     "redirect_uri": redirect])
        // Google's consent screen lets people untick a permission: then the scope is missing.
        guard reply.scope?.split(separator: " ").contains(Substring(GoogleCalendar.scope)) ?? true else { throw CalendarError.denied }
        guard let refresh = reply.refresh_token else { throw CalendarError.malformed }
        try save(GoogleTokens(refreshToken: refresh, accessToken: reply.access_token, expiresAt: now() + Double(reply.expires_in)))
    }

    /// Up to `limit` events starting in the next `days` days, soonest first.
    public func upcomingEvents(days: Int = 7, limit: Int = 20) async throws -> [CalendarEvent] {
        let start = now()
        var components = URLComponents(url: GoogleCalendar.eventsURL, resolvingAgainstBaseURL: false)!
        let iso = ISO8601DateFormatter()
        components.queryItems = [
            .init(name: "timeMin", value: iso.string(from: start)),
            .init(name: "timeMax", value: iso.string(from: start + Double(days) * 86_400)),
            .init(name: "singleEvents", value: "true"), .init(name: "orderBy", value: "startTime"),
            .init(name: "maxResults", value: String(limit)),
        ]
        var forceRefresh = false
        for _ in 0..<2 {
            var request = URLRequest(url: components.url!)
            request.setValue("Bearer \(try await accessToken(forceRefresh: forceRefresh))", forHTTPHeaderField: "Authorization")
            let (data, status) = try await send(request)
            if status == 401 { forceRefresh = true; continue } // the access token was revoked early: refresh once
            guard (200..<300).contains(status) else { throw CalendarError.http(status) }
            return try GoogleCalendar.decodeEvents(data)
        }
        throw CalendarError.needsReconnect
    }

    /// Local access goes first, so it's gone even if Google can't be reached; then Google is asked to revoke the grant.
    public static func disconnect(store: any CredentialStore, share: SharedCalendar, transport: HTTPTransport = liveTransport) async throws {
        let tokens = ((try? store.read()) ?? nil).flatMap { try? JSONDecoder().decode(GoogleTokens.self, from: $0) }
        try share.delete()
        try store.delete()
        guard let tokens else { return }
        var request = URLRequest(url: GoogleCalendar.revokeURL)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.httpBody = form(["token": tokens.refreshToken])
        _ = try? await transport(request) // best effort: Google also drops unused grants
    }

    func accessToken(forceRefresh: Bool = false) async throws -> String {
        guard let data = try store.read(), var tokens = try? JSONDecoder().decode(GoogleTokens.self, from: data) else {
            throw CalendarError.needsReconnect
        }
        if !forceRefresh, tokens.expiresAt > now() + 60 { return tokens.accessToken }
        let reply: TokenReply
        do {
            reply = try await token(["grant_type": "refresh_token", "refresh_token": tokens.refreshToken])
        } catch CalendarError.oauth("invalid_grant") {
            try? store.delete() // revoked or expired: these tokens will never work again
            throw CalendarError.needsReconnect
        }
        tokens.accessToken = reply.access_token
        tokens.expiresAt = now() + Double(reply.expires_in)
        try save(tokens)
        return tokens.accessToken
    }

    private struct TokenReply: Decodable {
        var access_token: String; var expires_in: Int; var refresh_token: String?; var scope: String?
    }

    private func token(_ fields: [String: String]) async throws -> TokenReply {
        var request = URLRequest(url: GoogleCalendar.tokenURL)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        var body = fields
        body["client_id"] = client.clientID
        body["client_secret"] = client.clientSecret
        request.httpBody = Self.form(body)
        let (data, status) = try await send(request)
        guard (200..<300).contains(status) else {
            struct Failure: Decodable { var error: String }
            if let code = try? JSONDecoder().decode(Failure.self, from: data).error { throw CalendarError.oauth(code) }
            throw CalendarError.http(status)
        }
        guard let reply = try? JSONDecoder().decode(TokenReply.self, from: data) else { throw CalendarError.malformed }
        return reply
    }

    private func send(_ request: URLRequest) async throws -> (Data, Int) {
        do {
            let (data, response) = try await transport(request)
            return (data, (response as? HTTPURLResponse)?.statusCode ?? 0)
        } catch let error as URLError where [.notConnectedToInternet, .networkConnectionLost, .cannotFindHost,
                                              .cannotConnectToHost, .timedOut, .dnsLookupFailed].contains(error.code) {
            throw CalendarError.offline
        }
    }

    private func save(_ tokens: GoogleTokens) throws { try store.write(try JSONEncoder().encode(tokens)) }

    static func form(_ fields: [String: String]) -> Data {
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        return Data(fields.sorted { $0.key < $1.key }
            .map { "\($0.key)=\($0.value.addingPercentEncoding(withAllowedCharacters: allowed) ?? "")" }
            .joined(separator: "&").utf8)
    }
}

/// What the user approved for AI apps: ~/Library/Application Support/EsyType/mcp-calendar.json (0600).
/// Written by the app only while Google Calendar is connected and sharing is on, deleted otherwise.
/// The MCP server reads this file and nothing else.
public struct SharedCalendar: Sendable {
    public struct File: Codable, Equatable, Sendable {
        public var sharedAt: Date
        public var details: Bool
        public var events: [CalendarEvent]
    }

    public let url: URL
    public init(url: URL) { self.url = url }
    public static let standard = SharedCalendar(url: ListFile<String>.inSupportFolder("mcp-calendar.json"))

    public func write(_ events: [CalendarEvent], details: Bool, now: Date = Date()) throws {
        let file = File(sharedAt: now, details: details, events: details ? events : events.map(\.withoutDetails))
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try encoder.encode(file).write(to: url, options: .atomic)
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
    }

    public func load() -> File? {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return (try? Data(contentsOf: url)).flatMap { try? decoder.decode(File.self, from: $0) }
    }

    public func delete() throws {
        do { try FileManager.default.removeItem(at: url) } catch CocoaError.fileNoSuchFile {}
    }
}
