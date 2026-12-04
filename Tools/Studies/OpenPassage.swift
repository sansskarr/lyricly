import SwiftUI

/// An isolated art-direction study. Original sample words and authored timing,
/// not a lyric-provider fixture or a special case in the shipping matcher.
struct OpenPassage: View {
    let time: Double
    var still = false
    private let ink = Color(red: 0.94, green: 0.91, blue: 0.85)
    private let field = Color(red: 0.055, green: 0.045, blue: 0.065)

    static func ease(_ value: Double) -> Double {
        let t = min(1, max(0, value))
        return t * t * (3 - 2 * t)
    }

    var body: some View {
        GeometryReader { geometry in
            Canvas { context, _ in
                let scale = min(geometry.size.width / 1200, geometry.size.height / 675)
                context.fill(Path(CGRect(origin: .zero, size: geometry.size)), with: .color(field))
                context.translateBy(x: (geometry.size.width - 1200 * scale) / 2,
                                    y: (geometry.size.height - 675 * scale) / 2)
                context.scaleBy(x: scale, y: scale)
                drawForm(in: context)
                let phase = time < 5.4 ? 0 : time < 10.8 ? 1 : 2
                let start = [0.0, 5.4, 10.8][phase]
                let age = time - start
                // One short editorial handoff. The form is continuous; words
                // remain entirely readable throughout their active interval.
                // Cut the words cleanly at the boundary. Overlapping readable
                // phrases produced a double-exposure smear during the handoff.
                drawWords(phase: phase, in: context,
                          opacity: still ? 1 : 0.6 + 0.4 * Self.ease(age / 0.24),
                          offset: still ? 0 : 20 * (1 - Self.ease(age / 0.32)))
            }
        }
        .accessibilityLabel(time < 5.4 ? "keep your heart open" :
                            time < 10.8 ? "let the light come in" : "we begin again")
    }

    private func drawWords(phase: Int, in context: GraphicsContext, opacity: Double, offset: Double) {
        // Explicit editorial breaks belong only to this study. Production must
        // derive equivalent composition from measured text, never these strings.
        let lines: [[String]] = [["keep your", "heart", "open."],
                                 ["let the", "light", "come in."],
                                 ["we", "begin", "again."]]
        let onsets: [[Double]] = [[0.0, 0.7, 1.65, 3.1], [5.4, 5.9, 6.6, 8.0, 8.65], [10.8, 11.7, 13.2]]
        let active = onsets[phase].lastIndex(where: { $0 <= time }) ?? 0
        var wordIndex = 0
        var layer = context
        layer.opacity = opacity
        layer.translateBy(x: 0, y: offset)
        for (row, line) in lines[phase].enumerated() {
            let fontSize: CGFloat = row == 0 ? 52 : 112
            let weight: Font.Weight = row == 0 ? .medium : .semibold
            var x: CGFloat = 94
            let y: CGFloat = [205, 316, 435][row]
            for word in line.split(separator: " ") {
                let focus = wordIndex == active
                let color = focus ? ink : ink.opacity(wordIndex < active ? 0.9 : 0.64)
                let type = Text(String(word)).font(.system(size: fontSize, weight: weight))
                    .tracking(row == 0 ? -1.5 : -5).foregroundColor(color)
                let resolved = layer.resolve(type)
                let width = resolved.measure(in: CGSize(width: 1000, height: 200)).width
                // No underline, badge, pulsating scale or reflow. A brief light
                // bloom settles onto the exact word's stable silhouette.
                let onset = onsets[phase][wordIndex]
                let settle = still ? 0 : max(0, 1 - (time - onset) / 0.28)
                if focus && settle > 0 {
                    var glow = layer
                    glow.opacity *= settle * 0.18
                    glow.addFilter(.blur(radius: 7))
                    glow.draw(resolved, at: CGPoint(x: x, y: y), anchor: .leading)
                }
                layer.draw(resolved, at: CGPoint(x: x, y: y), anchor: .leading)
                x += width + fontSize * 0.24
                wordIndex += 1
            }
        }
    }

    private func drawForm(in context: GraphicsContext) {
        let t = still ? (time < 5.4 ? 2.2 : time < 10.8 ? 7.4 : 13.2) : time
        let opening = Self.ease((t - 3.1) / 1.7)
        let toLight = Self.ease((t - 5.4) / 1.35)
        let renewal = Self.ease((t - 10.8) / 1.8)
        let breath = still ? 0 : sin(t * 0.65) * 0.012
        let center = CGPoint(x: 878, y: 333)
        let radius = 181.0 + opening * 16 + renewal * 14
        var form = context
        form.translateBy(x: center.x, y: center.y)
        form.rotate(by: .degrees(-9 + toLight * 9 + renewal * 12))
        // One continuous, sculpted ribbon. The same surface opens into an
        // aperture for "light", then turns back toward itself for "again".
        func point(_ angle: Double, _ lane: Double) -> CGPoint {
            let heartX = pow(sin(angle), 3)
            let heartY = -(13 * cos(angle) - 5 * cos(2 * angle) -
                           2 * cos(3 * angle) - cos(4 * angle)) / 17
            let circleX = sin(angle)
            let circleY = -cos(angle)
            let inner = 0.68 + opening * 0.12 * (1 - toLight)
            let radial = inner + lane * (1 - inner) + breath
            let twist = renewal * 0.18 * sin(angle * 2)
            let x = (heartX * (1 - toLight) + circleX * toLight) * radius * radial
            let y = (heartY * (1 - toLight) + circleY * toLight) * radius * radial
            return CGPoint(x: x + twist * radius, y: y + (lane - 0.5) * 25 * cos(angle))
        }
        let segments = 240
        let lanes = 30
        for laneIndex in 0..<lanes {
            let lane = Double(laneIndex) / Double(lanes - 1)
            for segment in 0..<segments {
                let a = Double(segment) / Double(segments) * 2 * Double.pi
                let b = Double(segment + 1) / Double(segments) * 2 * Double.pi
                // Light travels across the material, not over the lyric.
                let light = 0.5 + 0.5 * cos(a - 0.8 + lane * 1.8 - toLight * 0.55)
                let edge = pow(lane, 4) * 0.22
                let red = 0.46 + 0.49 * light + edge * 0.2
                let green = 0.10 + 0.36 * light + toLight * 0.16 + edge
                let blue = 0.13 + 0.20 * light + toLight * 0.08 + edge
                var path = Path()
                path.move(to: point(a, lane))
                path.addLine(to: point(b, lane))
                form.stroke(path, with: .color(Color(red: min(1, red),
                            green: min(1, green), blue: min(1, blue))),
                            style: StrokeStyle(lineWidth: 3.3, lineCap: .round))
            }
        }
        // The aperture opens with the verb. No artwork disappears mid-phrase.
        if toLight > 0 {
            var light = form
            light.opacity = 0.16 * toLight
            let halo = Path(ellipseIn: CGRect(x: -115, y: -115, width: 230, height: 230))
            light.fill(halo, with: .radialGradient(Gradient(colors: [
                Color(red: 0.96, green: 0.63, blue: 0.36), field.opacity(0)
            ]), center: .zero, startRadius: 0, endRadius: 115))
        }
    }
}
