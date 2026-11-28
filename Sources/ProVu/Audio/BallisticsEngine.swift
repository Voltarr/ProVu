import Foundation

/// 0 VU reference levels (dBFS RMS of a steady sine that reads 0 VU).
public enum VUReference: Double, CaseIterable, Identifiable {
    case minus14 = -14, minus18 = -18, minus20 = -20
    public var id: Double { rawValue }
    public var label: String { "\(Int(rawValue)) dBFS" }
}

/// ANSI C16.5 style VU ballistics.
///
/// Signal path: full-wave rectify (VU is an average-responding meter) → scale by the sine
/// form factor (π/(2√2)) so a sine reads its RMS → 2nd-order damped system whose natural
/// frequency is solved so the step response reaches 99% at 300 ms. With ζ = 0.8 the
/// overshoot is ≈1.5%. Rise and decay share the same linear dynamics (symmetrical).
///
/// Thread model: `process` is called from the audio thread; `currentVU` may be read from any thread.
public final class BallisticsEngine: @unchecked Sendable {
    public static let integrationTime = 0.3      // seconds to 99%
    public static let damping = 0.8              // ≈1.5% overshoot
    public static let formFactor = Double.pi / (2 * 2.0.squareRoot())
    public static let floorVU = -40.0

    private let lock = NSLock()
    private var sampleRate: Double
    private var wn: Double
    private var y = 0.0, v = 0.0                 // displacement and velocity of the 2nd-order system
    private var referenceLinear: Double
    private var published = BallisticsEngine.floorVU

    public init(sampleRate: Double = 48_000, reference: VUReference = .minus18) {
        self.sampleRate = sampleRate
        self.referenceLinear = pow(10, reference.rawValue / 20)
        self.wn = Self.solveNaturalFrequency()
    }

    public func setReference(_ ref: VUReference) {
        lock.lock(); referenceLinear = pow(10, ref.rawValue / 20); lock.unlock()
    }

    public func setSampleRate(_ sr: Double) {
        lock.lock(); sampleRate = sr; lock.unlock()
    }

    public func reset() {
        lock.lock(); y = 0; v = 0; published = Self.floorVU; lock.unlock()
    }

    public var sampleRateValue: Double { lock.lock(); defer { lock.unlock() }; return sampleRate }
    public var referenceLinearValue: Double { lock.lock(); defer { lock.unlock() }; return referenceLinear }

    /// Current needle position in VU (dB relative to the selected 0 VU reference).
    public var currentVU: Double { lock.lock(); defer { lock.unlock() }; return published }

    public func process(_ samples: UnsafePointer<Float>, count: Int) {
        lock.lock(); defer { lock.unlock() }
        let dt = 1.0 / sampleRate
        let w = wn, z = Self.damping
        var yy = y, vv = v
        let k = Self.formFactor
        for i in 0..<count {
            let u = Double(abs(samples[i])) * k
            // Semi-implicit Euler: y'' = wn²(u − y) − 2ζ·wn·y'
            vv += (w * w * (u - yy) - 2 * z * w * vv) * dt
            yy += vv * dt
        }
        y = yy; v = vv
        let lin = max(yy, 1e-9)
        published = max(Self.floorVU, 20 * log10(lin / referenceLinear))
    }

    // MARK: - Step response helpers

    /// Unit-ωn step response of an underdamped 2nd-order system.
    static func stepResponse(_ t: Double, zeta z: Double = damping) -> Double {
        let wd = (1 - z * z).squareRoot()
        return 1 - exp(-z * t) * (cos(wd * t) + z / wd * sin(wd * t))
    }

    /// Finds ωn so the first crossing of 99% happens at `integrationTime`.
    static func solveNaturalFrequency() -> Double {
        var lo = 0.0, hi = 20.0                  // first crossing of 0.99 occurs before the overshoot peak
        for _ in 0..<60 {
            let mid = (lo + hi) / 2
            stepResponse(mid) < 0.99 ? (lo = mid) : (hi = mid)
        }
        return lo / integrationTime
    }

    static func overshoot() -> Double {
        let wd = (1 - damping * damping).squareRoot()
        return exp(-damping * Double.pi / wd)
    }
}
