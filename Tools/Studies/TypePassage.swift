import SwiftUI
import AppKit
import CoreText

/// Data-driven typographic study. Absolute word onsets make seeks and pauses
/// deterministic; there are no view-local animation timers.
struct TypePassage: View {
    struct Word {
        let text: String
        let onset: Double
        var symbol: String? = nil
    }
    enum Treatment: String, CaseIterable { case original, graphic, depth, luminous }
    var treatment: Treatment = .original
    let time: Double
    var still = false
    var words = Self.sample
    static let sample: [Word] = [
        .init(text: "we", onset: 0), .init(text: "drive", onset: 0.42, symbol: "car.side.fill"),
        .init(text: "through", onset: 0.94), .init(text: "the", onset: 1.32),
        .init(text: "city", onset: 1.62, symbol: "building.2.fill"),
        .init(text: "with", onset: 2.35), .init(text: "our", onset: 2.68),
        .init(text: "hearts", onset: 3.05, symbol: "heart.fill"),
        .init(text: "wide", onset: 3.7), .init(text: "open", onset: 4.15),
        .init(text: "turn", onset: 4.95, symbol: "arrow.turn.up.right"),
        .init(text: "the", onset: 5.4), .init(text: "music", onset: 5.7, symbol: "music.note"),
        .init(text: "up", onset: 6.35), .init(text: "let", onset: 7.05),
        .init(text: "the", onset: 7.4), .init(text: "night", onset: 7.75, symbol: "moon.stars.fill"),
        .init(text: "take", onset: 8.5), .init(text: "us", onset: 8.9),
        .init(text: "home", onset: 9.35, symbol: "house.fill"),
        .init(text: "we", onset: 10.3), .init(text: "begin", onset: 10.8),
        .init(text: "again", onset: 11.4, symbol: "arrow.trianglehead.clockwise")
    ]
    static func focus(at time: Double, words: [Word]) -> Int {
        words.lastIndex(where: { $0.onset <= time }) ?? 0
    }
    var body: some View {
        GeometryReader { proxy in
            Canvas { context, size in
                context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(red: 0.018, green: 0.016, blue: 0.024)))
                guard !words.isEmpty else { return }
                let fit = min(size.width / 1200, size.height / 675)
                context.translateBy(x: size.width / 2, y: size.height / 2)
                context.scaleBy(x: fit, y: fit)
                let index = Self.focus(at: time, words: words)
                let duration = index + 1 < words.count ? words[index + 1].onset - words[index].onset : 1
                let t = max(0, min(1, (time - words[index].onset) / min(0.22, duration * 0.48)))
                let ease = 1 - pow(1 - t, 4)
                let position = still || index == 0 ? Double(index) : Double(index - 1) + ease
                for i in max(0, index - 2)...min(words.count - 1, index + 1) {
                    draw(words[i], distance: Double(i) - position, active: i == index,
                         progress: t, in: context)
                }
            }
        }
        .accessibilityLabel(words.map(\.text).joined(separator: " "))
    }

    private func draw(_ word: Word, distance: Double, active: Bool, progress: Double, in context: GraphicsContext) {
        let magnitude = abs(distance)
        let depth = max(0.47, 1 - 0.27 * magnitude)
        let edge = max(0, min(1, (1.75 - magnitude) / 0.5))
        let opacity = active ? 1 : max(0, 1 - magnitude * 0.30) * edge
        guard opacity > 0.01 else { return }
        let cream = treatment == .luminous ? Color(red: 0.86, green: 0.96, blue: 1) : Color(red: 0.98, green: 0.96, blue: 0.91)
        let coral: Color = switch treatment {
        case .original, .depth: Color(red: 1, green: 0.29, blue: 0.22)
        case .graphic: Color(red: 0.22, green: 0.32, blue: 1)
        case .luminous: Color(red: 0.34, green: 0.76, blue: 0.94)
        }
        var layer = context
        layer.translateBy(x: 0, y: distance * 132)
        layer.scaleBy(x: depth, y: depth * (still ? 1 : 1 - min(0.12, magnitude * 0.07)))
        if !still && treatment == .original { layer.rotate(by: .degrees(distance * -2.5)) }
        layer.opacity = opacity
        let text = Text(word.text).font(.system(size: 112, weight: .semibold)).tracking(-4)
        var resolved = layer.resolve(text)
        resolved.shading = .color(active ? cream : (treatment == .original ? coral : cream.opacity(0.76)))
        let measured = resolved.measure(in: CGSize(width: 2000, height: 200))
        let symbolSide: CGFloat = word.symbol == nil ? 0 : 76
        let gap: CGFloat = word.symbol == nil ? 0 : 26
        let total = measured.width + gap + symbolSide
        let fit = min(1, 740 / total)
        layer.scaleBy(x: fit, y: fit)
        let left = -total / 2
        func face(in layer: GraphicsContext) {
        if active {
            let plate = CGRect(x: left - 9, y: -56, width: measured.width + 18, height: 112)
            let flatOutline = Path(roundedRect: plate, cornerRadius: treatment == .graphic ? 2 : 5)
            let outline = treatment == .depth ? Self.curved(flatOutline.cgPath) : flatOutline
            if treatment == .luminous {
                var glow = layer
                glow.opacity = 0.30
                glow.addFilter(.blur(radius: 15))
                glow.draw(resolved, at: CGPoint(x: left, y: -3), anchor: .leading)
                layer.fill(outline, with: .color(coral.opacity(0.055)))
                layer.stroke(outline, with: .linearGradient(Gradient(colors: [coral.opacity(0.5), coral.opacity(0.06)]), startPoint: CGPoint(x: 0, y: -56), endPoint: CGPoint(x: 0, y: 56)), lineWidth: 0.8)
            } else if treatment == .depth {
                layer.fill(outline, with: .linearGradient(Gradient(colors: [Color(red: 1, green: 0.39, blue: 0.28), coral, Color(red: 0.67, green: 0.12, blue: 0.14)]), startPoint: CGPoint(x: 0, y: -56), endPoint: CGPoint(x: 0, y: 56)))
                layer.stroke(outline, with: .linearGradient(Gradient(colors: [cream.opacity(0.65), coral.opacity(0)]), startPoint: CGPoint(x: 0, y: -56), endPoint: CGPoint(x: 0, y: 24)), lineWidth: 1)
            } else {
                layer.fill(outline, with: .color(coral))
            }
        }
        if treatment == .depth {
            layer.fill(Self.lettering(word.text, left: left), with: .color(active ? cream : cream.opacity(0.76)))
        } else {
            layer.draw(resolved, at: CGPoint(x: left, y: -3), anchor: .leading)
        }
        if let name = word.symbol {
            let symbol = layer.resolve(Image(systemName: name))
            var art = layer
            let symbolX = left + measured.width + gap + symbolSide / 2
            art.translateBy(x: symbolX, y: treatment == .depth ? 26 * pow(symbolX / 260, 2) : 0)
            if active && !still {
                // One restrained response at word arrival, not an idle loop.
                let accent = sin(.pi * progress)
                if name == "car.side.fill" { art.translateBy(x: accent * 10, y: 0) }
                if name == "heart.fill" { art.scaleBy(x: 1 + accent * 0.08, y: 1 + accent * 0.08) }
            }
            var tinted = symbol
            tinted.shading = treatment == .original || treatment == .graphic ? .color(coral) : .linearGradient(Gradient(colors: [cream, coral]), startPoint: CGPoint(x: 0, y: -38), endPoint: CGPoint(x: 0, y: 38))
            let native = tinted.size
            let ratio = min(symbolSide / native.width, symbolSide / native.height)
            art.draw(tinted, in: CGRect(x: -native.width * ratio / 2, y: -native.height * ratio / 2,
                                      width: native.width * ratio, height: native.height * ratio))
        }
        }
        face(in: layer)
    }

    private static func lettering(_ text: String, left: CGFloat) -> Path {
        let font = NSFont.systemFont(ofSize: 112, weight: .semibold)
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [.font: font, .kern: -4]))
        let outline = CGMutablePath()
        for run in CTLineGetGlyphRuns(line) as! [CTRun] {
            let count = CTRunGetGlyphCount(run)
            var glyphs = [CGGlyph](repeating: 0, count: count)
            var positions = [CGPoint](repeating: .zero, count: count)
            CTRunGetGlyphs(run, CFRange(location: 0, length: count), &glyphs)
            CTRunGetPositions(run, CFRange(location: 0, length: count), &positions)
            for i in 0..<count {
                if let glyph = CTFontCreatePathForGlyph(font, glyphs[i], nil) {
                    outline.addPath(glyph, transform: CGAffineTransform(a: 1, b: 0, c: 0, d: -1, tx: left + positions[i].x, ty: 39))
                }
            }
        }
        return curved(outline)
    }

    private static func curved(_ input: CGPath) -> Path {
        // Transform native vector contours rather than slicing a raster face.
        // Bézier handles follow the same surface, preserving smooth edges.
        let result = CGMutablePath()
        func point(_ p: CGPoint) -> CGPoint {
            CGPoint(x: p.x, y: p.y + 26 * pow(p.x / 260, 2))
        }
        var source = CGPoint.zero
        input.applyWithBlock { element in
            let e = element.pointee
            switch e.type {
            case .moveToPoint: result.move(to: point(e.points[0])); source = e.points[0]
            case .addLineToPoint:
                let end = e.points[0]
                let middle = point(CGPoint(x: (source.x + end.x) / 2, y: (source.y + end.y) / 2))
                let start = point(source), finish = point(end)
                result.addQuadCurve(to: finish, control: CGPoint(x: 2 * middle.x - (start.x + finish.x) / 2, y: 2 * middle.y - (start.y + finish.y) / 2))
                source = end
            case .addQuadCurveToPoint: result.addQuadCurve(to: point(e.points[1]), control: point(e.points[0])); source = e.points[1]
            case .addCurveToPoint: result.addCurve(to: point(e.points[2]), control1: point(e.points[0]), control2: point(e.points[1])); source = e.points[2]
            case .closeSubpath: result.closeSubpath()
            @unknown default: break
            }
        }
        return Path(result)
    }
}
