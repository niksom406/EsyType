import Foundation

/// Finds a word you fixed by hand in text EsyType just typed, to offer it for your dictionary (ADR-37).
/// Only a swap of 1–3 dictated words for 1–3 words that look like a name or term the speech engine can't know:
/// a word the spell checker doesn't know, a capital inside a word, or a digit. Ordinary rewording is ignored.
public enum CorrectionFinder {
    /// `before` and `now` are the field's text right after typing and later; `location` is where `typed` starts
    /// (UTF-16, as Accessibility counts). `isKnownWord` is the spell checker.
    public static func find(typed: String, location: Int, before: String, now: String,
                            isKnownWord: (String) -> Bool) -> (heard: String, wanted: String)? {
        let b = before as NSString, n = now as NSString
        // Text above the dictation changed, so positions moved: don't guess.
        guard location >= 0, location <= b.length, location <= n.length, b.substring(to: location) == n.substring(to: location)
        else { return nil }
        let typedCount = words(typed).count
        let old = Array(words(b.substring(from: location)).prefix(typedCount + 5))
        let new = Array(words(n.substring(from: location)).prefix(typedCount + 8))
        let same = zip(old, new).prefix { $0 == $1 }.count
        guard same < typedCount else { return nil } // the change isn't in the dictated words
        for k in 1...min(3, typedCount - same) {
            let rest = old.dropFirst(same + k)
            for m in 1...3 where same + m <= new.count {
                // What follows the fix must be unchanged; at the very end, the fix must be all that's left.
                let fits = rest.isEmpty ? same + m == new.count : new.dropFirst(same + m).starts(with: rest.prefix(3))
                guard fits else { continue }
                let heard = trim(old[same..<same + k].joined(separator: " ")), wanted = trim(new[same..<same + m].joined(separator: " "))
                return looksLikeCorrection(heard, wanted, isKnownWord) ? (heard, wanted) : nil
            }
        }
        return nil
    }

    static func looksLikeCorrection(_ heard: String, _ wanted: String, _ isKnownWord: (String) -> Bool) -> Bool {
        guard !heard.isEmpty, heard != wanted, wanted.count <= 60, wanted.contains(where: \.isLetter) else { return false }
        let parts = words(wanted).map(trim)
        let innerCapital = parts.contains { $0.dropFirst().contains(where: \.isUppercase) }
        if heard.lowercased() == wanted.lowercased() { return innerCapital } // "esytype" → "EsyType", not "the" → "The"
        return innerCapital || parts.contains { $0.contains(where: \.isNumber) || !isKnownWord($0) }
    }

    private static func words(_ text: String) -> [String] { text.split(whereSeparator: \.isWhitespace).map(String.init) }
    private static func trim(_ text: String) -> String { text.trimmingCharacters(in: .punctuationCharacters.union(.symbols)) }
}
