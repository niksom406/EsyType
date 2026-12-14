import AVFoundation
import EsyTypeCore
import SwiftUI

/// Settings ▸ Recording: microphone, sounds, warnings and the length limit.
struct RecordingTab: View {
    @AppStorage(Pref.microphoneUID) private var microphoneUID = ""
    @AppStorage(Pref.startSound) private var startSound = false
    @AppStorage(Pref.stopSound) private var stopSound = false
    @AppStorage(Pref.soundVolume) private var volume = 0.5
    @AppStorage(Pref.noSpeechWarning) private var noSpeechWarning = true
    @AppStorage(Pref.silenceSeconds) private var silenceSeconds = 5.0
    @AppStorage(Pref.maxRecordingSeconds) private var maxSeconds = 1200.0
    @State private var microphones = MicrophoneList()
    @State private var test = MicrophoneTest()

    private var missing: Bool { !microphoneUID.isEmpty && !microphones.inputs.contains { $0.uid == microphoneUID } }

    var body: some View {
        SettingsCard(title: "Microphone") {
            SettingRow(title: "Microphone",
                       detail: missing ? "That microphone isn’t connected. EsyType uses the system default until it’s back." : "Built-in is usually best.",
                       warning: missing) {
                Picker("Microphone", selection: $microphoneUID) {
                    Text("System default (\(microphones.defaultName))").tag("")
                    ForEach(microphones.inputs) { Text($0.name).tag($0.uid) }
                    if missing { Text("Chosen microphone (not connected)").tag(microphoneUID) }
                }
                .frame(maxWidth: 280)
            }
            RowDivider()
            SettingRow(title: "Test your microphone", detail: test.result ?? "Records 5 seconds, shows the level, then discards it. Nothing is saved.",
                       warning: test.result != nil && !test.ok) {
                HStack(spacing: 12) {
                    if test.running { LevelBars(levels: test.levels.values, height: 18) }
                    Button(test.running ? "Stop" : "Test") { test.running ? test.finish() : test.run(uid: microphoneUID) }
                }
            }
        }
        SettingsCard(title: "Sounds") {
            SettingToggle(title: "Sound when recording starts", isOn: $startSound)
            RowDivider()
            SettingToggle(title: "Sound when recording stops", isOn: $stopSound)
            RowDivider()
            SettingRow(title: "Volume") {
                Slider(value: $volume, in: 0.1...1) { Text("Volume") } onEditingChanged: { editing in
                    if !editing { RecordingSound.start.play(volume: Float(volume)) }
                }
                .frame(width: 200)
                .disabled(!startSound && !stopSound)
            }
        }
        SettingsCard(title: "Limits") {
            SettingToggle(title: "Warn when no speech is heard", detail: "Pauses between sentences never warn.", isOn: $noSpeechWarning)
            RowDivider()
            SettingRow(title: "Warn after") {
                Picker("Warn after", selection: $silenceSeconds) {
                    ForEach([3.0, 5.0, 10.0], id: \.self) { Text("\(Int($0)) seconds").tag($0) }
                }
                .fixedSize()
                .disabled(!noSpeechWarning)
            }
            RowDivider()
            SettingRow(title: "Maximum recording length", detail: "You’re warned at 1 minute and 10 seconds before the end; everything recorded is still transcribed.") {
                Picker("Maximum recording length", selection: $maxSeconds) {
                    ForEach([5.0, 10.0, 20.0, 30.0], id: \.self) { Text("\(Int($0)) minutes").tag($0 * 60) }
                }
                .fixedSize()
            }
        }
        .onDisappear { test.finish() }
    }
}

/// The connected microphones, refreshed when one is plugged in or removed.
@MainActor @Observable
private final class MicrophoneList {
    var inputs = AudioInputs.all()
    var defaultName = AudioInputs.defaultID.flatMap(AudioInputs.name(of:)) ?? "none"
    @ObservationIgnored private var watcher: AudioInputWatcher?

    init() {
        watcher = AudioInputWatcher { Task { @MainActor [weak self] in self?.refresh() } }
    }

    private func refresh() {
        inputs = AudioInputs.all()
        defaultName = AudioInputs.defaultID.flatMap(AudioInputs.name(of:)) ?? "none"
    }
}

/// Records 5 seconds from the chosen microphone, in memory, and reports how loud it was.
@MainActor @Observable
private final class MicrophoneTest {
    var running = false
    var levels = LevelHistory(count: 24)
    var result: String?
    var ok = false
    @ObservationIgnored private var recorder: AudioRecorder?

    func run(uid: String) {
        guard AVCaptureDevice.authorizationStatus(for: .audio) == .authorized else {
            (result, ok) = ("Allow the microphone in Permissions first.", false)
            return
        }
        let recorder = AudioRecorder()
        recorder.deviceUID = uid
        recorder.maxSeconds = 5
        recorder.onAudio = { rms, _ in Task { @MainActor [weak self] in self?.levels.append(LevelMeter.normalized(rms: rms)) } }
        recorder.onEnded = { Task { @MainActor [weak self] in self?.finish() } }
        do { try recorder.start() } catch {
            (result, ok) = (error.localizedDescription, false)
            return
        }
        self.recorder = recorder
        levels = LevelHistory(count: 24)
        running = true
    }

    func finish() {
        guard let recorder else { return }
        let samples = recorder.stop() // discarded below: only the level is kept
        self.recorder = nil
        running = false
        switch MicrophoneCheck(samples) {
        case .noAudio: (result, ok) = ("No audio arrived. Is the microphone connected?", false)
        case .silentSignal: (result, ok) = ("Silent signal: the microphone is muted or virtual.", false)
        case .tooQuiet(let db): (result, ok) = ("No speech heard (\(Int(db)) dBFS). Speak during the test, move closer, or raise Input volume in Sound settings.", false)
        case .working(let db): (result, ok) = ("Working (\(Int(db)) dBFS).", true)
        }
    }
}
