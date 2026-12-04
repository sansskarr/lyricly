import SwiftUI
import AppKit
import CoreText

/// Native glyph outlines as paths, so a scene can light, stroke and reflect lettering.
/// Every script keeps its shaped run; fallback fonts contribute their own glyphs.
@MainActor enum GlyphOutline {
    struct Shape { let path: Path; let width: CGFloat }
    private static var cache: [String: Shape] = [:]

    /// Baseline-left origin, y pointing down.
    static func shape(_ text: String, font: NSFont) -> Shape {
        // The system font reports one name for every weight and design, so the name alone would let one
        // style reuse another's letter shapes. Weight and design are part of what a shape is.
        let traits = font.fontDescriptor.object(forKey: .traits) as? [NSFontDescriptor.TraitKey: Any]
        let weight = (traits?[.weight] as? NSNumber)?.doubleValue ?? 0
        let width = (traits?[.width] as? NSNumber)?.doubleValue ?? 0
        let key = "\(font.fontName)|\(weight)|\(width)|\(font.fontDescriptor.symbolicTraits.rawValue)|\(font.pointSize)|\(text)"
        if let hit = cache[key] { return hit }
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [.font: font]))
        let outline = CGMutablePath()
        for run in (CTLineGetGlyphRuns(line) as? [CTRun]) ?? [] {
            let attributes = CTRunGetAttributes(run) as NSDictionary
            guard let value = attributes[kCTFontAttributeName as String] else { continue }
            let runFont = value as! CTFont
            let count = CTRunGetGlyphCount(run)
            var glyphs = [CGGlyph](repeating: 0, count: count)
            var positions = [CGPoint](repeating: .zero, count: count)
            CTRunGetGlyphs(run, CFRange(location: 0, length: count), &glyphs)
            CTRunGetPositions(run, CFRange(location: 0, length: count), &positions)
            for index in 0..<count {
                var transform = CGAffineTransform(translationX: positions[index].x, y: positions[index].y)
                if let glyph = CTFontCreatePathForGlyph(runFont, glyphs[index], &transform) { outline.addPath(glyph) }
            }
        }
        var flip = CGAffineTransform(scaleX: 1, y: -1)
        let shape = Shape(path: Path(outline.copy(using: &flip) ?? outline),
                          width: CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil)))
        if cache.count > 400 { cache.removeAll(keepingCapacity: true) }
        cache[key] = shape
        return shape
    }
}

/// How a tube strikes: a few uneven catches, then a steady burn with a faint hum.
enum NeonIgnition {
    static func light(since: Double, index: Int, still: Bool) -> Double {
        guard since.isFinite, since >= 0 else { return 0 }
        if still { return 1 }
        switch since {
        case ..<0.045: return 0.95
        case ..<0.085: return 0.12
        case ..<0.135: return 0.85
        case ..<0.185: return 0.28
        case ..<0.24: return 0.9
        default: return 0.955 + 0.045 * sin(since * 47 + Double(index) * 1.7)
        }
    }
}

/// The lyric as a neon sign: unlit glass waits on the wall, and each word strikes as it is sung.
struct NeonScene: View {
    let current: String
    let activeWord: Int
    let wordPosition: Double
    var wordBoundaries: [Double]? = nil
    var playbackTime: Double? = nil
    var palette: StudioPalette = .album
    var typography: StudioTypography = .rounded
    var settings: StudioSettings = StudioSettings()
    var motionAmount: Double = 1
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    private var still: Bool { systemReduceMotion || motionAmount == 0 }

    private struct Placed { let path: Path; let hero: Bool; let index: Int }

    var body: some View {
        GeometryReader { geometry in
            let scale = min(geometry.size.width / 1200, geometry.size.height / 675)
            Canvas { context, size in
                wall(context, size: size)
                var stage = context
                stage.translateBy(x: size.width / 2 - 600 * scale, y: size.height / 2 - 337.5 * scale)
                stage.scaleBy(x: scale, y: scale)
                sign(stage)
                street(context, size: size)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(current)
    }

    // MARK: Palette

    private func hue(_ color: Color, turn degrees: Double, saturation boost: Double = 1.15) -> Color {
        let base = NSColor(color).usingColorSpace(.deviceRGB) ?? .systemPink
        var h: CGFloat = 0, s: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        base.getHue(&h, saturation: &s, brightness: &b, alpha: &a)
        let turned = (h + degrees / 360).truncatingRemainder(dividingBy: 1)
        // Low-colour palettes stay low-colour; neon never invents a hue the palette lacks.
        return Color(hue: turned < 0 ? turned + 1 : turned, saturation: min(1, s * boost), brightness: min(1, max(b, 0.92)))
    }
    private var gas: Color { hue(palette.accent, turn: 0) }
    private var secondGas: Color { hue(palette.accent, turn: 172) }

    // MARK: Wall and floor

    private func wall(_ c: GraphicsContext, size: CGSize) {
        let shadow = NSColor(palette.shadow).usingColorSpace(.deviceRGB) ?? .black
        let base = Color(nsColor: shadow.blended(withFraction: 0.72, of: .black) ?? .black)
        c.fill(Path(CGRect(origin: .zero, size: size)), with: .color(base))
        // Painted brick, almost lost in the dark until the tubes light it.
        let scale = min(size.width / 1200, size.height / 675)
        let brick = CGSize(width: 92 * scale, height: 31 * scale), mortar = 4 * scale
        let floorY = size.height / 2 + 232 * scale
        var row = 0
        var y: CGFloat = -brick.height / 2
        while y < floorY {
            var x: CGFloat = row.isMultiple(of: 2) ? -brick.width / 2 : 0
            var column = 0
            while x < size.width {
                let seed = UInt64(truncatingIfNeeded: row &* 7919 &+ column &* 104_729)
                let tone = 0.030 + Double((seed &* 2_654_435_761) % 1000) / 1000 * 0.030
                c.fill(Path(roundedRect: CGRect(x: x, y: y, width: brick.width - mortar, height: brick.height - mortar), cornerRadius: 2 * scale),
                       with: .color(.white.opacity(tone)))
                x += brick.width
                column += 1
            }
            y += brick.height
            row += 1
        }
        // A wet, dark floor that will carry the reflection.
        let floor = CGRect(x: 0, y: floorY, width: size.width, height: size.height - floorY)
        c.fill(Path(floor), with: .linearGradient(Gradient(colors: [.black.opacity(0.78), .black.opacity(0.94)]),
                                                  startPoint: CGPoint(x: 0, y: floorY), endPoint: CGPoint(x: 0, y: size.height)))
        c.fill(Path(CGRect(x: 0, y: floorY, width: size.width, height: 1.5 * scale)), with: .color(.white.opacity(0.10)))
        // The room falls away at the edges.
        c.fill(Path(CGRect(origin: .zero, size: size)), with: .radialGradient(
            Gradient(colors: [.clear, .black.opacity(0.62)]), center: CGPoint(x: size.width / 2, y: size.height * 0.42),
            startRadius: min(size.width, size.height) * 0.35, endRadius: max(size.width, size.height) * 0.72))
    }

    /// The street the sign hangs over. Now and then a car goes by and its headlights cross the wall; the
    /// wet ground is never quite still. Neither is hurried, and neither is a flash: a car takes three
    /// seconds to pass and adds a few per cent of light.
    private func street(_ c: GraphicsContext, size: CGSize) {
        guard !still else { return }
        let seconds = playbackTime ?? wordPosition * 0.45
        let scale = min(size.width / 1200, size.height / 675)
        let floorY = size.height / 2 + 232 * scale
        // A car, every seventeen seconds, alternately from the left and from the right.
        let lap = seconds / 17
        let passing = (lap - floor(lap)) / 0.19
        if passing < 1 {
            let fromLeft = Int(floor(lap)).isMultiple(of: 2)
            let along = fromLeft ? passing : 1 - passing
            let x = size.width * (-0.45 + 1.9 * along)
            let width = size.width * 0.42
            let strength = sin(.pi * passing)
            var beam = c
            beam.blendMode = .plusLighter
            var wall = Path()
            wall.addLines([CGPoint(x: x - width, y: 0), CGPoint(x: x, y: 0), CGPoint(x: x + width * 0.3, y: floorY), CGPoint(x: x - width * 0.7, y: floorY)])
            wall.closeSubpath()
            beam.fill(wall, with: .linearGradient(
                Gradient(colors: [.white.opacity(0), Color(red: 1, green: 0.93, blue: 0.80).opacity(0.075 * strength), .white.opacity(0)]),
                startPoint: CGPoint(x: x - width, y: 0), endPoint: CGPoint(x: x + width * 0.3, y: 0)))
            beam.fill(Path(CGRect(x: x - width * 0.7, y: floorY, width: width, height: size.height - floorY)), with: .linearGradient(
                Gradient(colors: [.white.opacity(0), Color(red: 1, green: 0.93, blue: 0.80).opacity(0.10 * strength), .white.opacity(0)]),
                startPoint: CGPoint(x: x - width * 0.7, y: 0), endPoint: CGPoint(x: x + width * 0.3, y: 0)))
        }
        // Standing water: thin dark ripples drifting across the reflection.
        var water = c
        water.clip(to: Path(CGRect(x: 0, y: floorY + 2, width: size.width, height: size.height - floorY)))
        for ripple in 0..<14 {
            let depth = StyleKit.hash(ripple, 411)
            let y = floorY + 6 * scale + depth * (size.height - floorY - 8 * scale)
            let length = size.width * (0.10 + 0.22 * StyleKit.hash(ripple, 412))
            let speed = (0.010 + 0.016 * StyleKit.hash(ripple, 413)) * (ripple.isMultiple(of: 2) ? 1 : -1)
            var x = (StyleKit.hash(ripple, 414) + seconds * speed).truncatingRemainder(dividingBy: 1.3)
            if x < 0 { x += 1.3 }
            let left = (x - 0.15) * size.width
            water.fill(Path(CGRect(x: left, y: y, width: length, height: (1.2 + depth * 1.6) * scale)), with: .linearGradient(
                Gradient(colors: [.black.opacity(0), .black.opacity(0.50), .black.opacity(0)]),
                startPoint: CGPoint(x: left, y: 0), endPoint: CGPoint(x: left + length, y: 0)))
        }
    }

    // MARK: Sign

    private func font(_ size: CGFloat) -> NSFont {
        // Tubes are bent from one continuous stroke: rounded by default, or the listener's chosen face.
        StyleKit.roomFace(typography, size: size, weight: .semibold, natural: .rounded)
    }

    private func since(_ index: Int) -> Double {
        if let time = playbackTime, time.isFinite, let bounds = wordBoundaries,
           bounds.indices.contains(index), bounds[index].isFinite { return time - bounds[index] }
        guard wordPosition.isFinite else { return -1 }
        return (wordPosition - Double(index)) * 0.45
    }

    private func layout() -> (words: [Placed], bounds: CGRect) {
        let words = current.split(whereSeparator: \.isWhitespace).map { settings.letterCase.apply(String($0)) }
        guard !words.isEmpty else { return ([], .zero) }
        let hero = words.count > 2 ? KineticPhrase.emphasis(words) : -1
        var size: CGFloat = 132 * settings.normalized.textScale
        var rows: [[Int]] = []
        var shapes: [GlyphOutline.Shape] = []
        for _ in 0..<6 {
            let face = font(size)
            shapes = words.map { GlyphOutline.shape($0, font: face) }
            rows = [[]]
            var width: CGFloat = 0
            let gap = size * 0.30
            for index in words.indices {
                let proposed = rows[rows.count - 1].isEmpty ? shapes[index].width : width + gap + shapes[index].width
                if proposed > 1010, !rows[rows.count - 1].isEmpty { rows.append([]); width = shapes[index].width }
                else { width = proposed }
                rows[rows.count - 1].append(index)
            }
            let widest = rows.map { row in row.reduce(CGFloat.zero) { $0 + shapes[$1].width } + CGFloat(row.count - 1) * gap }.max() ?? 0
            if rows.count <= 3, widest <= 1040, CGFloat(rows.count) * size * 1.14 <= 400 { break }
            size *= 0.86
        }
        let gap = size * 0.30, leading = size * 1.14
        let top = 292 - CGFloat(rows.count) * leading / 2
        var placed: [Placed] = []
        var box = CGRect.null
        for (rowIndex, row) in rows.enumerated() {
            let width = row.reduce(CGFloat.zero) { $0 + shapes[$1].width } + CGFloat(row.count - 1) * gap
            var x = 600 - width / 2
            let baseline = top + CGFloat(rowIndex) * leading + size * 0.86
            for index in row {
                let path = shapes[index].path.offsetBy(dx: x, dy: baseline)
                placed.append(Placed(path: path, hero: index == hero, index: index))
                box = box.union(CGRect(x: x, y: baseline - size * 0.86, width: shapes[index].width, height: leading))
                x += shapes[index].width + gap
            }
        }
        return (placed, box)
    }

    private func sign(_ c: GraphicsContext) {
        let (words, box) = layout()
        guard !words.isEmpty else { return }
        let floorY: CGFloat = 569.5
        // The tubes stand a few centimetres off the brick, so each throws a soft shadow down and to the right.
        var outline = Path()
        for word in words { outline.addPath(word.path) }
        c.drawLayer { layer in
            layer.addFilter(.blur(radius: 6)); layer.opacity = 0.62
            layer.fill(outline.offsetBy(dx: 5, dy: 9), with: .color(.black))
        }
        // Unlit glass: every word is already on the wall, waiting.
        for word in words {
            c.fill(word.path, with: .color(.white.opacity(0.055)))
            c.stroke(word.path, with: .linearGradient(Gradient(colors: [.white.opacity(0.30), .white.opacity(0.10)]),
                                                      startPoint: CGPoint(x: 0, y: box.minY), endPoint: CGPoint(x: 0, y: box.maxY)), lineWidth: 1.4)
        }
        // Group steady tubes per gas so the glow is one pass, and strike the rest individually.
        var steady: [Bool: Path] = [false: Path(), true: Path()]
        var striking: [(Path, Bool, Double)] = []
        for word in words {
            let light = NeonIgnition.light(since: since(word.index), index: word.index, still: still)
            guard light > 0 else { continue }
            if light > 0.9 { steady[word.hero]?.addPath(word.path) } else { striking.append((word.path, word.hero, light)) }
        }
        let hum = still ? 1 : 0.965 + 0.035 * sin((playbackTime ?? wordPosition) * 31)
        for hero in [false, true] {
            if let path = steady[hero], !path.isEmpty { tube(c, path, hero ? secondGas : gas, light: hum, floorY: floorY, foot: box.maxY) }
        }
        for (path, hero, light) in striking { tube(c, path, hero ? secondGas : gas, light: light, floorY: floorY, foot: box.maxY) }
    }

    private func tube(_ c: GraphicsContext, _ path: Path, _ color: Color, light: Double, floorY: CGFloat, foot: CGFloat) {
        // Light thrown on the brick.
        c.drawLayer { layer in
            layer.blendMode = .plusLighter
            layer.addFilter(.blur(radius: 58))
            layer.opacity = 0.50 * light
            layer.fill(path, with: .color(color))
        }
        c.drawLayer { layer in
            layer.blendMode = .plusLighter
            layer.addFilter(.blur(radius: 15))
            layer.opacity = 0.85 * light
            layer.fill(path, with: .color(color))
        }
        // Glass wall in the gas colour, white-hot core inside it.
        var body = c
        body.opacity = min(1, 0.25 + light)
        body.fill(path, with: .color(.white))
        body.stroke(path, with: .color(color), lineWidth: 6)
        c.drawLayer { layer in
            layer.addFilter(.blur(radius: 2.2))
            layer.opacity = 0.55 * light
            layer.stroke(path, with: .color(color), lineWidth: 9)
        }
        // The wet floor answers: a mirrored, softened sign fading with distance.
        var mirror = c
        mirror.clip(to: Path(CGRect(x: -2000, y: floorY, width: 5200, height: 400)))
        mirror.drawLayer { layer in
            layer.addFilter(.blur(radius: 7))
            layer.opacity = 0.42 * light
            // Mirrored about the sign's foot and foreshortened, as a low camera would see it.
            layer.translateBy(x: 0, y: floorY + 10 + foot * 0.55)
            layer.scaleBy(x: 1, y: -0.55)
            layer.fill(path, with: .color(color))
        }
        mirror.drawLayer { layer in
            layer.blendMode = .plusLighter
            layer.addFilter(.blur(radius: 40))
            layer.opacity = 0.30 * light
            layer.translateBy(x: 0, y: floorY + 10 + foot * 0.55)
            layer.scaleBy(x: 1, y: -0.55)
            layer.fill(path, with: .color(color))
        }
    }
}
