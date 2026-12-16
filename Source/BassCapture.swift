import CoreAudio
import Foundation

struct BassDetector {
    private let highEdge: Double
    private let lowEdge: Double
    private var low = 0.0
    private var high = 0.0
    private var bassPower = 0.0
    private var signalPower = 0.0
    private var samples = 0
    private var baseline = 0.002
    private var previous = 0.0
    private var refractory = 0
    private let window: Int

    init(sampleRate: Double) {
        highEdge = 1 - exp(-2 * .pi * 145 / sampleRate)
        lowEdge = 1 - exp(-2 * .pi * 34 / sampleRate)
        window = max(1, Int(sampleRate * 0.025))
    }

    mutating func ingest(_ sample: Float) -> Double? {
        guard sample.isFinite else { return nil }
        let value = Double(sample)
        high += (value - high) * highEdge
        low += (value - low) * lowEdge
        let bass = high - low
        bassPower += bass * bass
        signalPower += value * value
        samples += 1
        guard samples == window else { return nil }

        let level = sqrt(bassPower / Double(samples))
        let broadband = sqrt(signalPower / Double(samples))
        let rise = level / max(previous, 0.003)
        let contrast = level / max(baseline, 0.004)
        previous = level
        baseline += (level - baseline) * 0.065
        bassPower = 0
        signalPower = 0
        samples = 0
        if refractory > 0 { refractory -= 1; return nil }
        guard level > 0.007, level > broadband * 0.34, contrast > 1.30,
              rise > 1.14 || contrast > 2.20 else { return nil }
        refractory = 7
        return min(1, max(0.24, (contrast - 1) * 0.42))
    }
}

@available(macOS 14.2, *)
final class BassCapture {
    private var tap = AudioObjectID(kAudioObjectUnknown)
    private var device = AudioObjectID(kAudioObjectUnknown)
    private var proc: AudioDeviceIOProcID?
    private var running = false

    func start(onVoice: (([Float],Double,Double)->Void)? = nil, onBands: @escaping (AudioBands) -> Void, onHit: @escaping (Double, Double) -> Void) throws {
        let description = CATapDescription(monoGlobalTapButExcludeProcesses: [])
        description.name = "LyricGlass bass detection"
        description.isPrivate = true
        description.muteBehavior = .unmuted
        do {
            try check(AudioHardwareCreateProcessTap(description, &tap))
            var address = AudioObjectPropertyAddress(mSelector: kAudioTapPropertyFormat,
                                                     mScope: kAudioObjectPropertyScopeGlobal,
                                                     mElement: kAudioObjectPropertyElementMain)
            var format = AudioStreamBasicDescription()
            var size = UInt32(MemoryLayout<AudioStreamBasicDescription>.size)
            try check(AudioObjectGetPropertyData(tap, &address, 0, nil, &size, &format))
            guard format.mFormatID == kAudioFormatLinearPCM,
                  format.mFormatFlags & kAudioFormatFlagIsFloat != 0,
                  format.mBitsPerChannel == 32, format.mSampleRate > 0 else {
                throw NSError(domain: "LyricGlassAudioFormat", code: 1)
            }
            let configuration: [String: Any] = [
                kAudioAggregateDeviceNameKey: "LyricGlass Audio",
                kAudioAggregateDeviceUIDKey: UUID().uuidString,
                kAudioAggregateDeviceIsPrivateKey: true,
                kAudioAggregateDeviceTapAutoStartKey: true,
                kAudioAggregateDeviceTapListKey: [[
                    kAudioSubTapUIDKey: description.uuid.uuidString,
                    kAudioSubTapDriftCompensationKey: true
                ]]
            ]
            try check(AudioHardwareCreateAggregateDevice(configuration as CFDictionary, &device))
            let hz = format.mSampleRate
            var meter = BandMeter(rate: format.mSampleRate)
            var detector = BassDetector(sampleRate: format.mSampleRate)
            try check(AudioDeviceCreateIOProcIDWithBlock(&proc, device, nil) { _, input, _, _, _ in
                let buffers = UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating: input))
                guard let buffer = buffers.first, let bytes = buffer.mData else { return }
                let channels = max(1, Int(buffer.mNumberChannels))
                let length = Int(buffer.mDataByteSize) / MemoryLayout<Float>.size
                let samples = bytes.assumingMemoryBound(to: Float.self)
                if let onVoice, length > 0 {
                    let time = ProcessInfo.processInfo.systemUptime - Double(length/channels)/hz
                    let mono = stride(from:0,to:length,by:channels).map { samples[$0] }
                    DispatchQueue.main.async { onVoice(mono,hz,time) }
                }
                var strength = 0.0
                for index in stride(from: 0, to: length, by: channels) {
                    if let levels = meter.push(samples[index]) {
                        DispatchQueue.main.async { onBands(levels) }
                    }
                    if let hit = detector.ingest(samples[index]) { strength = max(strength, hit) }
                }
                if strength > 0 {
                    let eventTime = ProcessInfo.processInfo.systemUptime
                    let eventStrength = strength
                    DispatchQueue.main.async { onHit(eventTime, eventStrength) }
                }
            })
            guard let proc else { throw NSError(domain: "LyricGlassAudioTap", code: 1) }
            try check(AudioDeviceStart(device, proc))
            running = true
        } catch {
            stop()
            throw error
        }
    }

    private func check(_ status: OSStatus) throws {
        guard status == noErr else { throw NSError(domain: NSOSStatusErrorDomain, code: Int(status)) }
    }

    func stop() {
        if let proc {
            if running { AudioDeviceStop(device, proc) }
            AudioDeviceDestroyIOProcID(device, proc)
        }
        if device != kAudioObjectUnknown { AudioHardwareDestroyAggregateDevice(device) }
        if tap != kAudioObjectUnknown { AudioHardwareDestroyProcessTap(tap) }
        running = false
        proc = nil
        device = kAudioObjectUnknown
        tap = kAudioObjectUnknown
    }

    deinit { stop() }
}
