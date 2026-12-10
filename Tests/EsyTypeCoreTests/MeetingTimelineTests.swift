import EsyTypeCore
import Foundation
import Testing

private let rate = 16_000
private func tone(_ seconds: Double) -> [Float] {
    (0..<Int(seconds * Double(rate))).map { (i: Int) -> Float in Float(0.1 * sin(Double(i) * 2 * Double.pi * 440 / 16_000)) }
}
private func quiet(_ seconds: Double) -> [Float] { [Float](repeating: 0, count: Int(seconds * Double(rate))) }

/// Feeds audio the way Core Audio does: 512-sample chunks, each stamped with its own capture time.
private func feed(_ audio: [Float], from start: Double = 0, into timeline: inout MeetingTimeline) -> [MeetingPiece] {
    stride(from: 0, to: audio.count, by: 512).flatMap { i in
        timeline.add(Array(audio[i..<min(i + 512, audio.count)]), at: start + Double(i) / Double(rate))
    }
}

@Test func cutsAtAPauseOnlyAfterFiveSeconds() {
    var timeline = MeetingTimeline(track: .others)
    #expect(feed(tone(3) + quiet(0.6), into: &timeline).isEmpty) // a short sentence waits for more
    let pieces = feed(tone(3) + quiet(0.6), from: 3.6, into: &timeline)
    #expect(pieces.count == 1)
    #expect(pieces.first?.start == 0 && pieces.first?.track == .others)
    #expect(abs(Double(pieces.first?.samples.count ?? 0) / Double(rate) - 7.1) < 0.05) // speech + 0.5 s pause
    #expect(timeline.finish().isEmpty) // only silence left
}

@Test func placesChunksByCaptureTime() {
    var timeline = MeetingTimeline(track: .you)
    _ = feed(tone(1), into: &timeline)
    _ = feed(tone(1), from: 2.0, into: &timeline) // a 1 s hole is filled with silence
    #expect(timeline.position == 3 * rate)
    _ = feed(tone(0.5), from: 3.02, into: &timeline) // 20 ms of wobble is ignored
    #expect(timeline.position == 3 * rate + rate / 2)
    let filled = timeline.fill(until: 5) // nothing arrived: silence up to 5 s, which also ends the piece
    #expect(filled.count == 1 && filled.first?.start == 0 && filled.first?.samples.count == 5 * rate)
    _ = feed(tone(1), from: 4.5, into: &timeline) // late audio: the part already filled is dropped
    #expect(abs(timeline.position - (5 * rate + rate / 2)) <= rate / 20) // within the wobble allowed
    let last = timeline.finish()
    #expect(last.count == 1 && last.first?.start == 5)
}

@Test func silenceIsNeverAPiece() {
    var timeline = MeetingTimeline(track: .others)
    #expect(feed(quiet(65), into: &timeline).isEmpty)
    #expect(timeline.fill(until: 120).isEmpty)
    #expect(timeline.finish().isEmpty)
}

/// Fan-like noise at about -49 dBFS: above silence, below speech. Small turned it into "ʻᵕᵕᵕᵕ" (ADR-40).
@Test func roomNoiseIsNeverAPiece() {
    var seed: UInt32 = 1, smooth: Float = 0
    let noise: [Float] = (0..<rate * 10).map { _ in
        seed = seed &* 1_664_525 &+ 1_013_904_223
        smooth = 0.97 * smooth + 0.03 * (Float(seed >> 8) / Float(1 << 24) - 0.5) * 0.1
        return smooth
    }
    #expect(!AudioRecorder.isSilent(noise)) // the old test let it through
    var timeline = MeetingTimeline(track: .you)
    #expect(feed(noise, into: &timeline).isEmpty && timeline.finish().isEmpty)
}

@Test func endlessSpeechIsCutAtItsQuietestMomentBefore30Seconds() {
    var timeline = MeetingTimeline(track: .others)
    let pieces = feed(tone(27) + quiet(0.1) + tone(13), into: &timeline)
    #expect(pieces.count == 1)
    #expect(abs(Double(pieces[0].samples.count) / Double(rate) - 27.1) < 0.01)
    let rest = timeline.finish()
    #expect(rest.count == 1 && abs(rest[0].start - 27.1) < 0.01)
}
