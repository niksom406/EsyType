#if DEBUG
import AppKit
import EsyTypeCore
import os

/// Debug builds only: `EsyType --meeting-probe <seconds> <file>` records a meeting (no transcription) and writes
/// each piece's track, time, length and level, never its audio or words, to check capture (EsyMeet 11.1).
enum MeetingProbe {
    static func runIfRequested() -> Bool {
        let args = CommandLine.arguments
        guard let flag = args.firstIndex(of: "--meeting-probe"), flag + 2 < args.count,
              let seconds = Double(args[flag + 1]) else { return false }
        let out = URL(fileURLWithPath: args[flag + 2])
        let lines = OSAllocatedUnfairLock(initialState: [String]())
        let capture = MeetingCapture()
        capture.microphoneUID = UserDefaults.standard.string(forKey: Pref.microphoneUID) ?? ""
        capture.onPiece = { piece in
            // Where speech starts inside the piece: the first 100 ms window above the meter's floor.
            let onset = stride(from: 0, to: piece.samples.count, by: 1_600).first {
                AudioRecorder.peakDecibels(Array(piece.samples[$0..<min($0 + 1_600, piece.samples.count)])) > -50
            } ?? 0
            let line = String(format: "piece %@ start=%.3f speech=%.3f length=%.2f peak=%.1fdB", piece.track.rawValue,
                              piece.start, piece.start + Double(onset) / 16_000, Double(piece.samples.count) / 16_000,
                              AudioRecorder.peakDecibels(piece.samples))
            lines.withLock { $0.append(line) }
        }
        let started = Date()
        do { try capture.start() } catch { lines.withLock { $0.append("error \(error.localizedDescription)") } }
        lines.withLock { $0.append(String(format: "started others=%@ after=%.2fs", "\(capture.recordsOthers)", Date().timeIntervalSince(started))) }
        RunLoop.main.run(until: started.addingTimeInterval(seconds))
        let elapsed = Date().timeIntervalSince(started)
        capture.stop()
        for (track, position, filled, dropped) in capture.stats {
            lines.withLock { $0.append(String(format: "track %@ placed=%.3fs wall=%.3fs filled=%.3fs dropped=%.3fs", track.rawValue,
                Double(position) / 16_000, elapsed, Double(filled) / 16_000, Double(dropped) / 16_000)) }
        }
        lines.withLock { $0.append("reopens others=\(capture.othersReopens)") }
        try? lines.withLock { $0.joined(separator: "\n") + "\n" }.write(to: out, atomically: true, encoding: .utf8)
        return true
    }
}
#endif
