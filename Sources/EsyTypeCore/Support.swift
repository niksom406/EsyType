import Foundation

/// Help & contact (from Windows 0.10.0, ADR-42): a short local log of EsyType's own error messages for the problem
/// report, and the contact form's message to EsyAI. The log never holds what anyone said or typed; folders and audio
/// device names are taken out of each line before it is written. Nothing is sent unless you press Send.
public final class ProblemLog: @unchecked Sendable {
    public static let shared = ProblemLog()
    static let keep = 50
    private let url: URL
    private let lock = NSLock()

    public init(url: URL = URL.applicationSupportDirectory.appending(path: "EsyType/problems.log")) { self.url = url }

    /// Adds "2026-12-10 19:40  message" (one line, at most 300 characters) and keeps the last 50.
    public func note(_ message: String, devices: [String] = [], at date: Date = Date()) {
        let line = String(Self.private(message, devices: devices).map { $0.isNewline || $0.asciiValue.map { $0 < 32 } == true ? " " : $0 }.prefix(300))
        let stamp = date.formatted(.iso8601.year().month().day().dateSeparator(.dash)) + " "
            + date.formatted(.dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits))
        lock.withLock {
            let lines = (recentUnlocked() + ["\(stamp)  \(line)"]).suffix(Self.keep)
            try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? (lines.joined(separator: "\n") + "\n").write(to: url, atomically: true, encoding: .utf8)
            try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
        }
    }

    /// Oldest first.
    public func recent() -> [String] { lock.withLock { recentUnlocked() } }

    public func clear() { lock.withLock { try? FileManager.default.removeItem(at: url) } }

    private func recentUnlocked() -> [String] {
        ((try? String(contentsOf: url, encoding: .utf8)) ?? "").split(separator: "\n").map(String.init)
    }

    /// `message` without your folders ("<folder>") or these device names ("<device>"), ignoring case.
    static func `private`(_ message: String, devices: [String]) -> String {
        let home = NSHomeDirectory(), app = Bundle.main.bundleURL.deletingLastPathComponent().path
        let known = (devices.filter { $0.count >= 3 }.map { ($0, "<device>") } + [home, app].filter { $0.count >= 3 }.map { ($0, "<folder>") })
            .sorted { $0.0.count > $1.0.count } // the deepest folder first
        return known.reduce(message) { $0.replacingOccurrences(of: $1.0, with: $1.1, options: .caseInsensitive) }
    }
}

public enum Contact {
    /// The EsyAI website's contact endpoint (the one its own Contact page posts to); it delivers to info@esyai.co.uk.
    public static let url = URL(string: "https://esyai.co.uk/api/contact")!
    public static let topics = [("problem", "Report a problem"), ("question", "Question"), ("idea", "Suggestion")]

    public struct Invalid: LocalizedError { public let errorDescription: String? }

    /// Checks the form and builds the website's message: the same fields as its own Contact page and EsyType for Windows.
    public static func message(name: String, email: String, topic: String, text: String, report: String?,
                               version: String) throws -> [String: String] {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines), email = email.trimmingCharacters(in: .whitespacesAndNewlines)
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, name.count <= 100 else { throw Invalid(errorDescription: "Please enter your name.") }
        let parts = email.split(separator: "@", omittingEmptySubsequences: false)
        guard email.count <= 200, !email.contains(where: \.isWhitespace), parts.count == 2, !parts[0].isEmpty,
              parts[1].contains("."), !parts[1].hasPrefix("."), !email.hasSuffix(".") else {
            throw Invalid(errorDescription: "Please enter an email address EsyAI can reply to.")
        }
        guard !text.isEmpty else { throw Invalid(errorDescription: "Please write a message.") }
        guard text.count <= 5000 else { throw Invalid(errorDescription: "The message is too long (at most 5,000 characters).") }
        guard let subject = topics.first(where: { $0.0 == topic })?.1 else { throw Invalid(errorDescription: "Unknown topic.") }
        let split = name.split(separator: " ", maxSplits: 1)
        var body = "[EsyType for Mac \(version) · \(subject)]\n\n\(text)"
        if let report { body += "\n\n----------\n" + report }
        return ["firstName": String(split[0]), "lastName": split.count > 1 ? split[1].trimmingCharacters(in: .whitespaces) : "-",
                "email": email, "service": "other", "message": body]
    }

    /// The same message as an email to info@esyai.co.uk, for the Mail app (when the website can't take it).
    /// Every character but letters and digits is percent-encoded, so "&", "=" and "+" in the text stay text.
    public static func email(topic: String, text: String, report: String?, version: String) -> URL {
        let subject = "EsyType for Mac \(version) · " + (topics.first { $0.0 == topic }?.1 ?? "Message")
        var body = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if let report { body += "\n\n----------\n" + report }
        let encode = { (value: String) in value.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? "" }
        return URL(string: "mailto:info@esyai.co.uk?subject=\(encode(subject))&body=\(encode(body))")!
    }

    /// Posts the message; the error is what the form shows.
    public static func send(_ message: [String: String], to url: URL = url) async throws {
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: message)
        let (body, response): (Data, URLResponse)
        do { (body, response) = try await URLSession(configuration: .ephemeral).data(for: request) } catch {
            throw Invalid(errorDescription: "Couldn’t send: no connection. Your message is still here; try again later.")
        }
        let code = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard !(200..<300).contains(code) else { return }
        let why = (try? JSONSerialization.jsonObject(with: body) as? [String: Any])?["message"] as? String
        throw Invalid(errorDescription: why.map { "Couldn’t send: \($0.prefix(200))" }
            ?? "Couldn’t send (the website answered \(code)). Your message is still here; try again later.")
    }
}
