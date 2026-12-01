import CoreAudio
import Foundation

/// Which call apps and browsers are using the microphone, for EsyMeet's "Meeting detected" prompt (ADR-35).
/// Dictation apps, Siri and EsyType itself aren't on the list, so they never count as a meeting.
public enum CallApps {
    /// Bundle IDs as Core Audio reports them. Browsers record through helpers ("com.google.Chrome.helper") and Safari
    /// through WebKit's GPU process; FaceTime calls run in avconferenced.
    static let known: [(id: String, name: String)] = [
        ("us.zoom.xos", "Zoom"), ("com.microsoft.teams2", "Microsoft Teams"), ("com.microsoft.teams", "Microsoft Teams"),
        ("com.tinyspeck.slackmacgap", "Slack"), ("Cisco-Systems.Spark", "Webex"), ("com.hnc.Discord", "Discord"),
        ("com.skype.skype", "Skype"), ("net.whatsapp.WhatsApp", "WhatsApp"),
        ("com.apple.FaceTime", "FaceTime"), ("com.apple.avconferenced", "FaceTime"),
        ("com.google.Chrome", "Chrome"), ("com.apple.Safari", "Safari"), ("com.apple.WebKit.GPU", "Safari"),
        ("org.mozilla.firefox", "Firefox"), ("com.microsoft.edgemac", "Edge"), ("company.thebrowser.Browser", "Arc"),
        ("com.brave.Browser", "Brave"), ("com.vivaldi.Vivaldi", "Vivaldi"), ("com.operasoftware.Opera", "Opera"),
    ]

    /// The app's name when `bundleID` is a call app or one of its helpers.
    public static func name(bundleID: String) -> String? {
        known.first { bundleID == $0.id || bundleID.hasPrefix($0.id + ".") }?.name
    }

    /// Names of the call apps using the microphone right now. `extraID` (debug tests only) counts as a call app too.
    public static func usingMicrophone(extraID: String? = nil) -> Set<String> {
        var address = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyProcessObjectList,
                                                 mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &size) == noErr else { return [] }
        var processes = [AudioObjectID](repeating: 0, count: Int(size) / MemoryLayout<AudioObjectID>.size)
        guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &size, &processes) == noErr else { return [] }
        return Set(processes.compactMap { process -> String? in
            var input: UInt32 = 0, inputSize = UInt32(MemoryLayout<UInt32>.size)
            var running = AudioObjectPropertyAddress(mSelector: kAudioProcessPropertyIsRunningInput,
                                                     mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
            guard AudioObjectGetPropertyData(process, &running, 0, nil, &inputSize, &input) == noErr, input != 0 else { return nil }
            var bundle: Unmanaged<CFString>?, bundleSize = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
            var id = AudioObjectPropertyAddress(mSelector: kAudioProcessPropertyBundleID,
                                                mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
            guard AudioObjectGetPropertyData(process, &id, 0, nil, &bundleSize, &bundle) == noErr,
                  let bundleID = bundle?.takeRetainedValue() as String? else { return nil }
            return bundleID == extraID ? bundleID : name(bundleID: bundleID)
        })
    }
}
