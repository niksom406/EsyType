import Foundation

/// "Is a newer EsyType out?" (from Windows 0.9.0): reads `download/latest.json`, just `{ "version": "x.y.z" }`, from
/// the GitHub repo. Nothing is downloaded or installed; links are built from a fixed address and a plain version.
public enum UpdateCheck {
    public static let latestURL = URL(string: "https://raw.githubusercontent.com/niksom406/EsyType/main/download/latest.json")!
    private static let releases = "https://github.com/niksom406/EsyType/releases"

    /// "0.3.0" → [0, 3, 0]; anything but three plain numbers is nil.
    public static func parse(_ version: String) -> [Int]? {
        let parts = version.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 3, parts.allSatisfy({ !$0.isEmpty && $0.count < 6 && $0.allSatisfy(\.isASCII) && $0.allSatisfy(\.isNumber) })
        else { return nil }
        return parts.compactMap { Int($0) }
    }

    /// The version in `body` if it is newer than `current`, rebuilt from its numbers; nil for older, equal or bad files.
    public static func newer(in body: Data, than current: String) -> String? {
        guard let json = try? JSONSerialization.jsonObject(with: body) as? [String: Any],
              let text = json["version"] as? String, let latest = parse(text), let now = parse(current),
              latest.lexicographicallyPrecedes(now) == false, latest != now else { return nil }
        return latest.map(String.init).joined(separator: ".")
    }

    public static func downloadURL(_ version: String) -> URL {
        URL(string: "\(releases)/download/v\(version)/EsyType-\(version).dmg")!
    }

    public static func notesURL(_ version: String) -> URL { URL(string: "\(releases)/tag/v\(version)")! }

    /// One request, no cookies or cache. Throws when offline or the server fails.
    public static func check(current: String) async throws -> String? {
        var request = URLRequest(url: latestURL, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
        request.setValue("EsyType", forHTTPHeaderField: "User-Agent")
        let (body, response) = try await URLSession(configuration: .ephemeral).data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200, body.count < 4096 else { throw URLError(.badServerResponse) }
        return newer(in: body, than: current)
    }
}
