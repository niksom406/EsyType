import EsyTypeCore
import Testing

@Test func asksOnceWhenTheCallEnds() {
    var check = MeetingEndCheck(at: 0)
    #expect(check.check(callActive: false, lastSpeech: nil, at: 2) == nil) // started without a call: nothing ended
    #expect(check.check(callActive: true, lastSpeech: 3, at: 4) == nil)
    #expect(check.check(callActive: false, lastSpeech: 3, at: 6) == .callEnded)
    #expect(check.check(callActive: false, lastSpeech: 3, at: 8) == nil) // Keep recording: not asked again for that call
    #expect(check.check(callActive: true, lastSpeech: 3, at: 10) == nil) // a new call
    #expect(check.check(callActive: false, lastSpeech: 3, at: 12) == .callEnded)
}

@Test(arguments: [60.0, 180, 600]) func asksAfterTheQuietTimeAndAgainAfterKeepRecording(limit: Double) {
    var check = MeetingEndCheck(at: 100, quietLimit: limit)
    #expect(check.check(callActive: true, lastSpeech: nil, at: 100 + limit - 1) == nil)
    #expect(check.check(callActive: true, lastSpeech: nil, at: 100 + limit) == .quiet) // no one spoke at all
    check.keepRecording(at: 100 + limit)
    #expect(check.check(callActive: true, lastSpeech: nil, at: 100 + limit * 2 - 1) == nil)
    #expect(check.check(callActive: true, lastSpeech: 100 + limit * 2 - 1, at: 100 + limit * 2) == nil) // speech resets it
    #expect(check.check(callActive: true, lastSpeech: 100 + limit * 2 - 1, at: 100 + limit * 3 - 1) == .quiet)
}
