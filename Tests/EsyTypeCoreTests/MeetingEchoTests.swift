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
