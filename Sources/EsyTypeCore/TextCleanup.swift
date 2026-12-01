import Foundation

/// Which cleanup rules run. Each can be switched off in Text Cleanup.
public struct CleanupOptions: Equatable, Sendable {
    public var fillers = true
    public var repeatedWords = true
    public var repeatedPhrases = true
    public var punctuation = true
    public var capitalisation = true
    public var spelling = true

    public init(fillers: Bool = true, repeatedWords: Bool = true, repeatedPhrases: Bool = true,
                punctuation: Bool = true, capitalisation: Bool = true, spelling: Bool = true) {
        self.fillers = fillers
        self.repeatedWords = repeatedWords
        self.repeatedPhrases = repeatedPhrases
        self.punctuation = punctuation
        self.capitalisation = capitalisation
        self.spelling = spelling
    }

    public static let none = CleanupOptions(fillers: false, repeatedWords: false, repeatedPhrases: false,
                                            punctuation: false, capitalisation: false, spelling: false)
}

/// Deterministic tidy-up of Whisper output: rules only, no model. Removes noise and fixes layout; never rewords.
public enum TextCleanup {
    /// Whisper's spelling hint. A full punctuated sentence: the bare word "EsyType" made Whisper drop full stops
    /// (2 of 5 clips, 2026-11-22), and Whisper copies the hint's style.
    public static let whisperPrompt = "Hello, welcome to EsyType."

    /// `language` is Whisper's code for the transcript. Fillers and repeats are English-only: Hindi and Marathi
    /// repeat words on purpose ("धीरे धीरे"), and their hesitation words are also real words.
    public static func clean(_ text: String, options: CleanupOptions, language: String) -> String {
        let spoken = removeMarkers(text)
        let (masked, protected) = mask(spoken)
        var result = masked
        let english = language == "en"
        if options.fillers, english { result = removeFillers(result) }
        if english, options.repeatedWords { result = removeRepeats(result, words: true, phrases: false) }
        if english, options.repeatedPhrases { result = removeRepeats(result, words: false, phrases: true) } // after words: "I I think, I think we"
        if english, options.spelling { result = CommonMisspellings.fix(result) }
        if spoken != text || result != masked { result = closeGaps(result) } // removals leave gaps, even with punctuation rules off
        if options.punctuation { result = fixPunctuation(result) }
        if options.capitalisation { result = capitalise(result.trimmingCharacters(in: .whitespacesAndNewlines), english: english) }
        return unmask(result.trimmingCharacters(in: .whitespacesAndNewlines), protected)
    }

    /// Whisper's own notes for sounds. Only known ones, or a transcript that is nothing but one: other brackets are text
    /// ("array[0]").
    static func removeMarkers(_ text: String) -> String {
        if text.wholeMatch(of: /\s*\[[^\]]*\]\s*/) != nil { return "" }
        return text.replacing(/(?i)\[\s*(?:blank[_ ]audio|silence|no (?:speech|audio)|inaudible|unintelligible|(?:background |soft |upbeat )?music(?: playing)?|(?:background )?noise|applause|laugh(?:s|ter|ing)?|cough(?:s|ing)?|sighs?|breath(?:es|ing)|sneez(?:es|ing)|click(?:s|ing)?|typing|beep(?:s|ing)?|static|wind(?: blowing)?)\s*\]/, with: "")
    }

    // MARK: Protected text

    /// Web addresses, emails, paths, file names, code identifiers and numbers like 3.5 are swapped for placeholders, so no
    /// rule can change them, then put back at the end.
    private static var protectedPattern: Regex<Substring> { /(?:https?|ftp):\/\/\S+|www\.\S+|[\w.%+-]+@[\w-]+(?:\.[\w-]+)+|\S*(?:[_\/\\]|\(\)|[\p{L}\p{N}]\.[a-z0-9]|[\p{L}\p{N}]::?[\p{L}\p{N}]|[\p{L}\p{N}]\[|\.(?i:txt|pdf|docx?|xlsx?|pptx?|csv|json|xml|html?|css|jsx?|tsx?|py|swift|md|png|jpe?g|gif|zip|dmg|mp[34]|mov|wav)\b)\S*|\.(?:\p{Lu}{2,}\S*|env|gitignore|zshrc|bashrc|npmrc)\b/ }

    /// Abbreviations and initials (A.I.) whose full stop doesn't end a sentence; masked whole so "e.g. this" keeps its small "t".
    private static var abbreviations: Regex<Substring> { /(?i)\b(?:e\.g\.|i\.e\.|a\.m\.|p\.m\.|etc\.|vs\.|approx\.|mr\.|mrs\.|ms\.|dr\.|(?-i:(?:\p{Lu}\.){2,}))/ }

    static func mask(_ text: String) -> (String, [String]) {
        var protected: [String] = []
        let abbreviated = text.replacing(abbreviations) { match in
            protected.append(String(match.output))
            return "\u{E000}\(protected.count - 1)\u{E001}"
        }
        let masked = abbreviated.replacing(protectedPattern) { match in
            // Keep sentence punctuation that ended up stuck to the end of the token outside the placeholder.
            var token = String(match.output)
            var tail = ""
            while let last = token.last, ".,;:!?)".contains(last), token.count > 1 { tail = String(last) + tail; token.removeLast() }
            protected.append(token)
            return "\u{E000}\(protected.count - 1)\u{E001}" + tail
        }
        return (masked, protected)
    }

    static func unmask(_ text: String, _ protected: [String]) -> String {
        text.replacing(/\x{E000}(\d+)\x{E001}/) { match -> String in
            guard let index = Int(match.output.1), protected.indices.contains(index) else { return "" }
            return protected[index]
        }
    }

    // MARK: Rules

    /// Pronouns, articles, joining words and helpers: what people stumble on. Never names, numbers or anything with
    /// content of its own. A comma after one of them only ever came from a hesitation ("We should, uh, leave").
    static let smallWords: Set<String> = [
        "i", "we", "he", "she", "they", "a", "an", "the", "my", "your", "our", "their", "his", "its", "this", "these", "those",
        "to", "of", "and", "or", "but", "for", "with", "at", "by", "from", "if", "when", "because", "as", "than",
        "could", "should", "would", "am", "i'm", "i've", "i'll", "i'd", "it's", "we're", "we've", "we'll", "they're",
        "you're", "he's", "she's", "there's", "that's", "let's",
    ]
    /// With `smallWords`, all a repeated phrase may be made of. Wider, because a phrase is only removed at the start of
    /// a sentence.
    private static let restartWords = smallWords.union([
        "you", "it", "me", "us", "them", "him", "her", "in", "on", "is", "are", "was", "were", "be", "been", "do", "does", "did",
        "don't", "didn't", "can't", "won't", "not", "so", "that", "there", "what", "how", "have", "has", "had", "will", "can", "might", "must", "may",
        "think", "mean", "know", "guess", "believe", "feel", "hope", "want", "wanted", "need", "needed", "going", "gonna", "trying",
        "like", "just", "got", "get", "let", "maybe", "kind", "sort", "some", "all", "about", "into", "then",
    ])
    private static let leadIns: Set<String> = ["so", "and", "but", "well", "okay", "ok", "yeah", "yes", "no", "now", "because"]
    private static let helpers: Set<String> = ["is", "are", "was", "were", "has", "have", "had", "will", "can", "could", "should", "would", "must", "might"]

    private static func plain(_ word: String) -> String { word.lowercased().replacingOccurrences(of: "’", with: "'") }

    private static func matches(_ pattern: String, in text: String) -> [NSRange] {
        (try? NSRegularExpression(pattern: pattern))?.matches(in: text, range: NSRange(location: 0, length: (text as NSString).length)).map(\.range) ?? []
    }

    /// um, umm, uh, uhh, erm as whole words (not "uh-oh", "uh huh", a quoted "um" or the initials UM and ERM), with the
    /// commas that set them off. "hmm" only where it stands alone: at the start of a sentence or after a comma.
    /// "you know", "I mean" and "like" only as an aside: followed by a comma, and after a comma or at a sentence start
    /// ("It was, you know, hard" but not "if you know, tell me" or "I like, say, tea").
    static func removeFillers(_ text: String) -> String {
        var result = text
        let pattern = "(?i)(?<![\\p{L}\\p{M}\\p{N}'’-])(?:u+m+|u+h+|e+r+m+|h+m+|(?:you\\s+know|i\\s+mean|like)(?=\\s*,))(?![\\p{L}\\p{M}\\p{N}'’-])(?!\\s+(?:oh|huh|uh)\\b)"
        for range in matches(pattern, in: text).reversed() { // from the end, so earlier positions stay right
            let source = result as NSString
            let filler = source.substring(with: range)
            if filler.count > 1, filler == filler.uppercased() { continue }
            let before = source.substring(to: range.location), after = source.substring(from: NSMaxRange(range))
            if let open = before.last, let close = after.first, "\"“‘'".contains(open), "\"”’'".contains(close) { continue }
            var head = before[...]
            while let last = head.last, " \t\u{00A0}".contains(last) { head.removeLast() }
            let comma = head.last == ","
            if comma { head.removeLast() }
            let opensQuote = head.last == "\"" && head.dropLast().last?.isWhitespace != false
            let starts = !comma && (opensQuote || head.last.map { ".!?।:;\n“(".contains($0) } ?? true)
            let aside = ["you", "i ", "like"].contains { plain(filler).hasPrefix($0) }
            if aside, !starts, !comma { continue } // "if you know, tell me"
            if filler.first!.isUppercase, !starts, !plain(filler).hasPrefix("i ") { continue } // a name; "I mean" always starts with a capital
            if plain(filler).hasPrefix("h"), !starts, !comma { continue } // "I hmm think so" could be meant
            var tail = after[...]
            func skipSpaces() { while let first = tail.first, " \t\u{00A0}".contains(first) { tail.removeFirst() } }
            let start = before.hasSuffix(" ") && !head.isEmpty ? "\(head) " : String(head)
            if starts {
                while let first = tail.first, ",.!?…".contains(first) { tail.removeFirst() } // its own comma or full stop
                skipSpaces()
                if filler.first!.isUppercase, let first = tail.first, first.isLowercase, !tail.prefix(while: { $0.isLetter }).contains(where: \.isUppercase) {
                    tail = Substring(tail.prefix(1).uppercased() + tail.dropFirst())
                }
                result = start + String(tail)
            } else if let first = tail.first, ".!?…;:)\n".contains(first) {
                result = String(head + tail)
            } else {
                if tail.first == "," { tail.removeFirst() }
                skipSpaces()
                let previous = plain(String(head.reversed().prefix { $0.isLetter || "'’".contains($0) }.reversed()))
                let next = plain(String(tail.prefix { $0.isLetter || "'’".contains($0) }))
                let keepComma = comma && !smallWords.contains(previous) && !helpers.contains(next)
                result = String(head) + (tail.isEmpty ? "" : keepComma ? ", " : " ") + String(tail)
            }
        }
        return result
    }

    /// Removes the second copy of a stumble. Only small words can go, so names, letters, numbers, code words and
    /// other languages never match:
    /// - one word ("the the cat"), from `smallWords`;
    /// - a phrase of 2–5 words at the start of a sentence ("I think, I think we should go"), from `restartWords`.
    /// Kept on purpose: a repeat that ends the sentence (an echo), three or more in a row, spelled letters ("A A R O N"),
    /// and a copy with its own capital ("The The", a name).
    static func removeRepeats(_ text: String, words: Bool, phrases: Bool) -> String {
        let source = text as NSString
        let tokens = matches("[\\p{L}\\p{M}\\p{N}'’]+", in: text)
        let lower = tokens.map { plain(source.substring(with: $0)) }
        func gap(_ a: Int, _ b: Int) -> String { // text between token a and token b
            source.substring(with: NSRange(location: NSMaxRange(tokens[a]), length: tokens[b].location - NSMaxRange(tokens[a])))
        }
        func phrase(_ start: Int, _ n: Int) -> ArraySlice<String> { lower[start..<start + n] }
        func joinedBySpaces(_ start: Int, _ n: Int) -> Bool {
            (start..<start + n - 1).allSatisfy { gap($0, $0 + 1).allSatisfy(\.isWhitespace) }
        }
        func startsSentence(_ token: Int) -> Bool {
            var first = token
            while first > 0, gap(first - 1, first).allSatisfy({ $0.isWhitespace || $0 == "," }) {
                guard leadIns.contains(lower[first - 1]) else { return false }
                first -= 1
            }
            return true
        }
        func letter(_ token: Int) -> Bool { tokens.indices.contains(token) && tokens[token].length == 1 }
        var removals: [NSRange] = [], i = 0
        while i < tokens.count {
            for n in stride(from: 5, through: 1, by: -1) where (n == 1 ? words : phrases) && i + 2 * n < tokens.count {
                let a = i, b = i + n, next = i + 2 * n
                guard phrase(a, n) == phrase(b, n), phrase(a, n).allSatisfy((n == 1 ? smallWords : restartWords).contains),
                      joinedBySpaces(a, n), joinedBySpaces(b, n),
                      gap(b - 1, b).wholeMatch(of: /,?\s+/) != nil,                                       // nothing but a comma between the copies
                      gap(next - 1, next).allSatisfy({ $0.isWhitespace || $0 == "\u{E000}" }),             // and the sentence carries on
                      !(next + n <= tokens.count && phrase(next, n) == phrase(a, n)),                       // not 3 in a row
                      !(a >= n && phrase(a - n, n) == phrase(a, n)),
                      n == 1 || gap(b - 1, b).hasPrefix(",") || lower[next] != lower[a],                          // not "on and on and on"
                      n == 1 ? !(letter(a) && (letter(a - 1) || letter(next))) : startsSentence(a),
                      n > 1 || lower[b].first == "i" || !source.substring(with: tokens[b]).first!.isUppercase // "The The"
                else { continue }
                let end = NSMaxRange(tokens[b - 1])
                removals.append(NSRange(location: end, length: NSMaxRange(tokens[next - 1]) - end)) // the first copy keeps its capital
                i = b - 1
                break
            }
            i += 1
        }
        var result = text
        for range in removals.reversed() { result = (result as NSString).replacingCharacters(in: range, with: "") }
        return result
    }

    /// After a removal: runs of spaces become one and stray punctuation at the very start goes.
    static func closeGaps(_ text: String) -> String {
        dropStrayStart(text.replacing(/[ \t]{2,}/, with: " "))
    }

    /// A lone mark left at the very start by a removal; not "...", ".NET" or ":)".
    private static func dropStrayStart(_ text: String) -> String { text.replacing(/^\s*(?:[,;]+\s*|[.:](?=\s)\s*)?/, with: "") }

    /// Runs of spaces become one, lines keep their breaks (at most one blank line), no spaces at line ends,
    /// no space before punctuation (incl. the Devanagari danda), and no stray punctuation at the very start.
    static func tidySpacing(_ text: String) -> String {
        dropStrayStart(text.replacing(/[ \t\u{00A0}]+/, with: " ")
            .replacing(/\x20*\n\x20*/, with: "\n")
            .replacing(/\n{3,}/, with: "\n\n")
            .replacing(/\x20+([,.!?।]|;(?!\)))/) { $0.output.1 }
            .replacing(/(\p{L})\x20+:(?=\s|$)/) { "\($0.output.1):" } // not "10 : 45" or ":)"
            .replacing(/([\p{L}\p{N}.!?])\x20+([)\]])/) { "\($0.output.1)\($0.output.2)" })
    }

    /// One space after , ; ! ? । before a letter; after . only before a capital (so "3.5" and "e.g." never change);
    /// doubled , ; and "..", "?." become one mark; a comma right before a full stop goes. "..." "!!" "?!" stay.
    static func fixPunctuation(_ text: String) -> String {
        // " .see you" (Whisper put the space on the wrong side): the mark goes back onto the word before.
        tidySpacing(text.replacing(/\x20+([.,;!?।])(?=\p{L})/) { "\($0.output.1) " })
            .replacing(/([,;!?।])(?=\p{L})/) { "\($0.output.1) " }
            .replacing(/(\p{Ll}{2}|\p{N}{2})\.(?=\p{Lu})/) { "\($0.output.1). " }
            .replacing(/,{2,}/, with: ",")
            .replacing(/;{2,}/, with: ";")
            .replacing(/(^|[^.])\.\.(?!\.)/) { "\($0.output.1)." }
            .replacing(/[,;:]+([.!?])/) { $0.output.1 }
            .replacing(/([!?])\.(?!\.)/) { $0.output.1 }
    }

    /// Capitalises the first letter of the text, of each sentence and of each line, also after an opening quote,
    /// bracket or list dash; not after "...". Only all-lowercase words, so "iPhone" and "macOS" stay as they are; nothing
    /// is ever lowercased. In English, the pronoun "i" becomes "I" (not "phase i").
    static func capitalise(_ text: String, english: Bool) -> String {
        // Abbreviations are masked (see `mask`), so their full stops never count as a sentence end here.
        let starts = "(?:^|\\n|(?<!\\.)[.!?।][\"”’)]?\\s+)(?:[-*•]\\s+)?[\"“‘(\\[]?(\\p{Ll}[\\p{L}\\p{M}'’]*)"
        let pronoun = "(?<![\\p{L}\\p{N}\\x{E001}])(?<!\\b(?i:the|an|letter|item|phase|part|step|section|point|type|level|variable|index)\\s)(i)(?=['’](?:m|ve|ll|d)\\b|[\\s,;!?]|$)"
        var result = text
        for pattern in english ? [starts, pronoun] : [starts] {
            let source = result as NSString
            for match in ((try? NSRegularExpression(pattern: pattern))?.matches(in: result, range: NSRange(location: 0, length: source.length)) ?? []).reversed() {
                let word = source.substring(with: match.range(at: 1))
                guard !word.dropFirst().contains(where: \.isUppercase) else { continue }
                let first = NSRange(location: match.range(at: 1).location, length: (String(word.first!) as NSString).length)
                result = (result as NSString).replacingCharacters(in: first, with: word.prefix(1).uppercased())
            }
        }
        return result
    }

    /// Adds a space so a new dictation doesn't stick to the text before the cursor ("dog.Please") or to a word
    /// after it ("middle.After").
    public static func spaced(_ text: String, after previous: Character?, before next: Character? = nil) -> String {
        guard let first = text.first, let final = text.last else { return text }
        let leading = previous.map { !$0.isWhitespace && !"([{\"'“‘".contains($0) } == true
            && !first.isWhitespace && !".,!?;:)]}…".contains(first)
        let trailing = next.map { $0.isLetter || $0.isNumber } == true && !final.isWhitespace
        return (leading ? " " : "") + text + (trailing ? " " : "")
    }
}
