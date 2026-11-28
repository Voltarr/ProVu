import AVFoundation
import CoreAudio

/// Captures the default input device via AVAudioEngine (tap only — nothing is routed to output).
public final class AudioCaptureService: ObservableObject, @unchecked Sendable {
    public enum Status: Equatable { case idle, running, denied, failed(String) }

    @Published public private(set) var status: Status = .idle
    @Published public var reference: VUReference = .minus18 {
        didSet { ballistics.setReference(reference) }
    }

    public let ballistics = BallisticsEngine()
    private let engine = AVAudioEngine()

    public init() {}

    public func start() {
        guard status != .running else { return }
        switch AVCaptureDevice.authorizationStatus(for: .audio) {
        case .authorized: startEngine()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .audio) { [weak self] ok in
                DispatchQueue.main.async { ok ? self?.startEngine() : (self?.status = .denied) }
            }
        default: status = .denied
        }
    }

    public func stop() {
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
        ballistics.reset()
        status = .idle
    }

    private func startEngine() {
        let input = engine.inputNode              // default input device
        let format = input.outputFormat(forBus: 0) // native hardware format
        guard format.sampleRate > 0, format.channelCount > 0 else {
            status = .failed("No input device available"); return
        }
        ballistics.setSampleRate(format.sampleRate)
        let engineRef = ballistics
        input.removeTap(onBus: 0)
        input.installTap(onBus: 0, bufferSize: 512, format: format) { buffer, _ in
            guard let ch = buffer.floatChannelData else { return }
            let n = Int(buffer.frameLength)
            let chans = Int(buffer.format.channelCount)
            if chans == 1 {
                engineRef.process(ch[0], count: n)
            } else {
                // Mix to mono for metering.
                var mono = [Float](repeating: 0, count: n)
                let g = 1 / Float(chans)
                for c in 0..<chans { let p = ch[c]; for i in 0..<n { mono[i] += p[i] * g } }
                mono.withUnsafeBufferPointer { engineRef.process($0.baseAddress!, count: n) }
            }
        }
        // Meter only: never connect inputNode to the output mixer (no feedback loop).
        engine.prepare()
        do { try engine.start(); status = .running }
        catch { status = .failed(error.localizedDescription) }
    }
}
