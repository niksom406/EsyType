import AVFoundation
import EsyTypeCore
import Foundation
import Testing
import WhisperEngine

/// jfk.wav from whisper.cpp tag b5454 (11.0 s, 16 kHz mono). See LICENCES.md.
private let jfk = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appending(path: "Fixtures/jfk.wav")

private func samples(_ url: URL) throws -> [Float] {
    let file = try AVAudioFile(forReading: url)
    #expect(file.processingFormat.sampleRate == 16_000 && file.processingFormat.channelCount == 1)
    let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length))!
    try file.read(into: buffer)
    return Array(UnsafeBufferPointer(start: buffer.floatChannelData![0], count: Int(buffer.frameLength)))
}

private func words(_ text: String) -> String {
    text.lowercased().unicodeScalars.filter { CharacterSet.letters.contains($0) || $0 == " " }
        .map(String.init).joined()
}

private func installedFile(_ model: ModelInfo) -> URL? {
    let url = ModelStore.defaultDirectory.appending(path: model.file)
    return FileManager.default.fileExists(atPath: url.path) ? url : nil
}

@Test func rejectsAFileThatIsNotAModel() {
    #expect(throws: WhisperError.cannotLoadModel) { try WhisperCppEngine(model: jfk) }
}

@Test(arguments: ModelCatalog.all.filter { installedFile($0) != nil }) // no cases until a model is installed
func transcribesEnglish(model: ModelInfo) async throws {
    let engine = try WhisperCppEngine(model: installedFile(model)!)
    let result = try await engine.transcribe(samples(jfk))
    #expect(result.language == "en")
    #expect(words(result.text).contains("ask not what your country can do for you"))
}

/// esytype.wav: macOS `say -v Samantha` (16 kHz mono), "Can EsyType recognise my speech? I am testing EsyType today."
@Test(arguments: ModelCatalog.all.filter { installedFile($0) != nil })
func promptSpellsTheAppName(model: ModelInfo) async throws {
    let engine = try WhisperCppEngine(model: installedFile(model)!)
    let audio = try samples(jfk.deletingLastPathComponent().appending(path: "esytype.wav"))
    let result = try await engine.transcribe(audio, prompt: TextCleanup.whisperPrompt)
    #expect(result.text.components(separatedBy: "EsyType").count - 1 == 2)
    #expect(result.text.hasSuffix("."), "the hint must not cost punctuation")
}

/// Room noise loud enough to pass the meeting speech test, as EsyMeet sends it: no starter sentence, unsure text
/// dropped (ADR-40). Small wrote text like "よました しょうやく" for such noise. Speech must still come through.
@Test(arguments: ModelCatalog.all.filter { installedFile($0) != nil })
func meetingNoiseGivesNoWords(model: ModelInfo) async throws {
    let engine = try WhisperCppEngine(model: installedFile(model)!)
    var seed: UInt32 = 1, smooth: Float = 0
    let noise: [Float] = (0..<160_000).map { _ in // 10 s of fan-like noise around -40 dBFS, the same every run
        seed = seed &* 1_664_525 &+ 1_013_904_223
        smooth = 0.97 * smooth + 0.03 * (Float(seed >> 8) / Float(1 << 24) - 0.5) * 0.3
        return smooth
    }
    guard case .working = MicrophoneCheck(noise) else { Issue.record("noise must pass the speech test"); return }
    let heard = try await engine.transcribe(noise, prompt: "", dropUnsure: true).text
    #expect(!heard.unicodeScalars.contains { CharacterSet.letters.contains($0) }, "\(model.id) wrote words for noise: \(heard)")
    let speech = try await engine.transcribe(samples(jfk), dropUnsure: true)
    #expect(words(speech.text).contains("ask not what your country can do for you"))
}

/// Benchmark one model per process: `ESYTYPE_BENCH_MODEL=small-q8 Scripts/test.sh --filter benchmark`.
@Test(.enabled(if: ProcessInfo.processInfo.environment["ESYTYPE_BENCH_MODEL"] != nil))
func benchmark() async throws {
    let id = ProcessInfo.processInfo.environment["ESYTYPE_BENCH_MODEL"]!
    let model = try #require(ModelCatalog.all.first { $0.id == id })
    let file = try #require(installedFile(model))
    let audio = try samples(jfk)
    let clock = ContinuousClock()
    let before = footprintMB(peak: false)

    var engine: WhisperCppEngine?
    let load = try clock.measure {
        engine = try WhisperCppEngine(model: file, useGPU: ProcessInfo.processInfo.environment["ESYTYPE_CPU"] == nil,
                                      threads: ProcessInfo.processInfo.environment["ESYTYPE_THREADS"].flatMap { Int($0) })
    }
    var first: Transcript?
    let cold = try await clock.measure { first = try await engine!.transcribe(audio) }
    var warm: [Duration] = []
    for _ in 0..<3 { warm.append(try await clock.measure { _ = try await engine!.transcribe(audio) }) }
    let median = warm.sorted()[1]
    let short = Array(audio.prefix(48_000)) // a typical 3 s dictation
    var shortRuns: [Duration] = []
    for _ in 0..<3 { shortRuns.append(try await clock.measure { _ = try await engine!.transcribe(short) }) }
    let peak = footprintMB(peak: true)
    engine = nil // what the app's idle unload does
    let seconds = { (d: Duration) in Double(d.components.seconds) + Double(d.components.attoseconds) / 1e18 }
    print(String(format: "BENCH model=%@ load=%.2fs first=%.2fs warm11s=%.2fs rtf=%.3f warm3s=%.2fs beforeMB=%.0f peakMB=%.0f afterUnloadMB=%.0f text=%@",
                 id, seconds(load), seconds(cold), seconds(median), seconds(median) / 11.0, seconds(shortRuns.sorted()[1]),
                 before, peak, footprintMB(peak: false), first!.text))
}

/// 30 minutes of audio in one call: `ESYTYPE_BENCH_MODEL=small-q8 ESYTYPE_LONG_AUDIO=1 Scripts/test.sh --filter longAudio`.
@Test(.enabled(if: ProcessInfo.processInfo.environment["ESYTYPE_LONG_AUDIO"] != nil), .timeLimit(.minutes(20)))
func longAudio() async throws {
    let id = ProcessInfo.processInfo.environment["ESYTYPE_BENCH_MODEL"] ?? "small-q8"
    let model = try #require(ModelCatalog.all.first { $0.id == id })
    let clip = try samples(jfk)
    let repeats = 30 * 60 * 16_000 / clip.count // the app's 30-minute cap
    let audio = [[Float]](repeating: clip, count: repeats).flatMap { $0 }
    let engine = try WhisperCppEngine(model: try #require(installedFile(model)))
    let clock = ContinuousClock()
    var result: Transcript?
    let elapsed = try await clock.measure { result = try await engine.transcribe(audio, language: "en") }
    let found = words(result!.text).components(separatedBy: "ask not what your country").count - 1
    print("LONG model=\(id) audio=\(audio.count / 16_000)s repeats=\(repeats) time=\(elapsed) found=\(found) peakMB=\(Int(footprintMB(peak: true)))")
    #expect(Double(found) >= Double(repeats) * 0.9) // nearly every repetition transcribed, no early stop
}

private func footprintMB(peak: Bool) -> Double {
    var info = task_vm_info_data_t()
    var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size)
    let result = withUnsafeMutablePointer(to: &info) {
        $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
            task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count)
        }
    }
    guard result == KERN_SUCCESS else { return -1 }
    return (peak ? Double(info.ledger_phys_footprint_peak) : Double(info.phys_footprint)) / 1e6
}

@Test func listsWhisperLanguages() {
    let codes = WhisperCppEngine.languages.map(\.code)
    #expect(codes.count >= 99)
    #expect(codes.contains("hi") && codes.contains("mr") && codes.first == "en")
}

/// Load/unload cycles must not grow memory: `ESYTYPE_BENCH_MODEL=small-q8 Scripts/test.sh --filter unloadCycles`.
@Test(.enabled(if: ProcessInfo.processInfo.environment["ESYTYPE_BENCH_MODEL"] != nil))
func unloadCycles() async throws {
    let model = try #require(ModelCatalog.all.first { $0.id == ProcessInfo.processInfo.environment["ESYTYPE_BENCH_MODEL"] })
    let audio = try samples(jfk)
    var after: [Int] = []
    for _ in 0..<4 {
        var engine: WhisperCppEngine? = try WhisperCppEngine(model: try #require(installedFile(model)),
                                                             useGPU: ProcessInfo.processInfo.environment["ESYTYPE_CPU"] == nil)
        _ = try await engine!.transcribe(audio)
        engine = nil
        let freed = Int(footprintMB(peak: false))
        malloc_zone_pressure_relief(nil, 0) // what the app does after unloading
        after.append(Int(footprintMB(peak: false)))
        print("CYCLE beforeRelief=\(freed) afterRelief=\(after.last!)")
    }
    print("CYCLES model=\(model.id) afterEachUnloadMB=\(after)")
    #expect(after.last! - after[1] < 30) // no growth after the first cycle's one-time setup
}

@Test func shortWindowCoversTheClip() {
    #expect(WhisperCppEngine.shortWindow(samples: 0) == 256)
    #expect(WhisperCppEngine.shortWindow(samples: 16_000) == 50 + 256) // 1 s = 50 encoder positions
    #expect(WhisperCppEngine.shortWindow(samples: 30 * 16_000) == 1500) // never past whisper's 30 s
}

/// Meeting window study (ADR-29): `ESYTYPE_BENCH_MODEL=small-q8 ESYTYPE_MEET_CLIPS=<dir with refs.tsv> Scripts/test.sh --filter meetingWindow`.
/// refs.tsv: `file<TAB>reference text`. Prints time, word errors and product names found, normal vs short window.
@Test(.enabled(if: ProcessInfo.processInfo.environment["ESYTYPE_MEET_CLIPS"] != nil), .timeLimit(.minutes(20)))
func meetingWindow() async throws {
    let env = ProcessInfo.processInfo.environment
    let model = try #require(ModelCatalog.all.first { $0.id == env["ESYTYPE_BENCH_MODEL"] })
    let dir = URL(fileURLWithPath: env["ESYTYPE_MEET_CLIPS"]!)
    let names = ["priya", "mysql", "postgresql", "kubernetes", "slack", "jira", "figma", "stripe", "germany", "japan"]
    let refs = try String(contentsOf: dir.appending(path: "refs.tsv"), encoding: .utf8)
        .split(separator: "\n").map { $0.split(separator: "\t", maxSplits: 1).map(String.init) }
    let engine = try WhisperCppEngine(model: try #require(installedFile(model)))
    _ = try await engine.transcribe(samples(jfk), language: "en") // warm up Metal
    let clock = ContinuousClock()
    let seconds = { (d: Duration) in Double(d.components.seconds) + Double(d.components.attoseconds) / 1e18 }
    var time = [0.0, 0.0], errors = [0, 0], refWords = 0, namesWanted = 0, namesFound = [0, 0], audioSeconds = 0.0
    for ref in refs {
        let audio = try samples(dir.appending(path: ref[0]))
        audioSeconds += Double(audio.count) / 16_000
        let wanted = words(ref[1]).split(separator: " ").map(String.init)
        refWords += wanted.count
        let expectedNames = names.filter { wanted.contains($0) }
        namesWanted += expectedNames.count
        for (i, short) in [false, true].enumerated() {
            var text = ""
            var best = Duration.seconds(1000)
            for _ in 0..<2 {
                let d = try await clock.measure { text = try await engine.transcribe(audio, language: "en", shortWindow: short).text }
                best = min(best, d)
            }
            time[i] += seconds(best)
            let got = words(text).split(separator: " ").map(String.init)
            let e = editDistance(wanted, got)
            errors[i] += e
            namesFound[i] += expectedNames.filter { got.contains($0) }.count
            if e > 0 { print("DIFF model=\(model.id) short=\(short) file=\(ref[0]) errors=\(e) text=\(text)") }
        }
    }
    for (i, label) in ["normal", "short"].enumerated() {
        print(String(format: "MEET model=%@ window=%@ clips=%d audio=%.0fs time=%.2fs perClip=%.3fs wer=%.2f%% names=%d/%d",
                     model.id, label, refs.count, audioSeconds, time[i], time[i] / Double(refs.count),
                     100 * Double(errors[i]) / Double(refWords), namesFound[i], namesWanted))
    }
}

private func editDistance(_ a: [String], _ b: [String]) -> Int {
    var row = Array(0...b.count)
    for i in 1...max(a.count, 1) where !a.isEmpty {
        var previous = row[0]
        row[0] = i
        for j in 1...max(b.count, 1) where !b.isEmpty {
            let saved = row[j]
            row[j] = min(row[j] + 1, row[j - 1] + 1, previous + (a[i - 1] == b[j - 1] ? 0 : 1))
            previous = saved
        }
    }
    return a.isEmpty ? b.count : row[b.count]
}

@Test func countsWordErrors() {
    #expect(editDistance(["a", "b", "c"], ["a", "c"]) == 1)
    #expect(editDistance(["a"], []) == 1 && editDistance([], ["a", "b"]) == 2)
    #expect(editDistance(["a", "b"], ["a", "x", "b", "y"]) == 2)
}
