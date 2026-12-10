import Foundation

/// When EsyMeet asks "Meeting finished?" while recording (ADR-41): once a call app stops using the microphone, and
/// after `quietLimit` without speech. Times are seconds on one clock.
public struct MeetingEndCheck: Sendable {
    public enum Reason: Sendable, Equatable { case callEnded, quiet }

    /// Quiet-time choices in Settings, in minutes; 3 is the default.
    public static let quietMinutes = [1, 2, 3, 5, 10]
    /// Countdown choices in Settings, in seconds; any other value is a custom one.
    public static let countdowns = [5, 10, 15, 30, 60]
    public static let countdownRange = 3...600

    private let quietLimit: TimeInterval
    private var inCall = false
    /// When recording started, or you last chose Not finished.
    private var since: TimeInterval

    public init(at time: TimeInterval, quietLimit: TimeInterval = 3 * 60) { since = time; self.quietLimit = quietLimit }

    /// Not finished: the quiet time counts again from now.
    public mutating func keepRecording(at time: TimeInterval) { since = time }

    /// Called every few seconds while recording. `lastSpeech`: when the last piece with speech was recorded.
    public mutating func check(callActive: Bool, lastSpeech: TimeInterval?, at time: TimeInterval) -> Reason? {
        defer { inCall = callActive }
        if inCall, !callActive { return .callEnded } // once per call
        return time - max(since, lastSpeech ?? since) >= quietLimit ? .quiet : nil
    }
}
