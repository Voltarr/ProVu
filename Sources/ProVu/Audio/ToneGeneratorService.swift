import Foundation
import AVFoundation

/// Calibration tone source. While enabled, a digitally generated sine replaces microphone
/// samples feeding the ballistics engine, at the level that reads exactly 0 VU for the
/// selected reference (RMS = reference dBFS, so −18 dBFS RMS by default).
public final class ToneGeneratorService: ObservableObject, @unchecked Sendable {
    public enum Frequency: Double, CaseIterable, Identifiable {
        case hz400 = 400, khz1 = 1000
        public var id: Double { rawValue }
        public var label: String { self == .hz400 ? "400 Hz" : "1 kHz" }
    }

    @Published public var isEnabled = false {
        didSet {
            if isEnabled {
                startTimer()
                if playAudibleTone { startAudioOutput() }
            } else {
                stopTimer()
                stopAudioOutput()
            }
        }
    }
    @Published public var frequency: Frequency = .hz400 {
        didSet { lock.lock(); freq = frequency.rawValue; lock.unlock() }
    }
    /// Audible output to speakers/interface (strictly defaults to false for hearing safety).
    @Published public var playAudibleTone = false {
        didSet {
            if playAudibleTone && isEnabled {
                startAudioOutput()
            } else {
                stopAudioOutput()
            }
        }
    }

    private let ballistics: BallisticsEngine
    private let loudness: LoudnessEngine
    private let lock = NSLock()
    private var freq = 400.0
    private var phase = 0.0
    private var active = false
    private var lastTime: UInt64 = 0
    private var timer: DispatchSourceTimer?
    private let queue = DispatchQueue(label: "provu.tone", qos: .userInteractive)

    private var outputEngine: AVAudioEngine?
    private var sourceNode: AVAudioSourceNode?

    /// True while the tone owns the ballistics input (the mic tap should drop its samples).
    public var isActive: Bool { lock.lock(); defer { lock.unlock() }; return active }

    public init(ballistics: BallisticsEngine, loudness: LoudnessEngine) {
        self.ballistics = ballistics
        self.loudness = loudness
    }

    private func startTimer() {
        lock.lock(); active = true; phase = 0; lastTime = DispatchTime.now().uptimeNanoseconds; lock.unlock()
        ballistics.reset(); loudness.reset()
        let t = DispatchSource.makeTimerSource(queue: queue)
        t.schedule(deadline: .now(), repeating: .milliseconds(5), leeway: .milliseconds(1))
        t.setEventHandler { [weak self] in self?.pump() }
        timer = t
        t.resume()
    }

    private func stopTimer() {
        timer?.cancel(); timer = nil
        lock.lock(); active = false; lock.unlock()
        ballistics.reset(); loudness.reset()
    }

    private func startAudioOutput() {
        stopAudioOutput()
        let eng = AVAudioEngine()
        let output = eng.outputNode
        let format = output.outputFormat(forBus: 0)
        let sampleRate = format.sampleRate > 0 ? format.sampleRate : 44100.0
        
        var outPhase = 0.0
        let node = AVAudioSourceNode { [weak self] _, _, frameCount, audioBufferList -> OSStatus in
            guard let self = self else { return noErr }
            let abl = UnsafeMutableAudioBufferListPointer(audioBufferList)
            self.lock.lock()
            let currentFreq = self.freq
            self.lock.unlock()
            let amp = self.ballistics.referenceLinearValue * 2.0.squareRoot()
            let inc = 2.0 * Double.pi * currentFreq / sampleRate
            
            for frame in 0..<Int(frameCount) {
                let val = Float(amp * sin(outPhase))
                outPhase += inc
                if outPhase > 2.0 * .pi { outPhase -= 2.0 * .pi }
                for buffer in abl {
                    guard let ptr = buffer.mData?.assumingMemoryBound(to: Float.self) else { continue }
                    ptr[frame] = val
                }
            }
            return noErr
        }
        
        eng.attach(node)
        eng.connect(node, to: eng.mainMixerNode, format: format)
        do {
            try eng.start()
            self.outputEngine = eng
            self.sourceNode = node
        } catch {
            print("ToneGenerator: Failed to start audible output: \(error)")
        }
    }

    private func stopAudioOutput() {
        outputEngine?.stop()
        outputEngine = nil
        sourceNode = nil
    }

    /// Generates however many samples have elapsed in wall-clock time and feeds them in.
    private func pump() {
        lock.lock()
        let now = DispatchTime.now().uptimeNanoseconds
        let sr = ballistics.sampleRateValue
        let n = min(Int(Double(now &- lastTime) * 1e-9 * sr), Int(sr / 4))
        guard n > 0 else { lock.unlock(); return }
        lastTime = lastTime &+ UInt64(Double(n) / sr * 1e9)
        let amp = ballistics.referenceLinearValue * 2.0.squareRoot()   // peak = RMS·√2
        let inc = 2 * Double.pi * freq / sr
        var p = phase
        var buf = [Float](repeating: 0, count: n)
        for i in 0..<n { buf[i] = Float(amp * sin(p)); p += inc; if p > 2 * .pi { p -= 2 * .pi } }
        phase = p
        lock.unlock()
        buf.withUnsafeBufferPointer { ballistics.process($0.baseAddress!, count: n); loudness.process($0.baseAddress!, count: n) }
    }
}
