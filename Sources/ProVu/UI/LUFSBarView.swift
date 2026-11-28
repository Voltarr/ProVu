import SwiftUI

/// Horizontal short-term LUFS bar with zone colouring, a target marker and a 10 s peak-hold tick.
///
/// Zones are defined relative to the mode's target (streaming −14 LUFS): below target−6 slate,
/// target−6…target+1 green, target+1…target+2 amber, above target+2 red. In streaming mode that is
/// exactly < −20 / −20…−13 / −13…−12 / > −12 LUFS; Broadcast/Film mode shifts the bands to its −24 target.
struct LUFSBarView: View {
    let snapshot: LoudnessEngine.Snapshot
    let mode: MeterMode

    static let range: ClosedRange<Double> = -50 ... -5

    private static let slate = Color(red: 0.42, green: 0.47, blue: 0.54)
    private static let green = Color(red: 0.13, green: 0.80, blue: 0.40)
    private static let amber = Color(red: 0.96, green: 0.65, blue: 0.10)
    private static let red = Color(red: 0.90, green: 0.20, blue: 0.16)

    private func zones() -> [(ClosedRange<Double>, Color)] {
        let t = mode.targetLUFS
        let lo = Self.range.lowerBound, hi = Self.range.upperBound
        return [(lo ... t - 6, Self.slate), (t - 6 ... t + 1, Self.green), (t + 1 ... t + 2, Self.amber), (t + 2 ... hi, Self.red)]
    }

    private func color(for v: Double) -> Color { zones().first { $0.0.contains(v) }?.1 ?? Self.red }
    private func frac(_ v: Double) -> CGFloat {
        CGFloat((min(max(v, Self.range.lowerBound), Self.range.upperBound) - Self.range.lowerBound) / (Self.range.upperBound - Self.range.lowerBound))
    }

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let barH = h * 0.42, barY = h * 0.36
            let lufs = snapshot.shortTermLUFS
            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 6).fill(Color(white: 0.09))
                // Dim zone track
                ForEach(Array(zones().enumerated()), id: \.offset) { _, z in
                    Rectangle().fill(z.1.opacity(0.22))
                        .frame(width: (frac(z.0.upperBound) - frac(z.0.lowerBound)) * (w - 16), height: barH)
                        .offset(x: 8 + frac(z.0.lowerBound) * (w - 16), y: barY)
                }
                // Live fill, coloured by the zone it currently sits in
                Rectangle().fill(color(for: lufs))
                    .frame(width: max(0, frac(lufs) * (w - 16)), height: barH)
                    .offset(x: 8, y: barY)
                // Target marker
                Rectangle().fill(Color.white.opacity(0.85))
                    .frame(width: 1, height: barH + 6).offset(x: 8 + frac(mode.targetLUFS) * (w - 16), y: barY - 3)
                // Peak-hold tick (highest short-term level in last 10 s)
                if snapshot.peakHoldLUFS > Self.range.lowerBound {
                    Rectangle().fill(Color.white)
                        .frame(width: 2, height: barH + 4).offset(x: 8 + frac(snapshot.peakHoldLUFS) * (w - 16) - 1, y: barY - 2)
                        .shadow(color: .white.opacity(0.6), radius: 2)
                }
                HStack {
                    Text("LUFS-S").foregroundColor(.white.opacity(0.5))
                    Text(lufs > LoudnessEngine.floorLUFS ? String(format: "%.1f", lufs) : "—").foregroundColor(.white)
                    Spacer()
                    Text("TP " + (snapshot.truePeakDB > -100 ? String(format: "%.1f", snapshot.truePeakDB) : "—"))
                        .foregroundColor(snapshot.peakLamp ? Self.red : .white.opacity(0.5))
                }
                .font(.system(size: max(8, h * 0.2), weight: .medium, design: .monospaced))
                .padding(.horizontal, 8).offset(y: h * 0.04)
                // Scale labels
                ForEach([-40.0, -30, -20, -10], id: \.self) { v in
                    Text("\(Int(v))").font(.system(size: max(7, h * 0.15), design: .monospaced)).foregroundColor(.white.opacity(0.4))
                        .position(x: 8 + frac(v) * (w - 16), y: h * 0.88)
                }
            }
        }
    }
}
