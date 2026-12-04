import SwiftUI

/// One phrase, one persistent subject, one word-directed gesture.
struct HeartGesture: View {
    let time: Double
    var still = false
    private func ease(_ x: Double) -> Double {
        let p = min(1, max(0, x))
        return p * p * p * (p * (p * 6 - 15) + 10)
    }
    var body: some View {
        Canvas { context, size in
            let paper = Color(red: 0.91, green: 0.90, blue: 0.86)
            let ink = Color(red: 0.13, green: 0.17, blue: 0.18)
            let coral = Color(red: 0.76, green: 0.22, blue: 0.17)
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(paper))
            let scale = min(size.width / 1200, size.height / 675)
            context.translateBy(x: size.width / 2, y: size.height / 2)
            context.scaleBy(x: scale, y: scale)
            let words = ["keep", "your", "heart", "open"]
            let onsets = [0.0, 0.65, 1.3, 2.3]
            let active = onsets.lastIndex { $0 <= time } ?? 0
            let positions: [CGPoint] = [CGPoint(x: -360, y: -60), CGPoint(x: -170, y: -60), CGPoint(x: -360, y: 44), CGPoint(x: -130, y: 44)]
            for i in words.indices {
                let isActive = i == active
                // Stable baselines and spacing: timing never rearranges the phrase.
                let text = Text(words[i]).font(.system(size: 82, weight: isActive ? .semibold : .medium)).tracking(-3)
                var resolved = context.resolve(text)
                resolved.shading = .color(isActive ? ink : ink.opacity(i > active ? 0.48 : 0.78))
                context.draw(resolved, at: positions[i], anchor: .leading)
            }
            var heart = context
            heart.translateBy(x: 266, y: -4)
            let opening = still ? 0 : ease((time - 2.3) / 0.95)
            // One joined contour. The base stays intact as the top unfurls;
            // separating the subject into two halves would imply a broken heart.
            let spread = opening * 36
            let lift = opening * 27
            var contour = Path()
            contour.move(to: CGPoint(x: -spread, y: -42 - lift))
            contour.addCurve(to: CGPoint(x: -116 - opening * 12, y: -40),
                             control1: CGPoint(x: -47 - spread, y: -116 - lift),
                             control2: CGPoint(x: -116 - opening * 12, y: -112))
            contour.addCurve(to: CGPoint(x: 0, y: 112),
                             control1: CGPoint(x: -116 - opening * 12, y: 20),
                             control2: CGPoint(x: -59, y: 70))
            contour.addCurve(to: CGPoint(x: 116 + opening * 12, y: -40),
                             control1: CGPoint(x: 59, y: 70),
                             control2: CGPoint(x: 116 + opening * 12, y: 20))
            contour.addCurve(to: CGPoint(x: spread, y: -42 - lift),
                             control1: CGPoint(x: 116 + opening * 12, y: -112),
                             control2: CGPoint(x: 47 + spread, y: -116 - lift))
            heart.stroke(contour, with: .color(coral), style: StrokeStyle(lineWidth: 17, lineCap: .round, lineJoin: .round))
        }
        .accessibilityLabel("keep your heart open")
    }
}
