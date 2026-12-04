import SwiftUI
import AppKit
import CoreText

/// A new compositional direction: the lyric is the canvas. This authored
/// sequence is an art-direction test, not production semantic matching.
struct LetterScene: View {
    let time: Double
    var still = false
    var monochrome = false
    var fast = false
    struct Cue {
        let family: Int
        let start: Double
        let duration: Double
        let setup: [String]
        let heroOnset: Double
        let onsets: [Double]
        var end: Double { start + duration }
    }
    static let fastCues: [Cue] = {
        let entries: [(Int, Double, String)] = [
            (0, 1.35, "we drive through the"),
            (1, 1.0, "leave the door"),
            (2, 1.4, "let the sound move in"),
            (0, 2.8, "we keep driving past the lights and through the empty"),
            (1, 1.0, "keep your door"),
            (2, 2.4, "all the voices in the room are moving now in")
        ]
        var start = 0.0
        return entries.map { family, duration, line in
            let words = line.split(separator: " ").map(String.init)
            let interval = duration / Double(words.count + 1)
            let cue = Cue(family: family, start: start, duration: duration, setup: words,
                          heroOnset: interval * Double(words.count),
                          onsets: words.indices.map { Double($0) * interval })
            start += duration
            return cue
        }
    }()
    private var cue: Cue {
        if fast { return Self.fastCues.last(where: { $0.start <= time }) ?? Self.fastCues[0] }
        let family = time < 5 ? 0 : time < 10 ? 1 : 2
        return Cue(family: family, start: Double(family) * 5, duration: 5,
                   setup: [["we", "drive", "through", "the"], ["leave", "the", "door"], ["let", "the", "sound", "move", "in"]][family],
                   heroOnset: 2.4,
                   onsets: [[0, 0.45, 1.0, 1.7], [0, 0.75, 1.4], [0, 0.4, 0.85, 1.5, 1.95]][family])
    }
    private let ground = Color(red: 0.035, green: 0.055, blue: 0.075)
    private let paper = Color(red: 0.94, green: 0.93, blue: 0.86)
    private var accent: Color { monochrome ? paper : Color(red: 0.82, green: 0.96, blue: 0.32) }
    private var phase: Int { cue.family }
    private var age: Double { max(0, time - cue.start) }
    private var action: Double {
        // A short sung word gets a composed still pose, never a rushed animation.
        let runway = cue.duration - cue.heroOnset
        if still || runway < 0.35 { return 0.72 }
        return Self.ease((age - cue.heroOnset) / min(1.8, runway * 0.8))
    }
    private static func ease(_ t: Double) -> Double {
        let x = min(1, max(0, t)); return x * x * (3 - 2 * x)
    }
    var body: some View {
        GeometryReader { proxy in
            Canvas { context, size in
                context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(ground))
                let scale = min(size.width / 1200, size.height / 675)
                context.translateBy(x: (size.width - 1200 * scale) / 2, y: (size.height - 675 * scale) / 2)
                context.scaleBy(x: scale, y: scale)
                if !still && cue.duration >= 2 { context.translateBy(x: 0, y: 8 * (1 - Self.ease(age / 0.2))) }
                let setup = cue.setup
                let fontSize: CGFloat = setup.count > 6 ? 52 : 64
                let gap: CGFloat = setup.count > 6 ? 14 : 18
                let measures = setup.map { word in
                    context.resolve(Text(word).font(.system(size: fontSize, weight: .medium)).tracking(-2))
                        .measure(in: CGSize(width: 2000, height: 100)).width
                }
                let total = measures.reduce(0, +) + CGFloat(max(0, setup.count - 1)) * gap
                var split = setup.count
                if total > 900 && setup.count > 2 {
                    let dependent: Set<String> = ["the", "a", "our", "your", "in", "through", "to"]
                    split = (1..<setup.count).min { a, b in
                        func cost(_ cut: Int) -> CGFloat {
                            let first = measures[..<cut].reduce(0, +) + CGFloat(cut - 1) * gap
                            let second = measures[cut...].reduce(0, +) + CGFloat(setup.count - cut - 1) * gap
                            return abs(first - second) + max(0, max(first, second) - 1028) * 10
                                + (dependent.contains(setup[cut - 1]) ? 170 : 0)
                        }
                        return cost(a) < cost(b)
                    } ?? setup.count
                }
                var x: CGFloat = 86
                var row = 0
                for (index, word) in setup.enumerated() {
                    let end = index + 1 < setup.count ? cue.onsets[index + 1] : cue.heroOnset
                    let active = age >= cue.onsets[index] && age < end
                    let label = Text(word).font(.system(size: fontSize, weight: .medium)).tracking(-2)
                        .foregroundColor(active ? accent : paper.opacity(0.78))
                    let resolved = context.resolve(label)
                    let width = resolved.measure(in: CGSize(width: 1200, height: 100)).width
                    if index == split { x = 86; row = 1 }
                    context.draw(resolved, at: CGPoint(x: x, y: 153 + CGFloat(row) * 64), anchor: .leading)
                    x += width + gap
                }
                let hero = ["CITY", "OPEN", "WAVES"][phase]
                let path = Self.glyphs(hero)
                let bounds = path.boundingBoxOfPath
                let fit = min(1028 / bounds.width, (row > 0 ? 235 : 270) / bounds.height)
                var letters = context
                letters.translateBy(x: 86, y: row > 0 ? 295 : 259)
                letters.scaleBy(x: fit, y: fit)
                letters.translateBy(x: -bounds.minX, y: -bounds.minY)
                let face = Path(path)
                letters.fill(face, with: .color(paper.opacity(0.64 + 0.36 * Self.ease((age - cue.heroOnset) / 0.06))))
                switch phase {
                case 0: city(in: letters, face: face, bounds: bounds)
                case 1: doorway(in: letters, bounds: bounds)
                default: waves(in: letters, face: face, bounds: bounds)
                }
                // Keep the original glyph silhouette identifiable even where
                // the internal image crosses a stem or bowl.
                if phase == 0 { letters.stroke(face, with: .color(paper.opacity(0.8)), lineWidth: 0.7 / fit) }
            }
        }
        .accessibilityLabel((cue.setup + [["city", "open", "waves"][phase]]).joined(separator: " "))
    }

    private func city(in context: GraphicsContext, face: Path, bounds: CGRect) {
        var ink = context
        ink.clip(to: face)
        let floor = bounds.maxY
        // A continuous architectural drawing crosses the letters, so the word
        // becomes a skyline rather than receiving an adjacent building icon.
        let heights: [CGFloat] = [0.24, 0.48, 0.32, 0.62, 0.38, 0.54, 0.28, 0.42, 0.66, 0.35, 0.5, 0.3]
        let bay = bounds.width / CGFloat(heights.count)
        for (i, height) in heights.enumerated() {
            let x = bounds.minX + CGFloat(i) * bay
            let y = floor - bounds.height * height
            let building = CGRect(x: x, y: y, width: bay * 0.82, height: floor - y)
            ink.fill(Path(building), with: .color(ground))
            for row in 0..<5 {
                for column in 0..<2 {
                    let window = CGRect(x: x + 9 + CGFloat(column) * bay * 0.30,
                                        y: y + 12 + CGFloat(row) * 22, width: 5, height: 9)
                    if window.maxY < floor - 8 {
                        let lit = Double((i * 3 + row + column) % 9) / 9 < action
                        ink.fill(Path(window), with: .color(lit ? accent : paper.opacity(0.3)))
                    }
                }
            }
        }
    }

    private func doorway(in context: GraphicsContext, bounds: CGRect) {
        // The opening lives inside the O's counter. Its upright outer contour
        // and the rest of the word retain their original shapes.
        var portal = context
        portal.clip(to: Path(Self.glyphs("O")), options: .inverse)
        let o = Self.glyphs("O").boundingBoxOfPath
        let rect = CGRect(x: o.midX - o.width * 0.19, y: o.minY + o.height * 0.20,
                          width: o.width * 0.38, height: o.height * 0.62)
        var opening = Path()
        opening.move(to: CGPoint(x: rect.minX, y: rect.minY))
        opening.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + rect.height * 0.14 * action))
        opening.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - rect.height * 0.1 * action))
        opening.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        opening.closeSubpath()
        portal.fill(opening, with: .color(accent.opacity(0.2 + 0.8 * action)))
        let leafWidth = rect.width * (1 - action * 0.86)
        var leaf = Path()
        leaf.move(to: CGPoint(x: rect.minX, y: rect.minY))
        leaf.addLine(to: CGPoint(x: rect.minX + leafWidth, y: rect.minY - 12 * action))
        leaf.addLine(to: CGPoint(x: rect.minX + leafWidth, y: rect.maxY + 12 * action))
        leaf.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        leaf.closeSubpath()
        portal.fill(leaf, with: .color(ground))
        portal.stroke(leaf, with: .color(paper.opacity(0.55)), lineWidth: 1.4)
    }

    private func waves(in context: GraphicsContext, face: Path, bounds: CGRect) {
        var ink = context
        ink.clip(to: face)
        let shift = action * 90
        for row in 0..<5 {
            var wave = Path()
            for step in 0...180 {
                let x = bounds.minX + bounds.width * CGFloat(step) / 180
                let y = bounds.minY + bounds.height * 0.48 + CGFloat(row) * 24 + sin((x - shift) / 65 + Double(row) * 0.3) * 17
                if step == 0 { wave.move(to: CGPoint(x: x, y: y)) }
                else { wave.addLine(to: CGPoint(x: x, y: y)) }
            }
            ink.stroke(wave, with: .color(ground), style: StrokeStyle(lineWidth: 10, lineCap: .round))
            if row == 0 {
                var edge = ink
                edge.translateBy(x: 0, y: -7)
                edge.stroke(wave, with: .color(accent), style: StrokeStyle(lineWidth: 4, lineCap: .round))
            }
        }
    }

    private static func glyphs(_ text: String) -> CGPath {
        let font = NSFont.systemFont(ofSize: 350, weight: .black)
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [.font: font, .kern: -6]))
        let path = CGMutablePath()
        for run in CTLineGetGlyphRuns(line) as! [CTRun] {
            let count = CTRunGetGlyphCount(run)
            var glyphs = [CGGlyph](repeating: 0, count: count)
            var positions = [CGPoint](repeating: .zero, count: count)
            CTRunGetGlyphs(run, CFRange(location: 0, length: count), &glyphs)
            CTRunGetPositions(run, CFRange(location: 0, length: count), &positions)
            for i in 0..<count {
                if let glyph = CTFontCreatePathForGlyph(font, glyphs[i], nil) {
                    path.addPath(glyph, transform: CGAffineTransform(a: 1, b: 0, c: 0, d: -1, tx: positions[i].x, ty: 0))
                }
            }
        }
        return path
    }
}
