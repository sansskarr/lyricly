import SwiftUI

/// Authored semantic-motion study. Time is deterministic for export and seeking.
struct IllustratedPassage: View {
    let time: Double
    var still = false
    private let ink = Color(red: 0.93, green: 0.92, blue: 0.86)
    private let accent = Color(red: 1, green: 0.40, blue: 0.29)
    private let dim = Color(red: 0.22, green: 0.29, blue: 0.32)
    private var index: Int { SpatialPassage.phrases.lastIndex { $0.start <= time } ?? 0 }
    private func ease(_ value: Double) -> Double { 1 - pow(1 - min(1, max(0, value)), 3) }
    var body: some View {
        Canvas { c, size in
            c.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(red: 0.055, green: 0.085, blue: 0.10)))
            let fit = min(size.width / 1200, size.height / 675)
            c.translateBy(x: size.width / 2, y: size.height / 2)
            c.scaleBy(x: fit, y: fit)
            let phrase = SpatialPassage.phrases[index]
            let age = time - phrase.start
            let t = still ? 1.5 : age
            var scene = c
            scene.translateBy(x: 0, y: -85)
            // A short dissolve bridges scenes; each scene remains visible to its phrase end.
            let incoming = index == 0 || still ? 1 : ease(age / 0.22)
            if index > 0 && incoming < 1 {
                var old = scene
                old.opacity = 1 - incoming
                drawScene(index - 1, t: time - SpatialPassage.phrases[index - 1].start, in: old)
            }
            scene.opacity = incoming
            drawScene(index, t: t, in: scene)
            let words = phrase.text.split(separator: " ").map(String.init)
            let active = phrase.onsets.lastIndex { $0 <= time } ?? 0
            let rows = [0..<phrase.split, phrase.split..<words.count]
            let texts = words.map { Text($0).font(.system(size: 53, weight: .semibold)).tracking(-1.6) }
            let widths = texts.map { c.resolve($0).measure(in: CGSize(width: 1200, height: 90)).width }
            for (rowNumber, row) in rows.enumerated() {
                let width = row.reduce(CGFloat.zero) { $0 + widths[$1] } + CGFloat(row.count - 1) * 14
                var x = -width / 2
                for word in row {
                    var text = c.resolve(texts[word])
                    text.shading = .color(word == active ? accent : ink.opacity(word > active ? 0.55 : 1))
                    c.draw(text, at: CGPoint(x: x, y: 182 + CGFloat(rowNumber) * 61), anchor: .leading)
                    x += widths[word] + 14
                }
            }
        }.accessibilityLabel(SpatialPassage.phrases[index].text)
    }
    private func line(_ points: [CGPoint], color: Color, width: CGFloat, in c: GraphicsContext) {
        var p = Path(); p.addLines(points)
        c.stroke(p, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
    }
    private func drawScene(_ index: Int, t: Double, in c: GraphicsContext) {
        switch index {
        case 0: city(t, in: c)
        case 1: heart(t, in: c)
        case 2: music(t, in: c)
        case 3: home(t, in: c)
        default: dawn(t, in: c)
        }
    }
    private func city(_ t: Double, in c: GraphicsContext) {
        var city = c
        city.clip(to: Path(CGRect(x: -430, y: -185, width: 860, height: 365)))
        // Two different speeds create a travelling view rather than a moving icon.
        for layer in 0..<2 {
            for i in -2..<12 {
                let speed = layer == 0 ? 22.0 : 65.0
                let x = Double(i) * 102 - 430 - t * speed
                let height = Double(75 + ((i + 20) * 37 % 135))
                let base = layer == 0 ? 65.0 : 132.0
                let rect = CGRect(x: x, y: base - height, width: 79, height: height)
                city.fill(Path(roundedRect: rect, cornerRadius: 3), with: .color(layer == 0 ? dim.opacity(0.5) : dim))
                if layer == 1 {
                    for row in 0..<Int(height / 25) {
                        for col in 0..<3 where (row + col + i + 30) % 3 != 0 {
                            city.fill(Path(CGRect(x: x + 13 + Double(col) * 20, y: base - height + 14 + Double(row) * 24, width: 7, height: 10)), with: .color(ink.opacity(0.65)))
                        }
                    }
                }
            }
        }
        // A coral car is the subject, and remains stationary relative to the viewer.
        var car = Path()
        car.move(to: CGPoint(x: -108, y: 135)); car.addLine(to: CGPoint(x: -80, y: 100))
        car.addQuadCurve(to: CGPoint(x: 45, y: 100), control: CGPoint(x: -10, y: 80))
        car.addLine(to: CGPoint(x: 83, y: 134)); car.addLine(to: CGPoint(x: 123, y: 143))
        car.addQuadCurve(to: CGPoint(x: 126, y: 174), control: CGPoint(x: 140, y: 160))
        car.addLine(to: CGPoint(x: -126, y: 174)); car.addLine(to: CGPoint(x: -126, y: 148)); car.closeSubpath()
        c.fill(car, with: .color(accent))
        for x in [-78.0, 80.0] {
            c.fill(Path(ellipseIn: CGRect(x: x - 20, y: 155, width: 40, height: 40)), with: .color(ink))
            c.fill(Path(ellipseIn: CGRect(x: x - 9, y: 166, width: 18, height: 18)), with: .color(dim))
        }
        line([CGPoint(x: -65, y: 126), CGPoint(x: -46, y: 105), CGPoint(x: 32, y: 105), CGPoint(x: 58, y: 126)], color: dim, width: 9, in: c)
    }
    private func heart(_ t: Double, in c: GraphicsContext) {
        // Two recognisable halves open on “wide”, revealing a luminous inner heart.
        let opening = ease((t - 1.4) / 0.8)
        let pulse = still ? 1 : 1 + 0.035 * sin(t * .pi * 3)
        for side in [-1.0, 1.0] {
            var half = c
            half.scaleBy(x: side * pulse, y: pulse)
            half.translateBy(x: opening * 62, y: -opening * 8)
            half.rotate(by: .degrees(opening * 12))
            var p = Path()
            p.move(to: CGPoint(x: 0, y: 135))
            p.addCurve(to: CGPoint(x: 0, y: -105), control1: CGPoint(x: 330, y: -60), control2: CGPoint(x: 140, y: -250))
            p.closeSubpath()
            half.fill(p, with: .color(accent))
        }
        if opening > 0 {
            var inner = c; inner.opacity = opening
            for i in 0..<7 {
                let y = -70.0 + Double(i) * 28
                let w = 12 + 21 * sin(Double(i) / 7 * .pi)
                line([CGPoint(x: -w, y: y), CGPoint(x: w, y: y)], color: ink, width: 4, in: inner)
            }
        }
    }
    private func music(_ t: Double, in c: GraphicsContext) {
        let rise = ease((t - 0.75) / 1.1)
        // Expanding sound contours originate from a recognisable speaker cone.
        for side in [-1.0, 1.0] {
            for i in 0..<4 {
                let phase = (t * 0.65 + Double(i) / 4).truncatingRemainder(dividingBy: 1)
                let x = 130 + phase * 230
                var arc = Path()
                arc.move(to: CGPoint(x: side * x, y: -70 - phase * 65))
                arc.addQuadCurve(to: CGPoint(x: side * x, y: 70 + phase * 65), control: CGPoint(x: side * (x + 65), y: 0))
                c.stroke(arc, with: .color(accent.opacity((1 - phase) * 0.85)), style: StrokeStyle(lineWidth: 5 + rise * 4, lineCap: .round))
            }
        }
        c.fill(Path(roundedRect: CGRect(x: -105, y: -165, width: 210, height: 330), cornerRadius: 24), with: .color(ink))
        for (y, radius) in [(-90.0, 26.0), (50.0, 72.0)] {
            c.fill(Path(ellipseIn: CGRect(x: -radius, y: y - radius, width: radius * 2, height: radius * 2)), with: .color(dim))
            let r = radius * (0.45 + (still ? 0 : 0.06 * sin(t * 15)))
            c.fill(Path(ellipseIn: CGRect(x: -r, y: y - r, width: r * 2, height: r * 2)), with: .color(accent))
        }
    }
    private func home(_ t: Double, in c: GraphicsContext) {
        c.fill(Path(ellipseIn: CGRect(x: 205, y: -166, width: 62, height: 62)), with: .color(ink))
        for i in 0..<18 {
            let x = Double((i * 139) % 790) - 395
            let y = Double((i * 67) % 155) - 180
            c.fill(Path(ellipseIn: CGRect(x: x, y: y, width: 3, height: 3)), with: .color(ink.opacity(0.45)))
        }
        line([CGPoint(x: -235, y: 185), CGPoint(x: -35, y: -15)], color: dim, width: 3, in: c)
        line([CGPoint(x: 235, y: 185), CGPoint(x: 35, y: -15)], color: dim, width: 3, in: c)
        for i in 0..<6 {
            let phase = (Double(i) / 6 + t * 0.32).truncatingRemainder(dividingBy: 1)
            let y = -5 + phase * phase * 190
            line([CGPoint(x: 0, y: y), CGPoint(x: 0, y: y + 4 + phase * 23)], color: ink.opacity(0.25 + phase * 0.5), width: 2 + phase * 5, in: c)
        }
        var house = Path()
        house.addLines([CGPoint(x: -68, y: -32), CGPoint(x: -68, y: -98), CGPoint(x: 0, y: -155), CGPoint(x: 68, y: -98), CGPoint(x: 68, y: -32)])
        house.closeSubpath()
        c.fill(house, with: .color(accent))
        let arrival = ease((t - 1.7) / 0.65)
        c.fill(Path(CGRect(x: -14, y: -79, width: 28, height: 47)), with: .color(ink.opacity(0.5 + 0.5 * arrival)))
        var light = Path(); light.addLines([CGPoint(x: -14, y: -32), CGPoint(x: 14, y: -32), CGPoint(x: 92, y: 160), CGPoint(x: -92, y: 160)]); light.closeSubpath()
        c.fill(light, with: .color(ink.opacity(arrival * 0.08)))
    }
    private func dawn(_ t: Double, in c: GraphicsContext) {
        let rise = ease(t / 2.4)
        var sky = c
        sky.clip(to: Path(CGRect(x: -420, y: -210, width: 840, height: 270)))
        let y = 70 - rise * 160
        sky.fill(Path(ellipseIn: CGRect(x: -100, y: y - 100, width: 200, height: 200)), with: .color(accent))
        for i in 0..<9 {
            let a = Double(i) / 8 * .pi
            let length = 125 + 10 * sin(t * 2 + a)
            line([CGPoint(x: cos(a) * length, y: y - sin(a) * length), CGPoint(x: cos(a) * (length + 22), y: y - sin(a) * (length + 22))], color: ink.opacity(0.7), width: 3, in: sky)
        }
        for i in 0..<5 {
            var p = Path()
            let y = 65 + Double(i) * 24
            p.move(to: CGPoint(x: -380, y: y))
            p.addCurve(to: CGPoint(x: 380, y: y), control1: CGPoint(x: -120, y: y - 24 * sin(t + Double(i))), control2: CGPoint(x: 120, y: y + 24 * sin(t + Double(i))))
            c.stroke(p, with: .color(dim), style: StrokeStyle(lineWidth: 3, lineCap: .round))
        }
    }
}
