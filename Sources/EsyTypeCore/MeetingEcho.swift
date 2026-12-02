import Foundation

/// On speakers the microphone also hears "Others" (ADR-33). A "You" line is that echo when nearly all its words were
/// also said by "Others" over the same time span, and its loudness rose and fell with theirs (ADR-38).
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

    /// Seconds per value of `levels`.
    public static let step = 0.02
    /// `soundMatch` from this up means the microphone heard the speakers.
    public static let heard = 0.5

    /// Loudness in dB (floor -60) every 20 ms of 16 kHz audio.
    public static func levels(_ samples: [Float]) -> [Float] {
        let size = Int(AudioRecorder.sampleRate * step)
        return stride(from: 0, to: samples.count, by: size).map { start in
            max(-60, 20 * log10(AudioRecorder.rms(Array(samples[start..<min(start + size, samples.count)])) + 1e-9))
        }
    }

    /// How closely the microphone's loudness follows "Others" 0.1 s earlier to 0.3 s later (clock wobble plus the trip
    /// through speakers and room): the best correlation of the changes from one 20 ms step to the next. Changes, not
    /// levels, so two people talking at the same time don't match just because both are loud.
    public static func soundMatch(_ you: MeetingLine, _ others: [MeetingLine]) -> Double {
        guard you.levels.count > 10 else { return 0 }
        let mine = changes(you.levels)
        return (-5...15).map { lag in
            let theirs = you.levels.indices.map { level(of: others, at: you.start + Double($0 - lag) * step) }
            return correlation(mine, changes(theirs))
        }.max() ?? 0
    }

    private static func level(of lines: [MeetingLine], at time: Double) -> Float {
        for line in lines where time >= line.start {
            let index = Int(((time - line.start) / step).rounded(.down))
            if index < line.levels.count { return line.levels[index] }
        }
        return -60
    }

    private static func changes(_ levels: [Float]) -> [Double] { zip(levels.dropFirst(), levels).map { Double($0 - $1) } }

    private static func correlation(_ a: [Double], _ b: [Double]) -> Double {
        let n = Double(a.count), meanA = a.reduce(0, +) / n, meanB = b.reduce(0, +) / n
        let cov = zip(a, b).reduce(0) { $0 + ($1.0 - meanA) * ($1.1 - meanB) }
        let varA = a.reduce(0) { $0 + ($1 - meanA) * ($1 - meanA) }, varB = b.reduce(0) { $0 + ($1 - meanB) * ($1 - meanB) }
        return varA > 0 && varB > 0 ? cov / (varA * varB).squareRoot() : 0
    }

    private static func words(_ text: String) -> [String] {
        text.lowercased().split { !$0.isLetter && !$0.isNumber }.map(String.init)
    }
}
