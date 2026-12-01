import AppKit
import EsyTypeCore
import Network
import OSLog

/// Google Calendar for the Connect your apps page (ADR-30). Events are fetched only when the page opens or the user
/// presses Refresh, kept in memory, and written for AI apps only while sharing is on.
@MainActor @Observable
final class CalendarConnection {
    private static let log = Logger(subsystem: "co.uk.esyai.esytype", category: "connections")
    private static let store = KeychainStore(service: "co.uk.esyai.esytype.google-calendar", account: "google")
    private let share = SharedCalendar.standard

    private(set) var hasClient = false
    private(set) var connected = false
    private(set) var connecting = false
    private(set) var loading = false
    private(set) var events: [CalendarEvent] = []
    private(set) var shared: SharedCalendar.File?
    var message: String?
    private var signIn: Task<Void, Never>?

    /// Until EsyAI ships its own Google client, Google Calendar is offered only where a developer put a client file in
    /// Application Support by hand. A calendar that's already connected stays, so it can always be disconnected.
    var available: Bool { connected || hasClient }

    /// On page open: is there a client file, are we signed in; then fetch.
    func load() {
        hasClient = (try? OAuthClient.load().get()) != nil
        connected = GoogleCalendarClient.isConnected(Self.store)
        if connected { shared = share.load(); Task { await refresh() } } else { updateShare() }
    }

    /// At launch: sharing left on stops if the Google sign-in is gone (deleted from the Keychain, or access denied).
    static func stopSharingUnlessConnected() {
        let defaults = UserDefaults.standard
        guard !defaults.bool(forKey: Pref.mcpSharing) || !GoogleCalendarClient.isConnected(store) else { return }
        defaults.set(false, forKey: Pref.mcpSharing)
        try? SharedCalendar.standard.delete()
    }

    func connect() {
        guard case .success(let client) = OAuthClient.load(), !connecting else { return }
        connecting = true
        message = nil
        signIn = Task {
            defer { connecting = false }
            do {
                let pkce = PKCE()
                let (code, redirect) = try await LoopbackRedirect.waitForCode(state: pkce.state) { redirect in
                    let url = GoogleCalendar.authorizationURL(client: client, redirect: redirect, pkce: pkce)
                    Task { @MainActor in NSWorkspace.shared.open(url) }
                }
                try await GoogleCalendarClient(client: client, store: Self.store).exchange(code: code, verifier: pkce.verifier, redirect: redirect)
                connected = true
                Self.log.info("Google Calendar connected")
                await refresh()
            } catch is CancellationError {
            } catch {
                Self.log.error("Google Calendar sign-in failed: \(String(describing: type(of: error)), privacy: .public)")
                message = describe(error)
            }
        }
    }

    func cancelConnect() { signIn?.cancel() }

    func refresh() async {
        guard connected, case .success(let client) = OAuthClient.load() else { return }
        loading = true
        defer { loading = false }
        do {
            events = try await GoogleCalendarClient(client: client, store: Self.store).upcomingEvents()
            message = nil
            updateShare()
        } catch CalendarError.needsReconnect {
            connected = false
            events = []
            updateShare()
            message = CalendarError.needsReconnect.localizedDescription
        } catch {
            message = describe(error)
        }
    }

    /// Forgets the tokens and the shared events first, then asks Google to revoke. Sharing has to be turned on again.
    func disconnect() async {
        signIn?.cancel()
        events = []
        connected = false
        UserDefaults.standard.set(false, forKey: Pref.mcpSharing)
        do {
            try await GoogleCalendarClient.disconnect(store: Self.store, share: share)
            message = nil
        } catch {
            message = "EsyType couldn’t remove its Google sign-in from the Keychain. Try again, or delete “co.uk.esyai.esytype.google-calendar” in Keychain Access."
        }
        shared = share.load()
    }

    /// Writes what AI apps may see, or deletes it. Called after every fetch and every sharing change.
    func updateShare() {
        let defaults = UserDefaults.standard
        if !connected { defaults.set(false, forKey: Pref.mcpSharing) } // sign-in lost: as after Disconnect, turn sharing on again
        do {
            if connected && defaults.bool(forKey: Pref.mcpSharing) {
                try share.write(events, details: defaults.bool(forKey: Pref.mcpShareDetails))
            } else {
                try share.delete()
            }
        } catch {
            message = "EsyType couldn’t update what AI apps can see."
        }
        shared = share.load()
    }

    private func describe(_ error: Error) -> String {
        (error as? CalendarError)?.localizedDescription ?? "Google Calendar didn’t respond as expected. Try again."
    }
}

/// The one-time local address Google sends the browser back to: http://127.0.0.1:<random port>, loopback only,
/// one sign-in, at most 5 minutes, closed as soon as the code arrives.
enum LoopbackRedirect {
    private final class Once: @unchecked Sendable { var done = false; var redirect = "" } // touched only on `queue`

    static func waitForCode(state: String, open: @escaping @Sendable (String) -> Void) async throws -> (code: String, redirect: String) {
        try Task.checkCancellation()
        let parameters = NWParameters.tcp
        parameters.requiredLocalEndpoint = .hostPort(host: .ipv4(.loopback), port: .any)
        parameters.acceptLocalOnly = true
        let listener = try NWListener(using: parameters)
        let queue = DispatchQueue(label: "co.uk.esyai.esytype.oauth-redirect")
        let once = Once()
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                @Sendable func finish(_ result: Result<(code: String, redirect: String), Error>) {
                    guard !once.done else { return }
                    once.done = true
                    listener.cancel()
                    continuation.resume(with: result)
                }
                listener.stateUpdateHandler = { status in
                    switch status {
                    case .ready:
                        once.redirect = "http://127.0.0.1:\(listener.port?.rawValue ?? 0)"
                        open(once.redirect)
                        queue.asyncAfter(deadline: .now() + 300) { finish(.failure(CalendarError.timedOut)) }
                    case .failed(let error): finish(.failure(error))
                    case .cancelled: finish(.failure(CancellationError()))
                    default: break
                    }
                }
                listener.newConnectionHandler = { connection in
                    connection.start(queue: queue)
                    connection.receive(minimumIncompleteLength: 1, maximumLength: 16_384) { data, _, _, _ in
                        let request = data.map { String(decoding: $0, as: UTF8.self) } ?? ""
                        do {
                            guard let code = try GoogleCalendar.authorizationCode(fromRequest: request, state: state) else {
                                return reply(connection, "404 Not Found", "")
                            }
                            reply(connection, "200 OK", "EsyType is connected to Google Calendar. You can close this tab.")
                            finish(.success((code, once.redirect)))
                        } catch {
                            reply(connection, "200 OK", "EsyType didn’t connect. Go back to EsyType for details.")
                            finish(.failure(error))
                        }
                    }
                }
                listener.start(queue: queue)
            }
        } onCancel: {
            listener.cancel()
        }
    }

    private static func reply(_ connection: NWConnection, _ status: String, _ text: String) {
        let html = "<!doctype html><meta charset=utf-8><title>EsyType</title><p style=\"font:16px -apple-system,sans-serif;margin:48px\">\(text)</p>"
        let response = "HTTP/1.1 \(status)\r\nContent-Type: text/html; charset=utf-8\r\nContent-Length: \(html.utf8.count)\r\nConnection: close\r\n\r\n\(html)"
        connection.send(content: Data(response.utf8), completion: .contentProcessed { _ in connection.cancel() })
    }
}
