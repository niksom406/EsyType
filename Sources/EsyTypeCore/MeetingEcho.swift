import Foundation

/// On speakers the microphone also hears "Others" (ADR-33). A "You" line is that echo when nearly all its words were
/// also said by "Others" over the same time span.
public enum MeetingEcho {
    /// True when at least 70 % of the words of `you` appear in `others` (each word of `others` counts once).
    public static func isEcho(_ you: String, of others: String) -> Bool {
        let mine = words(you)
        guard !mine.isEmpty else { return false }
        var theirs = Dictionary(words(others).map { ($0, 1) }, uniquingKeysWith: +)
        var found = 0
        for word in mine where theirs[word, default: 0] > 0 {
            theirs[word]! -= 1
            found += 1
        }
        return Double(found) >= 0.7 * Double(mine.count)
    }

    private static func words(_ text: String) -> [String] {
        text.lowercased().split { !$0.isLetter && !$0.isNumber }.map(String.init)
    }
}
