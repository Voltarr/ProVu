import AVFoundation
import CoreAudio

/// A CoreAudio HAL device that exposes at least one input channel.
public struct AudioInputDevice: Identifiable, Hashable {
    public let deviceID: AudioDeviceID
    public let uid: String
    public let name: String
    public var id: String { uid }

    /// Enumerates all HAL devices with input channels (USB mics, built-in, interfaces).
    public static func all() -> [AudioInputDevice] {
        var addr = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDevices,
                                              mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(AudioObjectID(kAudioObjectSystemObject), &addr, 0, nil, &size) == noErr else { return [] }
        var ids = [AudioDeviceID](repeating: 0, count: Int(size) / MemoryLayout<AudioDeviceID>.size)
        guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &addr, 0, nil, &size, &ids) == noErr else { return [] }
        return ids.compactMap { dev in
            guard inputChannelCount(dev) > 0, let uid = string(dev, kAudioDevicePropertyDeviceUID),
                  let name = string(dev, kAudioObjectPropertyName) else { return nil }
            return AudioInputDevice(deviceID: dev, uid: uid, name: name)
        }
    }

    private static func inputChannelCount(_ dev: AudioDeviceID) -> Int {
        var addr = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyStreamConfiguration,
                                              mScope: kAudioDevicePropertyScopeInput, mElement: kAudioObjectPropertyElementMain)
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(dev, &addr, 0, nil, &size) == noErr, size > 0 else { return 0 }
        let raw = UnsafeMutableRawPointer.allocate(byteCount: Int(size), alignment: MemoryLayout<AudioBufferList>.alignment)
        defer { raw.deallocate() }
        guard AudioObjectGetPropertyData(dev, &addr, 0, nil, &size, raw) == noErr else { return 0 }
        let list = UnsafeMutableAudioBufferListPointer(raw.assumingMemoryBound(to: AudioBufferList.self))
        return list.reduce(0) { $0 + Int($1.mNumberChannels) }
    }

    private static func string(_ dev: AudioObjectID, _ selector: AudioObjectPropertySelector) -> String? {
        var addr = AudioObjectPropertyAddress(mSelector: selector, mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
        var cf: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        guard AudioObjectGetPropertyData(dev, &addr, 0, nil, &size, &cf) == noErr, let s = cf else { return nil }
        return s.takeRetainedValue() as String
    }
}

/// Captures a selectable input device via AVAudioEngine (tap only — nothing is routed to output).

public enum ChannelMode: String, CaseIterable, Identifiable {
    case ch1 = "ch1"
    case ch2 = "ch2"
    case stereoSum = "stereo"
    
    public var id: String { rawValue }
    public var label: String {
        switch self {
        case .ch1: return "Ch 1 (Mono)"
        case .ch2: return "Ch 2 (Mono)"
        case .stereoSum: return "Stereo (L+R)"
        }
    }
}

public final class AudioCaptureService: ObservableObject, @unchecked Sendable {
    @Published public var isMuted = false
    @Published public var channelMode: ChannelMode = ChannelMode(rawValue: UserDefaults.standard.string(forKey: "ProVu.channelMode") ?? "") ?? .ch1 {
        didSet { UserDefaults.standard.set(channelMode.rawValue, forKey: "ProVu.channelMode") }
    }
    @Published public private(set) var activeChannelCount: Int = 1
    public enum Status: Equatable { case idle, running, denied, failed(String) }
    public static let systemDefaultTag = ""      // picker tag meaning "follow system default"
    private static let deviceKey = "ProVu.inputDeviceUID"

    @Published public private(set) var status: Status = .idle
    @Published public private(set) var devices: [AudioInputDevice] = []
    /// Metering mode: sets the 0 VU reference and the LUFS target.
    @Published public var mode: MeterMode = MeterMode(rawValue: UserDefaults.standard.string(forKey: "ProVu.mode") ?? "") ?? .streaming {
        didSet {
            UserDefaults.standard.set(mode.rawValue, forKey: "ProVu.mode")
            ballistics.setReference(mode.reference)
        }
    }
    public var reference: VUReference { mode.reference }
    /// UID of the selected device, or `systemDefaultTag`.
    @Published public var selectedDeviceUID: String = UserDefaults.standard.string(forKey: deviceKey) ?? "" {
        didSet {
            UserDefaults.standard.set(selectedDeviceUID, forKey: Self.deviceKey)
            if oldValue != selectedDeviceUID, status == .running { restart() }
        }
    }

    public let ballistics = BallisticsEngine()
    public let loudness = LoudnessEngine()
    public private(set) lazy var tone = ToneGeneratorService(ballistics: ballistics, loudness: loudness)
    private var engine = AVAudioEngine()
    private var listener: AudioObjectPropertyListenerBlock?

    public init() {
        ballistics.setReference(mode.reference)
        if AVCaptureDevice.authorizationStatus(for: .audio) == .authorized {
            refreshDevices()
        }
        var addr = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDevices,
                                              mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
        let block: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
            if AVCaptureDevice.authorizationStatus(for: .audio) == .authorized {
                self?.refreshDevices()
            }
        }
        listener = block
        AudioObjectAddPropertyListenerBlock(AudioObjectID(kAudioObjectSystemObject), &addr, .main, block)
    }

    public func refreshDevices() {
        let list = AudioInputDevice.all()
        DispatchQueue.main.async { [self] in
            devices = list
            // A vanished device falls back to system default for this session (preference is kept).
            if status == .running, !selectedDeviceUID.isEmpty, !list.contains(where: { $0.uid == selectedDeviceUID }) { restart() }
        }
    }

    public func start() {
        guard status != .running else { return }
        switch AVCaptureDevice.authorizationStatus(for: .audio) {
        case .authorized:
            refreshDevices()
            startEngine()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .audio) { [weak self] ok in
                DispatchQueue.main.async {
                    if ok {
                        self?.refreshDevices()
                        self?.startEngine()
                    } else {
                        self?.status = .denied
                    }
                }
            }
        case .denied, .restricted:
            status = .denied
        @unknown default:
            status = .denied
        }
    }

    public func stop() {
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
        if !tone.isActive { ballistics.reset(); loudness.reset() }
        status = .idle
    }

    private func restart() { stop(); engine = AVAudioEngine(); startEngine() }

    private func startEngine() {
        let input = engine.inputNode
        if let dev = devices.first(where: { $0.uid == selectedDeviceUID }), let au = input.audioUnit {
            var id = dev.deviceID
            let err = AudioUnitSetProperty(au, kAudioOutputUnitProperty_CurrentDevice, kAudioUnitScope_Global, 0, &id,
                                           UInt32(MemoryLayout<AudioDeviceID>.size))
            if err != noErr { status = .failed("Could not select \(dev.name) (\(err))"); return }
        }
        let format = input.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0 else {
            status = .failed("No input device available"); return
        }
        ballistics.setSampleRate(format.sampleRate)
        loudness.setSampleRate(format.sampleRate)
        let engineRef = ballistics, loudRef = loudness, toneRef = tone
        input.removeTap(onBus: 0)
        DispatchQueue.main.async { [weak self] in self?.activeChannelCount = Int(format.channelCount) }
        input.installTap(onBus: 0, bufferSize: 512, format: format) { [weak self] buffer, _ in
            if toneRef.isActive { return }               // calibration tone owns the meter
            if self?.isMuted == true {
                engineRef.reset()
                loudRef.reset()
                return
            }
            guard let ch = buffer.floatChannelData else { return }
            let n = Int(buffer.frameLength)
            let chans = Int(buffer.format.channelCount)
            if chans == 1 {
                engineRef.process(ch[0], count: n); loudRef.process(ch[0], count: n)
            } else {
                let mode = self?.channelMode ?? .ch1
                switch mode {
                case .ch1:
                    engineRef.process(ch[0], count: n); loudRef.process(ch[0], count: n)
                case .ch2:
                    let src = chans > 1 ? ch[1] : ch[0]
                    engineRef.process(src, count: n); loudRef.process(src, count: n)
                case .stereoSum:
                    var mono = [Float](repeating: 0, count: n)
                    let g: Float = 0.5
                    for c in 0..<min(2, chans) { let p = ch[c]; for i in 0..<n { mono[i] += p[i] * g } }
                    mono.withUnsafeBufferPointer { engineRef.process($0.baseAddress!, count: n); loudRef.process($0.baseAddress!, count: n) }
                }
            }
        }
        engine.prepare()
        do { try engine.start(); status = .running }
        catch { status = .failed(error.localizedDescription) }
    }
}
