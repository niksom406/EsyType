import Testing
@testable import EsyTypeCore

// Simulated: made-up transcripts. Real dictation is in Documentation/STAGE_4_TEST_REPORT.md.
private let all = CleanupOptions()
private func clean(_ text: String, _ options: CleanupOptions = CleanupOptions(), _ language: String = "en") -> String {
    TextCleanup.clean(text, options: options, language: language)
}

@Test(arguments: [
    (" Hello world. ", true, "Hello world."),
    ("[BLANK_AUDIO]", true, ""),
    ("Hello [Music] there", true, "Hello there"),
    ("Um, so I think, uh, we should go.", true, "So I think, we should go."),
    ("Um, so I think, uh, we should go.", false, "Um, so I think, uh, we should go."),
    ("Hmm. Erm the plan is fine", true, "The plan is fine"),
    ("The umbrella and the hummus are here, umm.", true, "The umbrella and the hummus are here."),
    ("मुझे कल फ़ोन करना", true, "मुझे कल फ़ोन करना"),
    ("uh", true, ""),
] as [(String, Bool, String)])
func cleansText(input: String, fillers: Bool, expected: String) {
    #expect(clean(input, CleanupOptions(fillers: fillers)) == expected)
}

@Test func fillersOnlyWhereSafe() {
    #expect(clean("Uh-oh, the build broke.") == "Uh-oh, the build broke.")
    #expect(clean("I hmm think so.") == "I hmm think so.") // not set off: could be meant
    #expect(clean("Okay, hmm, let me check.") == "Okay, let me check.")
    #expect(clean("Summer drums are erm loud.") == "Summer drums are loud.")
    #expect(clean("उम्मीद है", all, "hi") == "उम्मीद है")
}

@Test func repeatedWordsButNotOnPurpose() {
    #expect(clean("I I think the the cat is here.") == "I think the cat is here.")
    #expect(clean("It was very very good.") == "It was very very good.")
    #expect(clean("He had had enough.") == "He had had enough.")
    #expect(clean("Bye bye.") == "Bye bye.")
    #expect(clean("No no no, not that.") == "No no no, not that.")
    #expect(clean("Call 4 4 2 now.") == "Call 4 4 2 now.")
    #expect(clean("धीरे धीरे चलो", all, "hi") == "धीरे धीरे चलो") // reduplication is grammar in Hindi
    #expect(clean("I I think.", CleanupOptions(repeatedWords: false)) == "I I think.")
}

@Test func repeatedPhrasesButNotEcho() {
    #expect(clean("I think, I think we should go.") == "I think we should go.")
    #expect(clean("We need to, we need to finish this today.") == "We need to finish this today.")
    #expect(clean("Never give up, never give up.") == "Never give up, never give up.") // an echo ends the sentence
    #expect(clean("Step by step we got there.") == "Step by step we got there.")
    #expect(clean("I think, I think we should go.", CleanupOptions(repeatedPhrases: false)) == "I think, I think we should go.")
}

@Test func punctuationAndSpacing() {
    #expect(clean("Hello , world .  How are you ?") == "Hello, world. How are you?")
    #expect(clean("Wait,,  what..") == "Wait, what.")
    #expect(clean("Really?. Yes,.") == "Really? Yes.")
    #expect(clean("Well...really?! Wow!!") == "Well...really?! Wow!!")
    #expect(clean("first,second;third") == "First, second; third")
    #expect(clean("It ended.Next one") == "It ended. Next one")
    #expect(clean("go to the meeting .see you at www.esyai.co.uk ,ok?") == "Go to the meeting. See you at www.esyai.co.uk, ok?") // found in the real preview
    #expect(clean("Para one.  \n\n\n\n  para two.") == "Para one.\n\nPara two.")
    #expect(clean("Line one\nline two") == "Line one\nLine two")
    #expect(clean("मैं ठीक हूँ ।वह भी", all, "hi") == "मैं ठीक हूँ। वह भी")
    #expect(clean("Hello , world .", CleanupOptions(punctuation: false)) == "Hello , world .")
}

@Test func capitalisationKeepsNamesAcronymsAndCode() {
    #expect(clean("hello. how are you? fine! ok") == "Hello. How are you? Fine! Ok")
    #expect(clean("iPhone and macOS work. iPad too.") == "iPhone and macOS work. iPad too.")
    #expect(clean("The NASA team met IBM.") == "The NASA team met IBM.")
    #expect(clean("i think i'm right, and i.e. so") == "I think I'm right, and i.e. so")
    #expect(clean("Use a fork, e.g. this one. etc. and more") == "Use a fork, e.g. this one. etc. and more")
    #expect(clean("hello", CleanupOptions(capitalisation: false)) == "hello")
}

@Test func neverTouchesLinksEmailsCodeOrNumbers() {
    #expect(clean("visit https://example.com/a_b?x=1,y=2 now.") == "Visit https://example.com/a_b?x=1,y=2 now.")
    #expect(clean("Mail me at priya.sharma@example.co.in, ok?") == "Mail me at priya.sharma@example.co.in, ok?")
    #expect(clean("Open src/main.swift and call snake_case_name() now.") == "Open src/main.swift and call snake_case_name() now.")
    #expect(clean("Pi is 3.14 and v2.0.1 shipped.") == "Pi is 3.14 and v2.0.1 shipped.")
    #expect(clean("see example.com.") == "See example.com.")
    #expect(clean("www.example.com www.example.com is the site") == "Www.example.com www.example.com is the site".replacingOccurrences(of: "Www", with: "www"))
}

@Test func everythingOffOnlyStripsMarkers() {
    // The marker's gap is closed; fillers, repeats and punctuation stay as Whisper wrote them.
    #expect(clean(" um [BLANK_AUDIO] the the  , x ", .none) == "um the the , x")
}

@Test func spacesAfterPreviousText() {
    #expect(TextCleanup.spaced("Please send it.", after: ".") == " Please send it.")
    #expect(TextCleanup.spaced("Hello", after: "d") == " Hello")
    #expect(TextCleanup.spaced("Hello", after: " ") == "Hello")
    #expect(TextCleanup.spaced("Hello", after: "\n") == "Hello")
    #expect(TextCleanup.spaced("Hello", after: nil) == "Hello") // start of field, or the app doesn't say
    #expect(TextCleanup.spaced("Hello", after: "(") == "Hello")
    #expect(TextCleanup.spaced(", and more", after: "d") == ", and more")
    #expect(TextCleanup.spaced("In the middle.", after: nil, before: "A") == "In the middle. ")
    #expect(TextCleanup.spaced("One", after: "d", before: "2") == " One ")
    #expect(TextCleanup.spaced("Done\n", after: nil, before: "A") == "Done\n") // a snippet's own line break
    for next: Character in [" ", "\n", ".", ",", ")"] { #expect(TextCleanup.spaced("Hello", after: nil, before: next) == "Hello") }
    #expect(TextCleanup.spaced("", after: "d", before: "A") == "")
}

// QA 2026-11-25 (Simulated): text that must come out exactly as it went in.
@Test(arguments: [
    "The password is alpha alpha bravo.", "Spell it A A R O N.", "Call 555 1212 555 1212 now.", "The code is one two one two three.",
    "My PIN is 1 2 1 2 5.", "Nine eight nine eight seven six.", "Press tab tab enter.", "New York New York is big.",
    "New York, New York is a famous song.", "Bora Bora is an island.", "The The are on tour.", "Dim sum sum up.", "I gave her her book.",
    "We shall fight, we shall fight on the beaches.", "I have a dream, I have a dream today.", "On and on and on it went.",
    "If you can, you can do it.", "What I do I do well.", "When you know, you know it’s true.", "Use A A A batteries.",
    "धीरे धीरे चलो।", // misheard as English
    "array[0] = 1", "See [1] and [note].", "The list is [a, b].", "x[1] + y[2] is z.", "file.TXT and Main.Swift", "Use .NET and the .env file.",
    "A.I. is here.", "In the U.S. we say so.", "key:value stays", "At 10 : 45 or 10:45.", "Is this :) or ;) fine?", "Wait... really?!", "...and then",
    "The ERM system is ready.", "The UM campus in Michigan.", "She said \"um\" twice.", "Uh oh, that was unexpected.", "Dr. Um is here.", "He said \"yes\" um.",
] as [String])
func neverLosesContent(text: String) {
    let expected = text == "He said \"yes\" um." ? "He said \"yes\"." : text // a closing quote isn't the start of a sentence
    let result = clean(text)
    #expect(result == expected)
    #expect(clean(result) == result) // cleaning again changes nothing
}

@Test(arguments: [
    ("We should, uh, leave at noon.", "We should leave at noon."), ("The hummus, um, was good.", "The hummus was good."),
    ("I, hmm, think so.", "I think so."), ("I bought apples, um, oranges and pears.", "I bought apples, oranges and pears."),
    ("Um? What do you mean?", "What do you mean?"), ("\"Um, I think,\" she said.", "\"I think,\" she said."), ("um um um", ""),
    ("Um, I I think, I think we can.", "I think we can."), ("So I think, I think we can.", "So I think we can."),
    ("To to go to the the https://a.com/the/the link", "To go to the https://a.com/the/the link"),
    ("(hello ) there", "(Hello) there"), ("\"hello,\" she said. \"yes.\"", "\"Hello,\" she said. \"Yes.\""), ("- one\n- two", "- One\n- Two"),
    ("in 2026.We start", "In 2026. We start"), ("phase i is done and i think i've won", "Phase i is done and I think I've won"),
    ("hello [Music] there [laughter].", "Hello there."), ("[door opens]", ""),
] as [(String, String)])
func cleansWhatItShould(input: String, expected: String) {
    #expect(clean(input) == expected)
}

@Test func eachRuleAloneKeepsCapitalsAndSpaces() {
    #expect(clean("We need to we need to finish.", CleanupOptions(fillers: false, repeatedWords: false, punctuation: false, capitalisation: false)) == "We need to finish.")
    #expect(clean("Um, we agree.", CleanupOptions(repeatedWords: false, repeatedPhrases: false, punctuation: false, capitalisation: false)) == "We agree.")
    #expect(clean("two  spaces  in src/main.swift", .none) == "two  spaces  in src/main.swift")
    #expect(clean("stray \u{E000}9\u{E001} mark") == "Stray  mark") // can't index past the protected list
}

// ADR-37. Simulated: made-up transcripts.
@Test(arguments: [
    ("It was, you know, really hard.", "It was, really hard."),
    ("You know, we should leave.", "We should leave."),
    ("I mean, it works.", "It works."),
    ("We could, I mean, try again.", "We could try again."),
    ("Like, it was fun.", "It was fun."),
    ("If you know, tell me.", "If you know, tell me."),
    ("I like, say, tea.", "I like, say, tea."),
    ("Do you know the way?", "Do you know the way?"),
    ("Things like apples, pears and plums.", "Things like apples, pears and plums."),
    ("You know what I mean.", "You know what I mean."),
] as [(String, String)])
func removesAsides(input: String, expected: String) {
    #expect(clean(input) == expected)
}

@Test func fixesCommonMisspellingsOnlyWhenOn() {
    #expect(clean("Definately a lot, alot of seperate parts. https://alot.example/seperate") == "Definitely a lot, a lot of separate parts. https://alot.example/seperate")
    #expect(clean("alot", CleanupOptions(spelling: false)) == "Alot")
    #expect(clean("alot", .none) == "alot")
    #expect(clean("alot", all, "hi") == "Alot") // English only
    #expect(CommonMisspellings.fixes.keys.allSatisfy { $0 == $0.lowercased() })
}
