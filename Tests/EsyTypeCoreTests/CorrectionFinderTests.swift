import Testing
@testable import EsyTypeCore

// ADR-37. Simulated: made-up field text; "known" stands in for the spell checker.
private let known: Set<String> = ["the", "a", "we", "met", "project", "falcon", "today", "hat", "cat", "went", "go", "Nikki", "to", "home", "and", "slept", "Project"]
private func find(_ typed: String, at location: Int = 0, before: String? = nil, _ now: String) -> (heard: String, wanted: String)? {
    CorrectionFinder.find(typed: typed, location: location, before: before ?? typed, now: now, isKnownWord: { known.contains($0) })
}

@Test func findsANameYouFixed() {
    let fix = find("We met project falcon today.", "We met Project FALCON-9 today.")
    #expect(fix?.heard == "project falcon" && fix?.wanted == "Project FALCON-9")
    #expect(find("I met Nikki to today.", "I met Nikita today.").map { "\($0.heard)→\($0.wanted)" } == "Nikki to→Nikita")
    #expect(find("Ask esytype.", "Ask EsyType.").map { "\($0.heard)→\($0.wanted)" } == "esytype→EsyType")
    // Dictated into the middle of a sentence: the text after it stays.
    let before = "Notes: we met falcon today and slept."
    #expect(find("we met falcon today", at: 7, before: before, "Notes: we met Falkon today and slept.")?.wanted == "Falkon")
}

@Test func ignoresOrdinaryEdits() {
    #expect(find("the cat went home", "the hat went home") == nil) // both everyday words
    #expect(find("we met today", "We met today") == nil) // capitalising a sentence
    #expect(find("we met today", "we met today, and slept") == nil) // added text, nothing swapped
    #expect(find("we met today", "we met") == nil) // deleted
    #expect(find("we met today", "we met today") == nil)
    #expect(find("we met today", "we met Zork Blorp Quux Flarg") == nil) // a rewrite, not a word fix
    #expect(find("we met today", at: 4, before: "Hi. we met today", "Hello. we met Zork") == nil) // text above changed
}
