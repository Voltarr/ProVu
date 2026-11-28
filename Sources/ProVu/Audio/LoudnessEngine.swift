import Foundation

/// Metering mode: ties the VU 0-reference to a loudness target.
public enum MeterMode: String, CaseIterable, Identifiable {
    case streaming, broadcast
    public var id: String { rawValue }
    public var label: String { self == .streaming ? "Streaming / Zoom [-14]" : "Broadcast / Film [-24]" }
    /// 0 VU reference (dBFS RMS).
    public var reference: VUReference { self == .streaming ? .minus14 : .minus20 }
    /// Short-term loudness target marked on the LUFS bar.
    public var targetLUFS: Double { self == .streaming ? -14 : -24 }
}

/// ITU-R BS.1770-4 short-term loudness (K-weighted, 3 s sliding window) plus a 4x-oversampled
/// true-peak detector. Mono input; call `process` from the audio thread, read `snapshot` anywhere.
public final class LoudnessEngine: @unchecked Sendable {
    public struct Snapshot: Equatable {
        public var shortTermLUFS = LoudnessEngine.floorLUFS
        public var peakHoldLUFS = LoudnessEngine.floorLUFS     // highest short-term value in the last 10 s
        public var truePeakDB = -120.0                         // dBTP over the most recent block
        public var peakLamp = false                            // true-peak above ceiling (latched ~1.5 s)
    }

    public static let floorLUFS = -70.0
    public static let ceilingDBTP = -1.0
    static let blockSeconds = 0.05
    static let windowBlocks = 60          // 3 s
    static let holdBlocks = 200           // 10 s
    static let lampBlocks = 30            // 1.5 s

    private struct Biquad {
        var b0 = 1.0, b1 = 0.0, b2 = 0.0, a1 = 0.0, a2 = 0.0
        var z1 = 0.0, z2 = 0.0
        @inline(__always) mutating func run(_ x: Double) -> Double {   // transposed direct form II
            let y = b0 * x + z1
            z1 = b1 * x - a1 * y + z2
            z2 = b2 * x - a2 * y
            return y
        }
    }

    // 4x polyphase interpolator: 49-tap Blackman-windowed sinc, centre tap at 24 (phase 0 = original samples).
    static let taps = 13
    static let phases: [[Double]] = {
        let len = 49, c = 24.0
        var h = [Double](repeating: 0, count: 52)
        for m in 0..<len {
            let t = (Double(m) - c) / 4
            let s = t == 0 ? 1 : sin(Double.pi * t) / (Double.pi * t)
            let w = 0.42 - 0.5 * cos(2 * .pi * Double(m) / Double(len - 1)) + 0.08 * cos(4 * .pi * Double(m) / Double(len - 1))
            h[m] = s * w
        }
        return (0..<4).map { p in (0..<taps).map { h[4 * $0 + p] } }
    }()

    private let lock = NSLock()
    private var sampleRate = 48_000.0
    private var shelf = Biquad(), highpass = Biquad()
    private var hist = [Double](repeating: 0, count: 26)
    private var pos = 0

    private var blockLen = 2400, blockCount = 0
    private var blockSumSq = 0.0, blockPeak = 0.0
    private var ring = [Double](repeating: 0, count: LoudnessEngine.windowBlocks)
    private var ringFill = 0, ringPos = 0, ringSum = 0.0
    private var holdRing = [Double](repeating: LoudnessEngine.floorLUFS, count: LoudnessEngine.holdBlocks)
    private var holdPos = 0
    private var lampLeft = 0
    private var snap = Snapshot()

    public init() { configure(sampleRate: 48_000) }

    public var snapshot: Snapshot { lock.lock(); defer { lock.unlock() }; return snap }

    public func setSampleRate(_ sr: Double) {
        lock.lock(); defer { lock.unlock() }
        guard sr != sampleRate else { return }
        configure(sampleRate: sr)
    }

    public func reset() { lock.lock(); configure(sampleRate: sampleRate); lock.unlock() }

    /// K-weighting coefficients per BS.1770-4 (bilinear transform of the published analog prototypes).
    private func configure(sampleRate sr: Double) {
        sampleRate = sr
        // Stage 1: high-shelf (+4 dB, ~1.68 kHz)
        let f0 = 1681.974450955533, G = 3.999843853973347, Q = 0.7071752369554196
        var K = tan(Double.pi * f0 / sr)
        let Vh = pow(10, G / 20), Vb = pow(Vh, 0.4996667741545416)
        var a0 = 1 + K / Q + K * K
        shelf = Biquad(b0: (Vh + Vb * K / Q + K * K) / a0, b1: 2 * (K * K - Vh) / a0, b2: (Vh - Vb * K / Q + K * K) / a0,
                       a1: 2 * (K * K - 1) / a0, a2: (1 - K / Q + K * K) / a0)
        // Stage 2: RLB high-pass (~38 Hz)
        let f1 = 38.13547087602444, Q1 = 0.5003270373238773
        K = tan(Double.pi * f1 / sr)
        a0 = 1 + K / Q1 + K * K
        highpass = Biquad(b0: 1, b1: -2, b2: 1, a1: 2 * (K * K - 1) / a0, a2: (1 - K / Q1 + K * K) / a0)

        hist = [Double](repeating: 0, count: 26); pos = 0
        blockLen = max(1, Int(sr * Self.blockSeconds)); blockCount = 0; blockSumSq = 0; blockPeak = 0
        ring = [Double](repeating: 0, count: Self.windowBlocks); ringFill = 0; ringPos = 0; ringSum = 0
        holdRing = [Double](repeating: Self.floorLUFS, count: Self.holdBlocks); holdPos = 0
        lampLeft = 0
        snap = Snapshot()
    }

    public func process(_ x: UnsafePointer<Float>, count: Int) {
        lock.lock(); defer { lock.unlock() }
        let ceiling = pow(10, Self.ceilingDBTP / 20)
        for i in 0..<count {
            let s = Double(x[i])

            // K-weighted energy
            let k = highpass.run(shelf.run(s))
            blockSumSq += k * k

            // True peak (unweighted, 4x oversampled)
            pos = (pos + Self.taps - 1) % Self.taps
            hist[pos] = s; hist[pos + Self.taps] = s
            for p in 0..<4 {
                var acc = 0.0
                let ph = Self.phases[p]
                for t in 0..<Self.taps { acc += ph[t] * hist[pos + t] }
                blockPeak = max(blockPeak, abs(acc))
            }

            blockCount += 1
            if blockCount == blockLen { endBlock(ceiling: ceiling) }
        }
    }

    private func endBlock(ceiling: Double) {
        let ms = blockSumSq / Double(blockLen)
        ringSum += ms - ring[ringPos]
        ring[ringPos] = ms
        ringPos = (ringPos + 1) % Self.windowBlocks
        ringFill = min(ringFill + 1, Self.windowBlocks)
        let mean = max(ringSum, 0) / Double(ringFill)
        let lufs = mean > 1e-12 ? max(Self.floorLUFS, -0.691 + 10 * log10(mean)) : Self.floorLUFS

        holdRing[holdPos] = lufs
        holdPos = (holdPos + 1) % Self.holdBlocks
        let hold = holdRing.max() ?? Self.floorLUFS

        if blockPeak > ceiling { lampLeft = Self.lampBlocks } else if lampLeft > 0 { lampLeft -= 1 }
        snap = Snapshot(shortTermLUFS: lufs, peakHoldLUFS: hold,
                        truePeakDB: blockPeak > 1e-6 ? 20 * log10(blockPeak) : -120, peakLamp: lampLeft > 0)
        blockCount = 0; blockSumSq = 0; blockPeak = 0
    }
}
