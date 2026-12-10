import EsyTypeCore
import Foundation
import Testing

private func newer(_ json: String, _ current: String = "0.3.0") -> String? { UpdateCheck.newer(in: Data(json.utf8), than: current) }

@Test func onlyANewerVersionIsOffered() {
    #expect(newer(#"{"version":"0.3.1"}"#) == "0.3.1")
    #expect(newer(#"{"version":"0.10.0"}"#) == "0.10.0") // numbers, not text: 10 > 3
    #expect(newer(#"{"version":"1.0.0"}"#) == "1.0.0")
    #expect(newer(#"{"version":"0.3.0"}"#) == nil)
    #expect(newer(#"{"version":"0.2.9"}"#) == nil)
    #expect(newer(#"{"version":"0.4.0"}"#, "development") == nil) // a development build never asks
}

@Test func badFilesOfferNothing() {
    for body in ["", "<html>", "{}", #"{"version":8}"#, #"{"version":"0.9.0\"; open"}"#, #"{"version":"https://x/0.9.0"}"#,
                 #"{"version":"+1.0.0"}"#, #"{"version":"1.0"}"#, #"{"version":"1.0.0.0"}"#, #"{"version":"١.٠.٠"}"#] {
        #expect(newer(body) == nil, "\(body)")
    }
}

@Test func linksAreFixed() {
    #expect(UpdateCheck.downloadURL("0.4.0").absoluteString == "https://github.com/niksom406/EsyType/releases/download/v0.4.0/EsyType-0.4.0.dmg")
    #expect(UpdateCheck.notesURL("0.4.0").absoluteString == "https://github.com/niksom406/EsyType/releases/tag/v0.4.0")
}
