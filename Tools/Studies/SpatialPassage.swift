import SwiftUI

/// Whole phrases share a continuous camera path. Authored motion study only.
struct SpatialPassage: View {
    let time: Double
    var still = false
    struct Phrase {
        let text: String
        let start: Double
        let end: Double
        let split: Int
        let onsets: [Double]
    }
    static let phrases: [Phrase] = [
        .init(text: "we drive through the city", start: 0, end: 3.4, split: 2, onsets: [0, 0.45, 1.1, 1.6, 2.05]),
        .init(text: "with our hearts wide open", start: 3.4, end: 6.4, split: 3, onsets: [3.4, 3.75, 4.1, 4.8, 5.35]),
        .init(text: "turn the music up", start: 6.4, end: 8.9, split: 2, onsets: [6.4, 6.85, 7.2, 8.0]),
        .init(text: "let the night take us home", start: 8.9, end: 12.2, split: 3, onsets: [8.9, 9.2, 9.6, 10.3, 10.7, 11.15]),
        .init(text: "we begin again", start: 12.2, end: 15, split: 2, onsets: [12.2, 12.7, 13.45])
    ]
    private var index: Int { Self.phrases.lastIndex(where: { $0.start <= time }) ?? 0 }
    private func ease(_ x: Double) -> Double { 1 - pow(1 - min(1, max(0, x)), 4) }
    var body: some View {
        Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(red: 0.025, green: 0.035, blue: 0.052)))
            let scale = min(size.width / 1200, size.height / 675)
            context.translateBy(x: size.width / 2, y: size.height / 2)
            context.scaleBy(x: scale, y: scale)
            let current = Self.phrases[index]
            let age = max(0, time - current.start)
            let handoff = still || index == 0 ? 1 : ease(age / 0.65)
            let camera = Double(index) - 1 + handoff
            // Draw the farthest surface first. Nothing from an upcoming phrase
            // appears early; context consists only of already displayed words.
            if !still {
                for i in max(0, index - 2)..<index {
                    draw(Self.phrases[i], distance: Double(i) - camera, current: false,
                         age: time - Self.phrases[i].start, in: context)
                }
            }
            draw(current, distance: still ? 0 : Double(index) - camera, current: true, age: age, in: context)
        }
        .accessibilityLabel(Self.phrases[index].text)
    }

    private func draw(_ phrase: Phrase, distance: Double, current: Bool, age: Double, in context: GraphicsContext) {
        var plane = context
        let retreat = max(0, -distance)
        let arrival = max(0, distance)
        let progress = min(1, max(0, age / (phrase.end - phrase.start)))
        let drift = still ? 0 : progress * 42
        // A broad sideways move takes old phrases into a distant left plane.
        // The incoming phrase remains within the readable viewport throughout.
        let x = current ? arrival * 105 + 21 - drift : -340 * min(1, retreat) - 90 * max(0, retreat - 1)
        let y = current ? arrival * 120 : -154 * min(1, retreat) - 40 * max(0, retreat - 1)
        let depth = current ? 0.86 + 0.14 * (1 - arrival) : max(0.18, 1 - retreat * 0.64)
        plane.translateBy(x: x, y: y)
        plane.scaleBy(x: depth, y: depth)
        if !still {
            plane.rotate(by: .degrees(current ? arrival * -6 : -12 * min(1, retreat)))
        }
        plane.opacity = current ? 1 : max(0, 0.24 * (2 - retreat))
        let words = phrase.text.split(separator: " ").map(String.init)
        let active = phrase.onsets.lastIndex(where: { $0 <= time }) ?? 0
        let font: CGFloat = 110
        let texts = words.map { Text($0).font(.system(size: font, weight: .semibold)).tracking(-4) }
        let widths = texts.map { plane.resolve($0).measure(in: CGSize(width: 1800, height: 180)).width }
        let rows = [0..<phrase.split, phrase.split..<words.count]
        let gap: CGFloat = 25
        let rowWidths = rows.map { row in row.reduce(CGFloat.zero) { $0 + widths[$1] } + CGFloat(row.count - 1) * gap }
        let fit = min(1, 960 / max(1, rowWidths.max() ?? 1))
        plane.scaleBy(x: fit, y: fit)
        for (rowIndex, row) in rows.enumerated() {
            // Both rows share a left edge, preserving the phrase as a single
            // reading surface rather than independent centred word cards.
            var x: CGFloat = -(rowWidths.max() ?? 0) / 2
            let y: CGFloat = rowIndex == 0 ? -60 : 65
            for word in row {
                var face = plane
                let sung = current && word == active
                let next = word + 1 < words.count ? phrase.onsets[word + 1] : phrase.end
                let fraction = max(0, min(1, (time - phrase.onsets[word]) / max(0.1, next - phrase.onsets[word])))
                let lift = sung && !still ? sin(.pi * fraction) : 0
                face.translateBy(x: x + widths[word] / 2, y: y - lift * 7)
                face.scaleBy(x: 1 + lift * 0.025, y: 1 + lift * 0.025)
                var resolved = face.resolve(texts[word])
                let ink = Color(red: 0.94, green: 0.94, blue: 0.90)
                resolved.shading = .color(sung ? Color(red: 0.65, green: 0.89, blue: 0.96) : ink.opacity(current && word > active ? 0.64 : 0.92))
                face.draw(resolved, at: .zero, anchor: .center)
                x += widths[word] + gap
            }
        }
    }
}
