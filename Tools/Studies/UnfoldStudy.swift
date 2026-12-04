import SwiftUI

/// A single authored phrase. The subject becomes the space occupied by its verb.
struct UnfoldStudy: View {
    let time: Double
    var still = false
    private func ease(_ x: Double) -> Double {
        let p = min(1, max(0, x)); return p * p * p * (p * (p * 6 - 15) + 10)
    }
    private func mix(_ a: Double, _ b: Double, _ p: Double) -> Double { a + (b - a) * p }
    var body: some View {
        Canvas { c, size in
            let ground = Color(red: 0.045, green: 0.055, blue: 0.085)
            let ivory = Color(red: 0.94, green: 0.94, blue: 0.90)
            let blue = Color(red: 0.34, green: 0.44, blue: 1)
            c.fill(Path(CGRect(origin: .zero, size: size)), with: .color(ground))
            let fit = min(size.width / 1200, size.height / 675)
            c.translateBy(x: size.width / 2, y: size.height / 2)
            c.scaleBy(x: fit, y: fit)
            let p = still ? 1 : ease((time - 2.25) / 1.05)
            let header = ["keep", "your", "heart"]
            let active = time < 0.65 ? 0 : time < 1.25 ? 1 : time < 2.25 ? 2 : 3
            let texts = header.map { Text($0).font(.system(size: 65, weight: .medium)).tracking(-2) }
            let widths = texts.map { c.resolve($0).measure(in: CGSize(width: 1000, height: 100)).width }
            var x = -(widths.reduce(0,+) + 32) / 2
            for i in header.indices {
                var text = c.resolve(texts[i])
                text.shading = .color(ivory.opacity(active == i ? 1 : active > i ? 0.8 : 0.44))
                c.draw(text, at: CGPoint(x: x, y: -165), anchor: .leading)
                x += widths[i] + 16
            }
            var stage = c
            stage.translateBy(x: 0, y: 52)
            // The lower point stays shared. Solid lobes unfold into a continuous
            // enclosing ribbon instead of separating into broken-heart halves.
            for side in [-1.0, 1.0] {
                var wing = stage
                wing.scaleBy(x: side, y: 1)
                func point(_ ax: Double, _ ay: Double, _ bx: Double, _ by: Double) -> CGPoint {
                    CGPoint(x: mix(ax, bx, p), y: mix(ay, by, p))
                }
                var shape = Path()
                shape.move(to: point(0,-65, 118,-91))
                shape.addCurve(to: point(145,-37, 330,-28), control1: point(72,-160, 200,-176), control2: point(179,-118, 348,-132))
                shape.addCurve(to: point(0,139, 0,151), control1: point(131,30, 314,57), control2: point(53,101, 110,117))
                shape.addLine(to: point(0,113, 0,126))
                shape.addCurve(to: point(0,-30, 301,-27), control1: point(0,70, 105,95), control2: point(0,10, 291,39))
                shape.addCurve(to: point(0,-65, 137,-73), control1: point(0,-30, 316,-102), control2: point(0,-65, 211,-142))
                shape.addQuadCurve(to: point(0,-65, 118,-91), control: point(0,-65, 114,-69))
                shape.closeSubpath()
                wing.fill(shape, with: .color(blue))
            }
            // The actual aperture reveals the word; there is no independent icon
            // animation beside static type. Full-size text stays sharply rendered.
            if time >= 2.25 || still {
                var word = stage
                let reveal = still ? 1 : ease((time - 2.25) / 0.55)
                func aperturePoint(_ ax: Double, _ ay: Double, _ bx: Double, _ by: Double) -> CGPoint {
                    CGPoint(x: mix(ax, bx, p), y: mix(ay, by, p))
                }
                var aperture = Path()
                aperture.move(to: aperturePoint(0,-65, -137,-73))
                aperture.addCurve(to: aperturePoint(0,-30, -301,-27),
                    control1: aperturePoint(0,-65, -211,-142), control2: aperturePoint(0,-30, -316,-102))
                aperture.addCurve(to: aperturePoint(0,113, 0,126),
                    control1: aperturePoint(0,10, -291,39), control2: aperturePoint(0,70, -105,95))
                aperture.addCurve(to: aperturePoint(0,-30, 301,-27),
                    control1: aperturePoint(0,70, 105,95), control2: aperturePoint(0,10, 291,39))
                aperture.addCurve(to: aperturePoint(0,-65, 137,-73),
                    control1: aperturePoint(0,-30, 316,-102), control2: aperturePoint(0,-65, 211,-142))
                aperture.closeSubpath()
                word.clip(to: aperture)
                word.opacity = reveal
                word.translateBy(x: 0, y: (1 - reveal) * 15 - 8)
                var open = word.resolve(Text("open").font(.system(size: 145, weight: .semibold)).tracking(-7))
                open.shading = .color(ivory)
                word.draw(open, at: .zero, anchor: .center)
            }
        }
        .accessibilityLabel("keep your heart open")
    }
}
