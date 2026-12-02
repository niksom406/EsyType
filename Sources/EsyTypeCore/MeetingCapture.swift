@preconcurrency import AVFoundation
import CoreAudio
import os

/// Records a meeting as two tracks that are never mixed: "You" (the microphone) and "Others" (everything the Mac
/// plays, except EsyType). Audio stays in memory; finished pieces go to `onPiece` on an audio thread (ADR-31).
public final class MeetingCapture: @unchecked Sendable {
    public var onPiece: @Sendable (MeetingPiece) -> Void = { _ in }
    /// The level meters' value (0–1, LevelMeter): the loudest chunk of each 0.1 s, so the screen redraws at most
    /// 10 times a second per track, not for every chunk (QA H2). Audio thread.
    public var onLevel: @Sendable (MeetingTrack, Float) -> Void = { _, _ in }
    /// Set before `start()`: the microphone's Core Audio UID, "" for the system default.
    public var microphoneUID = ""
    /// After `start()`: false before macOS 14.2 or if the system-sound tap couldn't be made. Only "You" is recorded.
    public private(set) var recordsOthers = false
    /// How often the "Others" stream reopened because the default output changed.
    public var othersReopens: Int { system?.reopens ?? 0 }
    /// Diagnostics for both tracks: (position, filled, dropped) in samples.
    public var stats: [(MeetingTrack, Int, Int, Int)] {
        tracks.withLock { t in [t.you, t.others].map { ($0.track, $0.position, $0.filled, $0.dropped) } }
    }

    private let mic = AudioRecorder()
    private var system: SystemAudioCapture?
    private var timer: DispatchSourceTimer?
    private struct Tracks {
        var origin: UInt64 = 0
        var you = MeetingTimeline(track: .you), others = MeetingTimeline(track: .others)
        var loudest: [MeetingTrack: Float] = [:], sent: [MeetingTrack: Double] = [:]
    }
    private let tracks = OSAllocatedUnfairLock(initialState: Tracks())

    public init() {}

    /// Call on the main thread.
    public func start() throws {
        tracks.withLock { $0 = Tracks(origin: mach_absolute_time()) }
        mic.deviceUID = microphoneUID
        mic.onChunk = { [weak self] chunk, host in self?.add(chunk, at: host, to: .you) }
        try mic.start()
        if #available(macOS 14.2, *) {
            let system = SystemAudioCapture()
            system.onChunk = { [weak self] chunk, host in self?.add(chunk, at: host, to: .others) }
            do {
                try system.start()
                self.system = system
                recordsOthers = true
            } catch {
                Logger(subsystem: "co.uk.esyai.esytype", category: "meeting")
                    .error("System sound unavailable: \(error.localizedDescription, privacy: .public)")
            }
        }
        // A source that sends nothing (an idle output) still has to reach its pauses.
        let timer = DispatchSource.makeTimerSource(queue: .global(qos: .userInitiated))
        timer.schedule(deadline: .now() + 1, repeating: 1)
        timer.setEventHandler { [weak self] in self?.fillBoth() }
        timer.resume()
        self.timer = timer
    }

    /// Stops both tracks and sends their last pieces. Call on the main thread.
    public func stop() {
        timer?.cancel()
        timer = nil
        _ = mic.stop()
        if #available(macOS 14.2, *) { system?.stop() }
        system = nil
        let pieces = tracks.withLock { $0.you.finish() + $0.others.finish() }
        pieces.forEach(onPiece)
    }

    private func add(_ chunk: [Float], at host: UInt64, to track: MeetingTrack) {
        let rms = AudioRecorder.rms(chunk)
        let (pieces, level) = tracks.withLock { tracks in
            let time = Self.seconds(from: tracks.origin, to: host == 0 ? mach_absolute_time() : host)
            let loudest = max(tracks.loudest[track] ?? 0, rms)
            var level: Float?
            if time - (tracks.sent[track] ?? -1) >= 0.1 { (level, tracks.sent[track], tracks.loudest[track]) = (loudest, time, 0) }
            else { tracks.loudest[track] = loudest }
            return (track == .you ? tracks.you.add(chunk, at: time) : tracks.others.add(chunk, at: time), level)
        }
        if let level { onLevel(track, LevelMeter.normalized(rms: level)) }
        pieces.forEach(onPiece)
    }

    private func fillBoth() {
        let pieces = tracks.withLock { tracks in
            // shortcut: a device that delivers more than 1 s late loses the overlap; fine for the devices measured (ADR-31).
            let time = Self.seconds(from: tracks.origin, to: mach_absolute_time()) - 1
            return tracks.you.fill(until: time) + tracks.others.fill(until: time)
        }
        pieces.forEach(onPiece)
    }

    static func seconds(from origin: UInt64, to host: UInt64) -> Double {
        AVAudioTime.seconds(forHostTime: host) - AVAudioTime.seconds(forHostTime: origin)
    }
}

enum CoreAudioError: Error, LocalizedError {
    case failed(String, OSStatus)
    var errorDescription: String? { if case let .failed(call, status) = self { "\(call) failed (\(status))" } else { nil } }
}

private func check(_ status: OSStatus, _ call: String) throws {
    guard status == noErr else { throw CoreAudioError.failed(call, status) }
}

/// What the Mac plays on its current output, except EsyType, as 16 kHz mono with capture host times. A Core Audio process tap
/// (permission "System Audio Recording Only"), no screen recording. Reopens when the default output changes.
final class SystemAudioCapture: @unchecked Sendable {
    var onChunk: @Sendable ([Float], UInt64) -> Void = { _, _ in }
    private(set) var reopens = 0
    private var tap = AudioObjectID(kAudioObjectUnknown)
    private var device = AudioObjectID(kAudioObjectUnknown)
    private var proc: AudioDeviceIOProcID?
    private let queue = DispatchQueue(label: "co.uk.esyai.esytype.others", qos: .userInitiated)
    private var listener: AudioObjectPropertyListenerBlock?
    private static let defaultOutput = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDefaultOutputDevice,
        mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)

    @available(macOS 14.2, *)
    func start() throws {
        try open()
        let listener: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
            guard let self else { return }
            self.close()
            self.reopens += 1
            try? self.open() // nothing to follow (no output at all): stays closed until the next change
        }
        self.listener = listener
        var address = Self.defaultOutput
        try check(AudioObjectAddPropertyListenerBlock(AudioObjectID(kAudioObjectSystemObject), &address,
                                                      queue, listener), "listen for output changes")
    }

    @available(macOS 14.2, *)
    func stop() {
        if let listener {
            var address = Self.defaultOutput
            AudioObjectRemovePropertyListenerBlock(AudioObjectID(kAudioObjectSystemObject), &address, queue, listener)
        }
        listener = nil
        queue.sync { close() }
    }

    @available(macOS 14.2, *)
    private func open() throws {
        do {
            // Only what goes to the output you hear: a global tap also records sound sent to virtual devices.
            let output = try Self.defaultOutputUID()
            let description = CATapDescription(excludingProcesses: [try Self.ownProcess()], deviceUID: output, stream: 0)
            description.isMono = true
            description.isPrivate = true
            description.muteBehavior = .unmuted
            try check(AudioHardwareCreateProcessTap(description, &tap), "create tap")
            let settings: [String: Any] = [
                kAudioAggregateDeviceNameKey: "EsyType meeting",
                kAudioAggregateDeviceUIDKey: UUID().uuidString,
                kAudioAggregateDeviceMainSubDeviceKey: output,
                kAudioAggregateDeviceIsPrivateKey: true,
                kAudioAggregateDeviceIsStackedKey: false,
                kAudioAggregateDeviceTapAutoStartKey: true,
                kAudioAggregateDeviceSubDeviceListKey: [[kAudioSubDeviceUIDKey: output]],
                kAudioAggregateDeviceTapListKey: [[kAudioSubTapDriftCompensationKey: true,
                                                   kAudioSubTapUIDKey: description.uuid.uuidString]],
            ]
            try check(AudioHardwareCreateAggregateDevice(settings as CFDictionary, &device), "create device")
            var stream = AudioStreamBasicDescription()
            var size = UInt32(MemoryLayout<AudioStreamBasicDescription>.size)
            var address = AudioObjectPropertyAddress(mSelector: kAudioTapPropertyFormat,
                mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
            try check(AudioObjectGetPropertyData(tap, &address, 0, nil, &size, &stream), "read tap format")
            guard let format = AVAudioFormat(streamDescription: &stream), format.channelCount == 1,
                  let converter = AVAudioConverter(from: format, to: AudioRecorder.format) else {
                throw CoreAudioError.failed("tap format", -1)
            }
            let onChunk = onChunk
            try check(AudioDeviceCreateIOProcIDWithBlock(&proc, device, queue) { _, input, inputTime, _, _ in
                guard let buffer = AVAudioPCMBuffer(pcmFormat: format, bufferListNoCopy: input, deallocator: nil) else { return }
                let host = inputTime.pointee.mFlags.contains(.hostTimeValid) ? inputTime.pointee.mHostTime : 0
                onChunk(AudioRecorder.convert(buffer, with: converter), host)
            }, "create IO proc")
            try check(AudioDeviceStart(device, proc), "start")
        } catch {
            close()
            throw error
        }
    }

    @available(macOS 14.2, *)
    private func close() {
        if device != kAudioObjectUnknown {
            AudioDeviceStop(device, proc)
            if let proc { AudioDeviceDestroyIOProcID(device, proc) }
            AudioHardwareDestroyAggregateDevice(device)
        }
        if tap != kAudioObjectUnknown { AudioHardwareDestroyProcessTap(tap) }
        proc = nil
        device = AudioObjectID(kAudioObjectUnknown)
        tap = AudioObjectID(kAudioObjectUnknown)
    }

    private static func ownProcess() throws -> AudioObjectID {
        var pid = getpid()
        var process = AudioObjectID(kAudioObjectUnknown)
        var size = UInt32(MemoryLayout<AudioObjectID>.size)
        var address = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyTranslatePIDToProcessObject,
            mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
        try check(AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &address,
                                             UInt32(MemoryLayout<pid_t>.size), &pid, &size, &process), "find own process")
        return process
    }

    private static func defaultOutputUID() throws -> String {
        var id = AudioObjectID(kAudioObjectUnknown)
        var size = UInt32(MemoryLayout<AudioObjectID>.size)
        var output = defaultOutput
        try check(AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &output, 0, nil, &size, &id),
                  "find default output")
        var uid: Unmanaged<CFString>?
        size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        var address = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyDeviceUID,
            mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
        try check(AudioObjectGetPropertyData(id, &address, 0, nil, &size, &uid), "read output UID")
        guard let uid else { throw CoreAudioError.failed("read output UID", -1) }
        return uid.takeRetainedValue() as String
    }
}
