import EsyTypeCore
import Foundation
import Observation

/// Insights' daily numbers (saved, no text).
@MainActor @Observable
final class InsightsModel {
    struct LastDictation {
        let app: String
        let spokenSeconds: Double
        let typingSeconds: Double
        let cleaned: Bool
        let text: String
    }

    private(set) var log: InsightsLog
    @ObservationIgnored private let store: InsightsStore

    init(store: InsightsStore = InsightsStore()) {
        self.store = store
        log = store.load()
    }

    /// Settings ▸ Delete All Data. Clearing History keeps these totals.
    func clear() {
        log = InsightsLog()
        try? store.save(log)
    }

    func record(_ dictation: LastDictation, bundleID: String?) {
        log.record(words: InsightsLog.wordCount(dictation.text), spokenMs: Int(dictation.spokenSeconds * 1000),
                   processingMs: Int(dictation.typingSeconds * 1000), bundleID: bundleID, at: Date())
        try? store.save(log) // numbers only; a failed save just means today's numbers aren't kept
    }
}
