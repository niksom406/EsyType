import EsyTypeCore
import Testing

struct MeetingEchoTests {
    @Test func echoOfOthersIsFound() {
        #expect(MeetingEcho.isEcho("The budget is due on Friday.", of: "The budget is due on Friday, right?"))
        // Whisper hears the echo less clearly: a word or two differ.
        #expect(MeetingEcho.isEcho("the budget's due on friday", of: "The budget is due on Friday."))
    }

    @Test func yourOwnWordsAreKept() {
        #expect(!MeetingEcho.isEcho("I'll send the slides tonight.", of: "The budget is due on Friday."))
        // Talking over them: half your words are theirs, so the line stays.
        #expect(!MeetingEcho.isEcho("Friday works, I'll send the slides then.", of: "Is Friday okay?"))
        #expect(!MeetingEcho.isEcho("Yes.", of: ""))
    }

    @Test func eachWordOfOthersCountsOnce() {
        #expect(!MeetingEcho.isEcho("no no no no", of: "no way"))
    }
}

/// Speech-like loudness every 20 ms: syllables of 60–160 ms at random levels, from a fixed seed.
private func speech(seconds: Double, seed: UInt64) -> [Float] {
    var state = seed, out: [Float] = []
    func next() -> UInt64 { state = state &* 6364136223846793005 &+ 1442695040888963407; return state >> 33 }
    while Double(out.count) * MeetingEcho.step < seconds {
        out += Array(repeating: next() % 4 == 0 ? -60 : -40 + Float(next() % 30), count: 3 + Int(next() % 6))
    }
    return out
}

struct MeetingEchoSoundTests {
    let question = MeetingLine(track: .others, start: 10, end: 15, text: "", levels: speech(seconds: 5, seed: 1))

    @Test func theSpeakersHeardByTheMicrophoneMatch() {
        // 0.5 s of room before it, then Others 60 ms later, 20 dB quieter, with a little noise.
        var noise: UInt64 = 7
        let echo = Array(repeating: Float(-60), count: 28) + question.levels.map { level -> Float in
            noise = noise &* 6364136223846793005 &+ 1; return max(-60, level - 20 + Float(noise >> 61) - 4)
        }
        let you = MeetingLine(track: .you, start: 9.5, end: 15.5, text: "", levels: echo)
        #expect(MeetingEcho.soundMatch(you, [question]) >= MeetingEcho.heard)
    }

    @Test func talkingAtTheSameTimeDoesNotMatch() {
        let you = MeetingLine(track: .you, start: 9, end: 14, text: "", levels: speech(seconds: 5, seed: 2))
        #expect(MeetingEcho.soundMatch(you, [question]) < MeetingEcho.heard)
    }

    @Test func repeatingTheirWordsAfterThemDoesNotMatch() {
        // QA H1: the same words, said once Others has finished, on a microphone that can't hear the speakers.
        let you = MeetingLine(track: .you, start: 15.5, end: 20.5, text: "", levels: question.levels)
        #expect(MeetingEcho.soundMatch(you, [question]) < MeetingEcho.heard)
        #expect(MeetingEcho.soundMatch(MeetingLine(track: .you, start: 10, end: 15, text: ""), [question]) == 0) // a saved line
    }
}
