import SwiftUI

/// Maps VU (dB) to a 0…1 position along the scale. Linear in voltage like a real VU movement:
/// −20 VU → 0, 0 VU → ≈0.685, +3 VU → 1.
enum VUScale {
    static let minVU = -20.0, maxVU = 3.0
    static func position(_ vu: Double) -> Double {
        let c = min(max(vu, minVU - 3), maxVU + 1)      // allow slight pin travel past the ends
        let lo = pow(10, minVU / 20), hi = pow(10, maxVU / 20)
        return (pow(10, c / 20) - lo) / (hi - lo)
    }
}

/// Arc geometry shared by scale and needle.
struct NeedleArcGeometry {
    let size: CGSize
    var pivot: CGPoint { CGPoint(x: size.width / 2, y: size.height * 1.02) }
    var radius: CGFloat { size.height * 0.88 }
    let sweep = Angle.degrees(90)                        // total sweep, centred on vertical
    func angle(_ pos: Double) -> Angle { .degrees(-45 + 90 * pos) } // 0° = straight up
    func point(_ pos: Double, r: CGFloat) -> CGPoint {
        let a = angle(pos).radians
        return CGPoint(x: pivot.x + r * CGFloat(sin(a)), y: pivot.y - r * CGFloat(cos(a)))
    }
}

struct ScaleView: View {
    let g: NeedleArcGeometry
    private let marks: [(Double, String)] = [(-20,"20"),(-10,"10"),(-7,"7"),(-5,"5"),(-3,"3"),(-2,"2"),(-1,"1"),(0,"0"),(1,"1"),(2,"2"),(3,"3")]
    private let ink = Color(red: 0.12, green: 0.09, blue: 0.06)
    private let red = Color(red: 0.75, green: 0.1, blue: 0.08)

    var body: some View {
        Canvas { ctx, _ in
            // Black scale arc up to 0 VU, red from 0 to +3.
            func arc(_ from: Double, _ to: Double, _ color: Color, _ w: CGFloat, _ r: CGFloat) {
                var p = Path()
                p.addArc(center: g.pivot, radius: r,
                         startAngle: g.angle(from) - .degrees(90), endAngle: g.angle(to) - .degrees(90), clockwise: false)
                ctx.stroke(p, with: .color(color), lineWidth: w)
            }
            let zero = VUScale.position(0)
            arc(0, zero, ink, 1.5, g.radius)
            arc(zero, 1, red, 5, g.radius - 3)
            arc(zero, 1, red, 1.5, g.radius)

            for (vu, label) in marks {
                let pos = VUScale.position(vu)
                let c = vu > 0 ? red : ink
                var tick = Path()
                tick.move(to: g.point(pos, r: g.radius))
                tick.addLine(to: g.point(pos, r: g.radius - 9))
                ctx.stroke(tick, with: .color(c), lineWidth: 1.5)
                let t = Text(label).font(.system(size: g.size.height * 0.085, weight: .semibold, design: .serif)).foregroundColor(c)
                ctx.draw(t, at: g.point(pos, r: g.radius - 20))
            }
            // Minor ticks every 1 dB between -20 and -10 are omitted by tradition; add half-steps near 0.
            for vu in stride(from: -9.0, through: 2.5, by: 0.5) where !marks.contains(where: { $0.0 == vu }) {
                var tick = Path()
                tick.move(to: g.point(VUScale.position(vu), r: g.radius))
                tick.addLine(to: g.point(VUScale.position(vu), r: g.radius - 4))
                ctx.stroke(tick, with: .color(vu > 0 ? red : ink), lineWidth: 0.8)
            }
        }
    }
}

struct NeedleArcView: View {
    let g: NeedleArcGeometry
    let vu: Double
    var body: some View {
        Canvas { ctx, _ in
            let pos = VUScale.position(vu)
            let tip = g.point(pos, r: g.radius + 2)
            // soft shadow
            var s = Path(); s.move(to: CGPoint(x: g.pivot.x + 2, y: g.pivot.y + 2)); s.addLine(to: CGPoint(x: tip.x + 2, y: tip.y + 2))
            ctx.stroke(s, with: .color(.black.opacity(0.25)), lineWidth: 2)
            var n = Path(); n.move(to: g.pivot); n.addLine(to: tip)
            ctx.stroke(n, with: .color(.black), style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
            ctx.fill(Path(ellipseIn: CGRect(x: g.pivot.x - 14, y: g.pivot.y - 14, width: 28, height: 28)), with: .color(.black))
        }
    }
}

public struct VUMeterView: View {
    @ObservedObject var capture: AudioCaptureService
    public init(capture: AudioCaptureService) { self.capture = capture }

    /// Dial (1.6:1) + gap + LUFS bar, expressed as fractions of the overall width.
    static let dialAspect = 1.6, barFraction = 0.15, gapFraction = 0.02
    public static let aspect = 1.0 / (1.0 / dialAspect + barFraction + gapFraction)

    private let buff = LinearGradient(colors: [Color(red: 0.96, green: 0.90, blue: 0.70), Color(red: 0.90, green: 0.80, blue: 0.54)],
                                      startPoint: .top, endPoint: .bottom)

    public var body: some View {
        TimelineView(.animation) { _ in
            let vu = capture.ballistics.currentVU
            let loud = capture.loudness.snapshot
            GeometryReader { geo in
                let w = geo.size.width
                VStack(spacing: w * Self.gapFraction) {
                    dial(vu: vu, lamp: loud.peakLamp)
                        .frame(width: w, height: w / Self.dialAspect)
                    LUFSBarView(snapshot: loud, mode: capture.mode)
                        .frame(width: w, height: w * Self.barFraction)
                }
            }
        }
        .aspectRatio(Self.aspect, contentMode: .fit)
        .frame(minWidth: 200)
    }

    private func dial(vu: Double, lamp: Bool) -> some View {
        GeometryReader { geo in
            let g = NeedleArcGeometry(size: geo.size)
            ZStack {
                RoundedRectangle(cornerRadius: 10).fill(buff)
                RoundedRectangle(cornerRadius: 10).strokeBorder(Color.black.opacity(0.6), lineWidth: 3)
                ScaleView(g: g)
                Text("VU").font(.system(size: geo.size.height * 0.16, weight: .bold, design: .serif))
                    .foregroundColor(Color(red: 0.12, green: 0.09, blue: 0.06))
                    .position(x: geo.size.width / 2, y: geo.size.height * 0.62)
                // PEAK lamp: lit when true-peak exceeds -1.0 dBTP
                VStack(spacing: 2) {
                    Circle().fill(lamp ? Color.red : Color.red.opacity(0.18))
                        .overlay(Circle().stroke(Color.black.opacity(0.4), lineWidth: 0.5))
                        .shadow(color: lamp ? .red : .clear, radius: 5)
                        .frame(width: 11, height: 11)
                    Text("PEAK").font(.system(size: 7, weight: .bold, design: .serif)).foregroundColor(.black.opacity(0.6))
                }
                .position(x: geo.size.width - 22, y: 22)
                Text(statusText).font(.system(size: 8.5, weight: .medium, design: .monospaced)).foregroundColor(.black.opacity(0.65))
                    .position(x: geo.size.width / 2, y: geo.size.height * 0.76)
                NeedleArcView(g: g, vu: vu)
            }
            .clipShape(RoundedRectangle(cornerRadius: 10))
        }
    }

    private var statusText: String {
        switch capture.status {
        case .running: return "\(capture.mode.label) · 0 VU = \(capture.reference.label)"
        case .idle: return capture.tone.isEnabled ? "test tone" : "stopped"
        case .denied: return capture.tone.isEnabled ? "test tone" : "microphone access denied"
        case .failed(let m): return m
        }
    }
}
