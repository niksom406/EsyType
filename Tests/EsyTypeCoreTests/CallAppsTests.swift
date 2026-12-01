import EsyTypeCore
import Testing

struct CallAppsTests {
    @Test func callAppsAndTheirHelpersCount() {
        #expect(CallApps.name(bundleID: "us.zoom.xos") == "Zoom")
        #expect(CallApps.name(bundleID: "com.google.Chrome.helper") == "Chrome") // seen on this Mac's process list
        #expect(CallApps.name(bundleID: "com.brave.Browser.helper") == "Brave")
        #expect(CallApps.name(bundleID: "com.apple.WebKit.GPU") == "Safari")
        #expect(CallApps.name(bundleID: "com.microsoft.teams2") == "Microsoft Teams")
    }

    @Test func otherMicrophoneUsersDont() {
        #expect(CallApps.name(bundleID: "co.uk.esyai.esytype") == nil)
        #expect(CallApps.name(bundleID: "com.electron.wispr-flow.helper") == nil) // a dictation app
        #expect(CallApps.name(bundleID: "com.apple.CoreSpeech") == nil) // Siri
        #expect(CallApps.name(bundleID: "com.google.ChromeRemoteDesktop") == nil) // only whole parts of the ID match
        #expect(CallApps.name(bundleID: "") == nil)
    }
}
