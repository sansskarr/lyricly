import SwiftUI
import AppKit
import Metal

// The immersive styles. The other styles put a lyric in a place: a sign, a stage, a page. These put the
// listener inside the picture. Four rules hold for all of them:
//
//   1. Nothing cuts. Every change is a slow turn, a swell or a drift; the song's words nudge the picture,
//      they never switch it.
//   2. Nothing strobes. A word's pulse eases in, is small, and is gone within a second. No large area
//      changes brightness faster than three times a second, whatever the song does.
//   3. The lyric stays readable, in the still centre the picture turns around.
//   4. Still means still: with motion off, or Reduce Motion on, each is a single composed image.

private final class TripBundleToken: NSObject {}

/// True where a picture is being made off screen (a thumbnail, a test). Shaders do not run there, so the
/// immersive styles draw their simpler, vector form instead.
private struct OffscreenPictureKey: EnvironmentKey { static let defaultValue = false }
extension EnvironmentValues {
    var pictureIsOffscreen: Bool {
        get { self[OffscreenPictureKey.self] }
        set { self[OffscreenPictureKey.self] = newValue }
    }
}

/// Shared by the immersive styles: slow time, the pulse of a sung word, and colour that turns.
@MainActor enum Trip {
    private static let bundle = Bundle(for: TripBundleToken.self)
    /// The compiled shaders, when this build carries them.
    static let library = ShaderLibrary.bundle(bundle)
    /// True only when the library found is this app's own and holds every immersive picture. A library of
    /// the same name can sit in a host's bundle (a test runner's, a screen saver host's); drawing through
    /// one that lacks these functions gives a black picture, so the vector form is used instead.
    static let hasShaders: Bool = carries("liquidLight", "tunnelFall", "bloomMandala", "kaleidoFold")

    private static let compiledNames: Set<String> = {
        guard let url = bundle.url(forResource: "default", withExtension: "metallib"),
              let device = MTLCreateSystemDefaultDevice(), let compiled = try? device.makeLibrary(URL: url) else { return [] }
        return Set(compiled.functionNames)
    }()

    /// True when this build's own library holds every named shader.
    static func carries(_ names: String...) -> Bool { names.allSatisfy(compiledNames.contains) }

    /// A palette as the shaders take it: where on the wheel it sits, how far it may swing, how strong.
    static func spectrum(_ palette: StudioPalette) -> (base: Float, spread: Float, chroma: Float) {
        if palette == .album { return (0, 1, 0.86) }
        let family = base(palette)
        return (Float(family.hue), 0.085, Float(min(1, family.saturation * 1.05)))
    }

    /// Seconds of slow motion. Gentle runs at a little over half speed; still does not run at all.
    static func time(_ clock: SongClock, motion: Double, still: Bool) -> Double {
        still ? 0 : clock.ambient * (0.30 + 0.70 * motion)
    }

    /// The breath a sung word gives the picture: eased in over a sixteenth of a second, gone within one.
    static func pulse(_ clock: SongClock, word: Int, still: Bool) -> Double {
        guard !still else { return 0 }
        let beat = clock.since(max(0, word))
        guard beat.isFinite, beat >= 0 else { return 0 }
        return min(1, beat / 0.06) * exp(-beat * 3.0)
    }

    private static var bases: [StudioPalette: (hue: Double, saturation: Double)] = [:]

    private static func base(_ palette: StudioPalette) -> (hue: Double, saturation: Double) {
        if let kept = bases[palette] { return kept }
        let colour = NSColor(palette.accent).usingColorSpace(.deviceRGB) ?? .systemPink
        var h: CGFloat = 0, s: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        colour.getHue(&h, saturation: &s, brightness: &b, alpha: &a)
        let value = (Double(h), Double(s))
        bases[palette] = value
        return value
    }

    /// A colour at a point on the turn. The style's own palette is the whole spectrum; a chosen theme
    /// keeps to its family, swinging a little either side and breathing in brightness instead.
    static func colour(_ palette: StudioPalette, _ turn: Double, saturation: Double = 0.88, brightness: Double = 1) -> Color {
        let wrapped = turn - floor(turn)
        if palette == .album { return Color(hue: wrapped, saturation: saturation, brightness: brightness) }
        let family = base(palette)
        var hue = family.hue + sin(wrapped * 2 * .pi) * 0.075
        hue -= floor(hue)
        let chroma = min(1, family.saturation * (0.62 + 0.38 * (0.5 + 0.5 * cos(wrapped * 4 * .pi))) * saturation / 0.88)
        return Color(hue: hue, saturation: chroma, brightness: brightness * (0.66 + 0.34 * (0.5 + 0.5 * cos(wrapped * 6 * .pi + 1))))
    }

    /// The lyric as a balanced block, centred on the origin, sized to the picture.
    static func block(_ line: String, in size: CGSize, typography: StudioTypography, settings: StudioSettings, width: CGFloat = 0.72) -> LyricSheetKit.Block {
        let unit = min(size.width, size.height * 1.55)
        let point = (unit * 0.078 * settings.normalized.textScale).rounded()
        return LyricSheetKit.block(line, font: { LyricSheetKit.face(typography, size: $0, weight: .heavy) }, size: point,
                                   maxWidth: (size.width * width).rounded(), maxRows: 3, leadingEm: 1.10, letterCase: settings.letterCase)
    }

    /// One letter of the lyric, able to move on its own: its outline about its own middle, and where that
    /// middle sits in the block.
    struct Letter { let shape: Path; let centre: CGPoint; let word: Int; let index: Int; let count: Int }
    struct Glyph { let path: Path; let minX: CGFloat; let maxX: CGFloat }
    private static var glyphRuns: [String: [Glyph]] = [:]

    /// A word as separate letters, each where the face puts it. Baseline-left origin, y pointing down.
    static func glyphs(_ text: String, font: NSFont) -> [Glyph] {
        let traits = font.fontDescriptor.object(forKey: .traits) as? [NSFontDescriptor.TraitKey: Any]
        let weight = (traits?[.weight] as? NSNumber)?.doubleValue ?? 0
        let key = "\(font.fontName)|\(weight)|\(font.fontDescriptor.symbolicTraits.rawValue)|\(font.pointSize)|\(text)"
        if let kept = glyphRuns[key] { return kept }
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [.font: font]))
        var result: [Glyph] = []
        for run in (CTLineGetGlyphRuns(line) as? [CTRun]) ?? [] {
            let attributes = CTRunGetAttributes(run) as NSDictionary
            guard let value = attributes[kCTFontAttributeName as String] else { continue }
            let runFont = value as! CTFont
            let count = CTRunGetGlyphCount(run)
            var glyphs = [CGGlyph](repeating: 0, count: count)
            var positions = [CGPoint](repeating: .zero, count: count)
            var advances = [CGSize](repeating: .zero, count: count)
            CTRunGetGlyphs(run, CFRange(location: 0, length: count), &glyphs)
            CTRunGetPositions(run, CFRange(location: 0, length: count), &positions)
            CTRunGetAdvances(run, CFRange(location: 0, length: count), &advances)
            for index in 0..<count {
                var flip = CGAffineTransform(a: 1, b: 0, c: 0, d: -1, tx: positions[index].x, ty: -positions[index].y)
                guard let outline = CTFontCreatePathForGlyph(runFont, glyphs[index], &flip) else { continue }
                result.append(Glyph(path: Path(outline), minX: positions[index].x, maxX: positions[index].x + advances[index].width))
            }
        }
        if glyphRuns.count > 300 { glyphRuns.removeAll(keepingCapacity: true) }
        glyphRuns[key] = result
        return result
    }

    /// The block's words taken apart into letters, in the block's own coordinates.
    static func letters(_ block: LyricSheetKit.Block, line: String, typography: StudioTypography, settings: StudioSettings) -> [Letter] {
        let words = line.split(whereSeparator: \.isWhitespace).map { settings.letterCase.apply(String($0)) }
        let face = LyricSheetKit.face(typography, size: block.size, weight: .heavy)
        var result: [Letter] = []
        for item in block.items where words.indices.contains(item.index) {
            let baseline = item.frame.minY + block.size * 0.76
            let run = glyphs(words[item.index], font: face)
            for (index, glyph) in run.enumerated() {
                let centre = CGPoint(x: item.frame.minX + (glyph.minX + glyph.maxX) / 2, y: baseline - block.size * 0.34)
                result.append(Letter(shape: glyph.path.offsetBy(dx: -(glyph.minX + glyph.maxX) / 2, dy: block.size * 0.34),
                                     centre: centre, word: item.index, index: index, count: run.count))
            }
        }
        return result
    }

    /// The still centre: a soft dark field the lyric can always be read against, whatever turns behind it.
    static func well(_ c: GraphicsContext, at centre: CGPoint, block: LyricSheetKit.Block, strength: Double = 0.72) {
        guard !block.items.isEmpty else { return }
        let w = block.width * 0.5 + block.size * 1.5, h = block.height * 0.5 + block.size * 1.2
        var ellipse = c
        ellipse.translateBy(x: centre.x, y: centre.y)
        ellipse.scaleBy(x: 1, y: h / w)
        ellipse.fill(Path(ellipseIn: CGRect(x: -w, y: -w, width: w * 2, height: w * 2)), with: .radialGradient(
            Gradient(stops: [.init(color: .black.opacity(strength), location: 0), .init(color: .black.opacity(strength * 0.72), location: 0.55),
                             .init(color: .black.opacity(0), location: 1)]), center: .zero, startRadius: 0, endRadius: w))
    }
}

/// The cover the kaleidoscope folds: the listener's artwork, or the demo cover.
struct TripCover: View {
    let url: URL?
    var body: some View {
        if let url, url.isFileURL, let image = LocalArtwork.image(url) {
            Image(nsImage: image).resizable().scaledToFill()
        } else if let url, !url.isFileURL {
            AsyncImage(url: url) { $0.resizable().scaledToFill() } placeholder: { DemoCover() }
        } else {
            DemoCover()
        }
    }
}

// MARK: - Kaleidoscope

/// The song's own cover, folded into a mandala that never repeats. Twelve mirrored wedges look down on
/// the artwork as it slides and turns beneath them; a second, smaller fold turns the other way inside
/// the first. Each sung word is caught in the glass and scattered round the circle.
struct KaleidoscopeScene: View {
    let current: String
    let activeWord: Int
    let wordPosition: Double
    var wordBoundaries: [Double]? = nil
    var playbackTime: Double? = nil
    var artworkURL: URL? = nil
    var palette: StudioPalette = .album
    var typography: StudioTypography = .modern
    var settings: StudioSettings = StudioSettings()
    var motionAmount: Double = 1
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    private var still: Bool { systemReduceMotion || motionAmount == 0 }
    private var clock: SongClock { SongClock(playbackTime: playbackTime, boundaries: wordBoundaries, wordPosition: wordPosition, activeWord: activeWord) }

    @Environment(\.pictureIsOffscreen) private var offscreen

    var body: some View {
        GeometryReader { geometry in
            let size = geometry.size
            if Trip.hasShaders, !offscreen {
                let time = clock
                let t = Trip.time(time, motion: motionAmount, still: still)
                let pulse = Trip.pulse(time, word: activeWord, still: still)
                ZStack {
                    Color.black
                    folded(size: size, t: t, pulse: pulse)
                    let tone = Trip.spectrum(palette)
                    let short = min(size.width, size.height)
                    Canvas { context, size in
                        guard size.width > 40, size.height > 40 else { return }
                        lyric(context, size: size, time: time, t: t)
                    }
                    // Cut glass parts colour at an edge, more so as each word lands, and leaves a faint train.
                    .layerEffect(Trip.library.wordTrails(.float2(size), .float2(size.width / 2, size.height / 2), .float(0.18 + 0.50 * pulse),
                                                         .float(short * 0.0030 * (1 + 2.4 * pulse)), .float(t),
                                                         .float(tone.base), .float(tone.spread), .float(tone.chroma)),
                                 maxSampleOffset: size)
                }
            } else {
                Canvas { context, size in
                    guard size.width > 40, size.height > 40, let cover = context.resolveSymbol(id: 0) else { return }
                    draw(context, size: size, cover: cover)
                } symbols: {
                    TripCover(url: artworkURL).frame(width: 600, height: 600).clipped().tag(0)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(current)
    }

    /// The cover, filling the picture, seen through the fold. Its own colours drift a little; a chosen theme
    /// takes the colour out and puts its own in.
    @ViewBuilder private func folded(size: CGSize, t: Double, pulse: Double) -> some View {
        let glass = TripCover(url: artworkURL)
            .frame(width: size.width, height: size.height).clipped()
            .layerEffect(Trip.library.kaleidoFold(.float2(size), .float(t), .float(pulse)),
                         maxSampleOffset: CGSize(width: size.width, height: size.height))
        if palette == .album {
            glass.saturation(1.25).hueRotation(.degrees(sin(t * 0.05) * 34))
        } else {
            glass.grayscale(1).contrast(1.25)
                .colorMultiply(StyleKit.mix(palette.accent, .white, palette == .monochrome ? 0.9 : 0.30))
        }
    }

    /// The lyric in the mirrors. Each letter arrives as its own reflection and turns over into itself, and
    /// the word being sung is thrown round the circle twelve times, every other copy reversed.
    private func lyric(_ c: GraphicsContext, size: CGSize, time: SongClock, t: Double) {
        let centre = CGPoint(x: size.width / 2, y: size.height / 2)
        let short = min(size.width, size.height)
        let block = Trip.block(current, in: size, typography: typography, settings: settings, width: 0.56)
        guard !block.items.isEmpty else { return }
        let words = current.split(whereSeparator: \.isWhitespace).map { settings.letterCase.apply(String($0)) }

        if words.indices.contains(activeWord) {
            let age = time.since(activeWord)
            if still || age >= 0 {
                let fade = still ? 0.6 : exp(-max(0, age) * 1.5), out = still ? 1 : 1 - exp(-max(0, age) * 3.0)
                let shape = GlyphOutline.shape(words[activeWord], font: LyricSheetKit.face(typography, size: (short * 0.062).rounded(), weight: .heavy))
                let colour = Trip.colour(palette, t * 0.02 + 0.15, saturation: 0.55)
                for copy in 0..<12 {
                    var mirror = c
                    mirror.blendMode = .plusLighter
                    mirror.opacity = 0.12 + 0.55 * fade
                    mirror.translateBy(x: centre.x, y: centre.y)
                    mirror.rotate(by: .radians(Double(copy) * .pi / 6 + t * 0.03))
                    mirror.translateBy(x: 0, y: -short * (0.365 + 0.035 * out))
                    if !copy.isMultiple(of: 2) { mirror.scaleBy(x: -1, y: 1) }
                    mirror.fill(shape.path.offsetBy(dx: -shape.width / 2, dy: short * 0.021), with: .color(colour))
                }
            }
        }

        Trip.well(c, at: centre, block: block, strength: 0.82)
        var text = c
        text.translateBy(x: centre.x, y: centre.y)
        text.drawLayer { layer in
            layer.addFilter(.blur(radius: block.size * 0.16)); layer.opacity = 0.8
            layer.fill(block.union, with: .color(.black))
        }
        let letters = Trip.letters(block, line: current, typography: typography, settings: settings)
        for item in block.items {
            let age = time.since(item.index)
            let glow = Trip.colour(palette, t * 0.02 + Double(item.index) * 0.09, saturation: 0.75)
            if age >= 0 {
                let fresh = still ? 0 : exp(-age * 2.0)
                text.drawLayer { layer in
                    layer.blendMode = .plusLighter
                    layer.addFilter(.blur(radius: block.size * (0.20 + 0.12 * fresh))); layer.opacity = 0.40 + 0.40 * fresh
                    layer.fill(item.path, with: .color(glow))
                }
            }
            for letter in letters where letter.word == item.index {
                guard age >= 0 else {
                    var waiting = text
                    waiting.translateBy(x: letter.centre.x, y: letter.centre.y)
                    waiting.fill(letter.shape, with: .color(.white.opacity(0.34)))
                    continue
                }
                // Turning over: reversed, edge-on, then true.
                let turn = still ? 1 : StyleKit.ease((age - Double(letter.index) * 0.04) / 0.42)
                var glyph = text
                glyph.translateBy(x: letter.centre.x, y: letter.centre.y)
                glyph.scaleBy(x: max(0.03, abs(2 * turn - 1)) * (turn < 0.5 ? -1 : 1), y: 1)
                glyph.fill(letter.shape, with: .color(turn < 0.5 ? glow : .white))
            }
        }
    }

    private func draw(_ c: GraphicsContext, size: CGSize, cover: GraphicsContext.ResolvedSymbol) {
        let time = clock
        let t = Trip.time(time, motion: motionAmount, still: still)
        let pulse = Trip.pulse(time, word: activeWord, still: still)
        let centre = CGPoint(x: size.width / 2, y: size.height / 2)
        let reach = hypot(size.width, size.height) / 2 + 4
        let short = min(size.width, size.height)
        c.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.black))

        // The whole fold is tinted as one picture: the cover's own colours, drifting a little, or a theme's.
        var glass = c
        if palette == .album {
            glass.addFilter(.hueRotation(.degrees(sin(t * 0.05) * 34)))
            glass.addFilter(.saturation(1.25))
        } else {
            glass.addFilter(.colorMultiply(StyleKit.mix(palette.accent, .white, palette == .monochrome ? 0.9 : 0.30)))
            glass.addFilter(.contrast(1.25))
            glass.addFilter(.grayscale(1))
        }
        let words = current.split(whereSeparator: \.isWhitespace).map { settings.letterCase.apply(String($0)) }
        let caught = words.indices.contains(activeWord) ? words[activeWord] : ""
        glass.drawLayer { layer in
            fold(layer, cover: cover, centre: centre, segments: 12, radius: reach, spin: t * 0.021,
                 tile: short * 0.92, drift: CGPoint(x: cos(t * 0.083) * short * 0.34, y: sin(t * 0.061) * short * 0.30),
                 tilt: t * 0.037, zoom: 1 + 0.05 * sin(t * 0.11) + 0.035 * pulse, caught: caught, pulse: pulse, turn: t * 0.02)
            // Where the two folds meet: a dark seam and a thread of light.
            let inner = short * (0.335 + 0.012 * sin(t * 0.17))
            layer.fill(Path(ellipseIn: CGRect(x: centre.x - inner - 5, y: centre.y - inner - 5, width: inner * 2 + 10, height: inner * 2 + 10)),
                       with: .color(.black.opacity(0.55)))
            fold(layer, cover: cover, centre: centre, segments: 8, radius: inner, spin: -t * 0.034 + 0.4,
                 tile: short * 0.50, drift: CGPoint(x: sin(t * 0.097) * short * 0.2, y: cos(t * 0.071) * short * 0.2),
                 tilt: -t * 0.05, zoom: 1 + 0.06 * sin(t * 0.13 + 1) + 0.05 * pulse, caught: "", pulse: 0, turn: 0)
            layer.stroke(Path(ellipseIn: CGRect(x: centre.x - inner, y: centre.y - inner, width: inner * 2, height: inner * 2)),
                         with: .color(.white.opacity(0.30)), lineWidth: max(1, short * 0.0022))
        }
        // The edges fall away, so the eye stays in the circle.
        c.fill(Path(CGRect(origin: .zero, size: size)), with: .radialGradient(
            Gradient(colors: [.clear, .black.opacity(0.55)]), center: centre, startRadius: short * 0.42, endRadius: reach))

        lyric(c, size: size, time: time, t: t)
    }

    /// One fold: `segments` wedges round the centre, alternate ones mirrored, each a window onto the same
    /// moving sheet of covers. The sheet is the cover laid edge to edge with every other copy flipped, so
    /// it has no seams however far it slides.
    private func fold(_ c: GraphicsContext, cover: GraphicsContext.ResolvedSymbol, centre: CGPoint, segments: Int, radius: CGFloat,
                      spin: Double, tile: CGFloat, drift: CGPoint, tilt: Double, zoom: Double, caught: String, pulse: Double, turn: Double) {
        let wedge = 2 * Double.pi / Double(segments)
        var window = Path()
        window.move(to: .zero)
        window.addArc(center: .zero, radius: radius, startAngle: .radians(-0.006), endAngle: .radians(wedge + 0.006), clockwise: false)
        window.closeSubpath()
        // The copies of the cover a wedge can see, given how far the sheet has slid.
        let span = Int((radius / tile).rounded(.up)) + 1
        let shape = caught.isEmpty || pulse < 0.02 ? nil
            : GlyphOutline.shape(caught, font: LyricSheetKit.face(typography, size: (radius * 0.15).rounded(), weight: .heavy))
        for segment in 0..<segments {
            var view = c
            view.translateBy(x: centre.x, y: centre.y)
            if segment.isMultiple(of: 2) {
                view.rotate(by: .radians(Double(segment) * wedge + spin))
            } else {
                view.rotate(by: .radians(Double(segment + 1) * wedge + spin))
                view.scaleBy(x: 1, y: -1)
            }
            view.clip(to: window)
            var sheet = view
            sheet.scaleBy(x: zoom, y: zoom)
            sheet.rotate(by: .radians(tilt))
            sheet.translateBy(x: drift.x, y: drift.y)
            for column in -span...span {
                for row in -span...span {
                    var copy = sheet
                    copy.translateBy(x: CGFloat(column) * tile, y: CGFloat(row) * tile)
                    copy.scaleBy(x: column.isMultiple(of: 2) ? 1 : -1, y: row.isMultiple(of: 2) ? 1 : -1)
                    copy.draw(cover, in: CGRect(x: -tile / 2 - 0.5, y: -tile / 2 - 0.5, width: tile + 1, height: tile + 1))
                }
            }
            // The word being sung, caught in the glass: one copy per wedge, so it rings the circle.
            if let shape {
                var word = view
                word.blendMode = .plusLighter
                word.opacity = 0.50 * pulse
                word.translateBy(x: radius * (0.50 + 0.06 * (1 - pulse)), y: radius * 0.085)
                word.rotate(by: .radians(wedge / 2))
                word.fill(shape.path.offsetBy(dx: -shape.width / 2, dy: 0), with: .color(Trip.colour(palette, turn + 0.1, saturation: 0.45)))
            }
        }
    }
}

// MARK: - Liquid

/// A liquid light show: coloured oils between two sheets of glass, drifting, joining and parting over a
/// lamp. Three oils lie over one another and change colour wherever they cross. Each sung word drops a
/// ring into the dish.
struct LiquidScene: View {
    let current: String
    let activeWord: Int
    let wordPosition: Double
    var wordBoundaries: [Double]? = nil
    var playbackTime: Double? = nil
    var palette: StudioPalette = .album
    var typography: StudioTypography = .modern
    var settings: StudioSettings = StudioSettings()
    var motionAmount: Double = 1
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    private var still: Bool { systemReduceMotion || motionAmount == 0 }
    private var clock: SongClock { SongClock(playbackTime: playbackTime, boundaries: wordBoundaries, wordPosition: wordPosition, activeWord: activeWord) }

    @Environment(\.pictureIsOffscreen) private var offscreen

    var body: some View {
        GeometryReader { geometry in
            let size = geometry.size
            if Trip.hasShaders, !offscreen {
                let time = clock
                let t = Trip.time(time, motion: motionAmount, still: still)
                let tone = Trip.spectrum(palette)
                let beat = still ? -1 : time.since(max(0, activeWord))
                ZStack {
                    Rectangle().fill(.black)
                        .colorEffect(Trip.library.liquidLight(.float2(size), .float(t), .float(beat),
                                                              .float(tone.base), .float(tone.spread), .float(tone.chroma)))
                    Canvas { context, size in
                        guard size.width > 40, size.height > 40 else { return }
                        lyric(context, size: size, time: time, t: t)
                    }
                    // The words ride the same currents as the oil under them.
                    .distortionEffect(Trip.library.liquidWobble(.float2(size), .float(t), .float(still ? 0 : 1)),
                                      maxSampleOffset: CGSize(width: 90, height: 90))
                }
            } else {
                Canvas { context, size in
                    guard size.width > 40, size.height > 40 else { return }
                    draw(context, size: size)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(current)
    }

    /// The lyric as oil. A word still to come is a bead lying in the dish. As it is sung the bead draws
    /// itself in until it is the word, and from then on its letters float: each rides up and down and leans
    /// a little, never quite together.
    private func lyric(_ c: GraphicsContext, size: CGSize, time: SongClock, t: Double) {
        let centre = CGPoint(x: size.width / 2, y: size.height / 2)
        let block = Trip.block(current, in: size, typography: typography, settings: settings)
        guard !block.items.isEmpty else { return }
        Trip.well(c, at: centre, block: block, strength: 0.52)
        let letters = Trip.letters(block, line: current, typography: typography, settings: settings)
        let wave = still ? 0 : time.ambient
        let unit = block.size
        var text = c
        text.translateBy(x: centre.x, y: centre.y)
        for item in block.items {
            let age = time.since(item.index)
            let mine = letters.filter { $0.word == item.index }
            let glow = Trip.colour(palette, t * 0.011 + 0.5 + Double(item.index) * 0.07, saturation: 0.80)
            func afloat(_ target: GraphicsContext, _ shading: GraphicsContext.Shading) {
                for letter in mine {
                    let phase = Double(letter.word * 7 + letter.index)
                    var glyph = target
                    glyph.translateBy(x: letter.centre.x, y: letter.centre.y + (still ? 0 : sin(wave * 1.25 + phase * 0.55) * unit * 0.050))
                    glyph.rotate(by: .degrees(still ? 0 : sin(wave * 0.90 + phase * 0.80) * 3.5))
                    glyph.fill(letter.shape, with: shading)
                }
            }
            guard age >= 0 else {
                // A bead of oil where the word will be: one drop, the length of the word, riding the surface.
                let rest = item.frame.insetBy(dx: unit * 0.04, dy: unit * 0.26)
                    .offsetBy(dx: 0, dy: still ? 0 : sin(wave * 1.1 + Double(item.index) * 1.3) * unit * 0.06)
                let drop = Path(roundedRect: rest, cornerRadius: rest.height / 2)
                var bead = text
                bead.opacity = 0.50
                bead.addFilter(.alphaThreshold(min: 0.5, color: StyleKit.mix(glow, .white, 0.30)))
                bead.addFilter(.blur(radius: unit * 0.10))
                bead.drawLayer { layer in layer.fill(drop, with: .color(.white)) }
                // Light along its upper edge, as on any bead.
                text.stroke(Path(roundedRect: rest.insetBy(dx: unit * 0.10, dy: unit * 0.07), cornerRadius: rest.height / 2).trimmedPath(from: 0.52, to: 0.98),
                            with: .color(.white.opacity(0.38)), style: StrokeStyle(lineWidth: unit * 0.035, lineCap: .round))
                continue
            }
            let drawn = still ? 1 : StyleKit.ease(age / 0.65)
            text.drawLayer { layer in
                layer.addFilter(.blur(radius: unit * 0.14)); layer.opacity = 0.75 * drawn
                afloat(layer, .color(.black))
            }
            text.drawLayer { layer in
                layer.blendMode = .plusLighter
                layer.addFilter(.blur(radius: unit * 0.22)); layer.opacity = 0.60
                afloat(layer, .color(glow))
            }
            if drawn < 0.985 {
                // Drawing itself in: one soft shape that tightens into letters.
                var forming = text
                forming.addFilter(.alphaThreshold(min: 0.5, color: StyleKit.mix(StyleKit.mix(glow, .white, 0.30), .white, drawn)))
                forming.addFilter(.blur(radius: unit * 0.20 * pow(1 - drawn, 1.4) + 0.6))
                forming.drawLayer { layer in
                    afloat(layer, .color(.white))
                    // The bead it came from, thinning away as the letters take its oil.
                    let rest = item.frame.insetBy(dx: unit * 0.04, dy: unit * (0.26 + 0.20 * drawn))
                    if drawn < 0.6 { layer.fill(Path(roundedRect: rest, cornerRadius: rest.height / 2), with: .color(.white.opacity(1 - drawn / 0.6))) }
                }
            } else {
                afloat(text, .color(.white))
            }
            // Oil has colour where it is thin: a tint low on each letter.
            var tint = text
            tint.blendMode = .multiply
            tint.opacity = 0.30 * drawn
            afloat(tint, .linearGradient(Gradient(colors: [.white, StyleKit.mix(glow, .white, 0.35)]),
                                         startPoint: CGPoint(x: 0, y: -unit * 0.4), endPoint: CGPoint(x: 0, y: unit * 0.4)))
        }
    }

    private func draw(_ c: GraphicsContext, size: CGSize) {
        let time = clock
        let t = Trip.time(time, motion: motionAmount, still: still)
        let centre = CGPoint(x: size.width / 2, y: size.height / 2)
        let short = min(size.width, size.height), long = max(size.width, size.height)
        let full = Path(CGRect(origin: .zero, size: size))
        // The lamp under the dish.
        c.fill(full, with: .color(.black))
        c.fill(full, with: .radialGradient(
            Gradient(colors: [Trip.colour(palette, t * 0.008 + 0.62, saturation: 0.95, brightness: 0.50),
                              Trip.colour(palette, t * 0.008 + 0.80, saturation: 1, brightness: 0.16), .black]),
            center: CGPoint(x: centre.x + cos(t * 0.05) * long * 0.12, y: centre.y + sin(t * 0.04) * short * 0.10),
            startRadius: 0, endRadius: long * 0.72))

        // Three oils. Each is a handful of drops that melt into one another where they touch; where one oil
        // lies over another the colours cross.
        let beat = time.since(max(0, activeWord))
        for oil in 0..<3 {
            let hue = t * 0.011 + Double(oil) * 0.31
            var dish = c
            dish.blendMode = oil == 0 ? .screen : (oil == 1 ? .difference : .plusLighter)
            dish.opacity = oil == 2 ? 0.80 : 0.94
            dish.addFilter(.alphaThreshold(min: 0.5, color: Trip.colour(palette, hue, saturation: 0.95, brightness: oil == 1 ? 0.92 : 1)))
            dish.addFilter(.blur(radius: short * 0.045))
            dish.drawLayer { drops in
                for drop in 0..<7 {
                    let seed = oil * 17 + drop
                    let a = StyleKit.hash(seed, 201), b = StyleKit.hash(seed, 202), p = StyleKit.hash(seed, 203), q = StyleKit.hash(seed, 204)
                    let x = centre.x + cos(t * (0.045 + a * 0.075) + p * 6.283) * size.width * (0.16 + b * 0.30)
                        + sin(t * (0.023 + b * 0.03) + q * 6.283) * size.width * 0.08
                    let y = centre.y + sin(t * (0.038 + b * 0.070) + q * 6.283) * size.height * (0.14 + a * 0.30)
                        + cos(t * (0.019 + a * 0.03) + p * 6.283) * size.height * 0.08
                    let r = short * (0.085 + 0.105 * StyleKit.hash(seed, 205)) * (1 + 0.16 * sin(t * (0.21 + a * 0.2) + q * 6.283))
                    drops.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)), with: .color(.white))
                }
                // The word's ring, spreading through the middle oil.
                if oil == 1, !still, beat >= 0, beat < 2.2 {
                    let radius = short * (0.06 + 0.40 * (1 - exp(-beat * 1.5)))
                    let weight = short * 0.050 * exp(-beat * 1.2)
                    if weight > 1 {
                        drops.stroke(Path(ellipseIn: CGRect(x: centre.x - radius, y: centre.y - radius, width: radius * 2, height: radius * 2)),
                                     with: .color(.white), lineWidth: weight)
                    }
                }
            }
        }
        // Light caught in the oil: a soft sheen that moves across the whole dish.
        var sheen = c
        sheen.blendMode = .softLight
        sheen.fill(full, with: .linearGradient(
            Gradient(colors: [.white.opacity(0.42), .white.opacity(0), .black.opacity(0.30)]),
            startPoint: CGPoint(x: size.width * (0.5 + 0.5 * cos(t * 0.06)), y: 0),
            endPoint: CGPoint(x: size.width * (0.5 - 0.5 * cos(t * 0.06)), y: size.height)))
        c.fill(full, with: .radialGradient(Gradient(colors: [.clear, .black.opacity(0.62)]), center: centre,
                                           startRadius: short * 0.40, endRadius: long * 0.72))
        lyric(c, size: size, time: time, t: t)
    }
}

// MARK: - Tunnel

/// Falling, slowly, down a tunnel of light with no end. Bands of colour come up out of the dark, turn as
/// they pass and open round the edge of the picture. Each word, as it is sung, leaves the page and
/// comes toward the listener in a train of fading echoes.
struct TunnelScene: View {
    let current: String
    let activeWord: Int
    let wordPosition: Double
    var wordBoundaries: [Double]? = nil
    var playbackTime: Double? = nil
    var palette: StudioPalette = .album
    var typography: StudioTypography = .modern
    var settings: StudioSettings = StudioSettings()
    var motionAmount: Double = 1
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    private var still: Bool { systemReduceMotion || motionAmount == 0 }
    private var clock: SongClock { SongClock(playbackTime: playbackTime, boundaries: wordBoundaries, wordPosition: wordPosition, activeWord: activeWord) }

    @Environment(\.pictureIsOffscreen) private var offscreen

    /// Where the far end of the tunnel is, as a share of the picture's shorter side.
    private func bend(_ t: Double) -> CGPoint { CGPoint(x: cos(t * 0.11) * 0.16, y: sin(t * 0.083) * 0.12) }

    var body: some View {
        GeometryReader { geometry in
            let size = geometry.size
            if Trip.hasShaders, !offscreen {
                let time = clock
                let t = Trip.time(time, motion: motionAmount, still: still)
                let pulse = Trip.pulse(time, word: activeWord, still: still)
                let tone = Trip.spectrum(palette)
                let lean = bend(t)
                ZStack {
                    Rectangle().fill(.black)
                        .colorEffect(Trip.library.tunnelFall(.float2(size), .float(t), .float(pulse), .float2(lean.x, lean.y),
                                                             .float(tone.base), .float(tone.spread), .float(tone.chroma)))
                    let short = min(size.width, size.height)
                    let far = CGPoint(x: size.width / 2 + lean.x * short, y: size.height / 2 + lean.y * short)
                    Canvas { context, size in
                        guard size.width > 40, size.height > 40 else { return }
                        lyric(context, size: size, time: time, t: t, far: far)
                    }
                    // Every word trails itself back toward the listener, further with each one sung.
                    .layerEffect(Trip.library.wordTrails(.float2(size), .float2(far.x, far.y), .float(still ? 0.35 : 0.45 + 1.10 * pulse),
                                                         .float(0), .float(t), .float(tone.base), .float(tone.spread), .float(tone.chroma)),
                                 maxSampleOffset: size)
                }
            } else {
                Canvas { context, size in
                    guard size.width > 40, size.height > 40 else { return }
                    draw(context, size: size)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(current)
    }

    private func gate(sides: Int, radius: CGFloat, turn: Double) -> Path {
        var path = Path()
        for corner in 0..<sides {
            let angle = turn + Double(corner) * 2 * .pi / Double(sides)
            let point = CGPoint(x: cos(angle) * radius, y: sin(angle) * radius)
            if corner == 0 { path.move(to: point) } else { path.addLine(to: point) }
        }
        path.closeSubpath()
        return path
    }

    private func draw(_ c: GraphicsContext, size: CGSize) {
        let time = clock
        let t = Trip.time(time, motion: motionAmount, still: still)
        let pulse = Trip.pulse(time, word: activeWord, still: still)
        let centre = CGPoint(x: size.width / 2, y: size.height / 2)
        let reach = hypot(size.width, size.height) / 2
        let short = min(size.width, size.height)
        c.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.black))

        // Gates come up from the far end at a steady pace. Each is a little smaller than the one in front,
        // turned a little further, and set a little off the line, so the tunnel twists and bends.
        let travel = t * 0.42
        let passed = floor(travel), between = travel - passed
        let shrink = 0.80
        let bend = CGPoint(x: self.bend(t).x * short, y: self.bend(t).y * short)
        let count = 30
        for gateIndex in 0..<count {
            let depth = Double(gateIndex) - between
            let scale = pow(shrink, depth)
            let radius = reach * 1.55 * scale
            guard radius > 2 else { break }
            let number = Int(passed) + gateIndex
            // Far gates sit toward the bend; near ones open round the frame.
            let offset = 1 - min(1, scale)
            var ring = c
            ring.translateBy(x: centre.x + bend.x * offset, y: centre.y + bend.y * offset)
            let turn = Double(number) * 0.21 + t * 0.07 + 0.10 * pulse
            let bright = number.isMultiple(of: 2)
            let hue = t * 0.016 + Double(number) * 0.043
            // Distance takes the light: the far end is dark, which is also where the lyric sits.
            let fog = min(1, max(0, (scale - 0.05) / 0.55))
            let colour = Trip.colour(palette, hue, saturation: bright ? 0.86 : 0.95, brightness: (bright ? 0.98 : 0.30) * (0.16 + 0.84 * fog))
            ring.fill(gate(sides: 6, radius: radius, turn: turn), with: .color(colour))
            // A lit lip on each gate gives the tunnel its ribs.
            ring.stroke(gate(sides: 6, radius: radius, turn: turn),
                        with: .color(.white.opacity((0.10 + 0.26 * pulse) * fog)), lineWidth: max(1, radius * 0.010))
        }
        // The far end: a soft dark, and the faintest light beyond it.
        let far = CGPoint(x: centre.x + bend.x, y: centre.y + bend.y)
        c.fill(Path(ellipseIn: CGRect(x: far.x - short * 0.46, y: far.y - short * 0.46, width: short * 0.92, height: short * 0.92)), with: .radialGradient(
            Gradient(stops: [.init(color: .black.opacity(0.94), location: 0), .init(color: .black.opacity(0.70), location: 0.5), .init(color: .black.opacity(0), location: 1)]),
            center: far, startRadius: 0, endRadius: short * 0.46))

        lyric(c, size: size, time: time, t: t, far: far)
    }

    /// The lyric in the shaft. Words still to come wait far down it, small and dim, the next one nearest.
    /// As a word is sung its letters come up one after another from the far end, turning as they come, and
    /// land in their place.
    private func lyric(_ c: GraphicsContext, size: CGSize, time: SongClock, t: Double, far: CGPoint) {
        let centre = CGPoint(x: size.width / 2, y: size.height / 2)
        let short = min(size.width, size.height)
        c.fill(Path(ellipseIn: CGRect(x: far.x - short * 0.40, y: far.y - short * 0.40, width: short * 0.80, height: short * 0.80)), with: .radialGradient(
            Gradient(stops: [.init(color: .black.opacity(0.78), location: 0), .init(color: .black.opacity(0.48), location: 0.5), .init(color: .black.opacity(0), location: 1)]),
            center: far, startRadius: 0, endRadius: short * 0.40))
        let block = Trip.block(current, in: size, typography: typography, settings: settings, width: 0.66)
        guard !block.items.isEmpty else { return }
        let letters = Trip.letters(block, line: current, typography: typography, settings: settings)

        /// A context in which the block is seen from `distance` down the shaft: 1 is in place, less is further.
        func seen(from distance: Double) -> GraphicsContext {
            var view = c
            view.translateBy(x: far.x, y: far.y)
            view.scaleBy(x: distance, y: distance)
            view.translateBy(x: centre.x - far.x, y: centre.y - far.y)
            return view
        }
        for item in block.items {
            let age = time.since(item.index)
            let glow = Trip.colour(palette, t * 0.016 + Double(item.index) * 0.08, saturation: 0.78)
            guard age >= 0 else {
                if still {
                    seen(from: 1).fill(item.path, with: .color(.white.opacity(0.34)))
                } else {
                    // Waiting in the dark, in a queue: the next word nearest.
                    let order = Double(item.index - max(0, activeWord))
                    var waiting = seen(from: max(0.07, 0.36 - 0.075 * order))
                    waiting.opacity = max(0.14, 0.62 - 0.13 * order)
                    waiting.fill(item.path, with: .color(StyleKit.mix(glow, .white, 0.45)))
                }
                continue
            }
            let landed = still ? 1 : StyleKit.ease((age - 0.10) / 0.5)
            var place = seen(from: 1)
            place.drawLayer { layer in
                layer.addFilter(.blur(radius: block.size * 0.15)); layer.opacity = 0.80 * landed
                layer.fill(item.path, with: .color(.black))
            }
            place.drawLayer { layer in
                layer.blendMode = .plusLighter
                layer.addFilter(.blur(radius: block.size * 0.22)); layer.opacity = (0.36 + (still ? 0 : 0.40 * exp(-age * 2.0))) * landed
                layer.fill(item.path, with: .color(glow))
            }
            for letter in letters where letter.word == item.index {
                let arrival = still ? 1 : KineticPhrase.spring((age - Double(letter.index) * 0.035) / 0.46)
                guard arrival > 0 else { continue }
                // From its place in the queue up to its place on the page, a little past it, and back.
                var glyph = seen(from: 0.36 + 0.64 * arrival)
                glyph.opacity = min(1, arrival * 3)
                glyph.translateBy(x: letter.centre.x, y: letter.centre.y)
                glyph.rotate(by: .degrees((1 - min(1, arrival)) * (letter.index.isMultiple(of: 2) ? -32 : 32)))
                glyph.fill(letter.shape, with: .color(.white))
            }
        }
    }
}

// MARK: - Bloom

/// A mandala that opens with the line. Rings of petals turn against one another round a still centre;
/// each word, as it is sung, lights the next ring out, so by the end of a line the whole flower is open.
struct BloomScene: View {
    let current: String
    let activeWord: Int
    let wordPosition: Double
    var wordBoundaries: [Double]? = nil
    var playbackTime: Double? = nil
    var palette: StudioPalette = .album
    var typography: StudioTypography = .modern
    var settings: StudioSettings = StudioSettings()
    var motionAmount: Double = 1
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    private var still: Bool { systemReduceMotion || motionAmount == 0 }
    private var clock: SongClock { SongClock(playbackTime: playbackTime, boundaries: wordBoundaries, wordPosition: wordPosition, activeWord: activeWord) }

    @Environment(\.pictureIsOffscreen) private var offscreen

    /// How far the flower has opened: nothing before the line, everything once its last word is sung.
    private func opened(_ time: SongClock) -> Double {
        let words = max(1, current.split(whereSeparator: \.isWhitespace).count)
        if still { return 1 }
        let sung = Double(max(0, activeWord)) + min(1, max(0, time.progress(max(0, activeWord))))
        return min(1, max(0, sung / Double(words)))
    }

    var body: some View {
        GeometryReader { geometry in
            let size = geometry.size
            if Trip.hasShaders, !offscreen {
                let time = clock
                let t = Trip.time(time, motion: motionAmount, still: still)
                let pulse = Trip.pulse(time, word: activeWord, still: still)
                let tone = Trip.spectrum(palette)
                ZStack {
                    Rectangle().fill(.black)
                        .colorEffect(Trip.library.bloomMandala(.float2(size), .float(t), .float(0.30 + 0.70 * opened(time)), .float(pulse),
                                                               .float(tone.base), .float(tone.spread), .float(tone.chroma)))
                    Canvas { context, size in
                        guard size.width > 40, size.height > 40 else { return }
                        lyric(context, size: size, time: time, t: t)
                    }
                    // The words give off rings of themselves, as the flower does.
                    .layerEffect(Trip.library.wordTrails(.float2(size), .float2(size.width / 2, size.height / 2), .float(still ? 0.20 : 0.22 + 0.55 * pulse),
                                                         .float(0), .float(t), .float(tone.base), .float(tone.spread), .float(tone.chroma)),
                                 maxSampleOffset: size)
                }
            } else {
                Canvas { context, size in
                    guard size.width > 40, size.height > 40 else { return }
                    draw(context, size: size)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(current)
    }

    /// The lyric as part of the flower. The whole line is written round it, a ring of its own, and each
    /// word stands up from the ring as it is sung. The word being sung also opens at the heart of the
    /// flower, large, one letter after another, like petals.
    private func lyric(_ c: GraphicsContext, size: CGSize, time: SongClock, t: Double) {
        let centre = CGPoint(x: size.width / 2, y: size.height / 2)
        let short = min(size.width, size.height)
        let words = current.split(whereSeparator: \.isWhitespace).map { settings.letterCase.apply(String($0)) }
        guard !words.isEmpty else { return }
        let scale = settings.normalized.textScale
        let wave = still ? 0 : time.ambient

        // The line, round the flower.
        let radius = short * 0.335
        var point = (short * 0.050 * scale).rounded()
        var runs: [[Trip.Glyph]] = []
        var total: CGFloat = 0
        for _ in 0..<5 {
            let face = LyricSheetKit.face(typography, size: point, weight: .heavy)
            runs = words.map { Trip.glyphs($0, font: face) }
            total = runs.reduce(CGFloat.zero) { $0 + ($1.last?.maxX ?? 0) } + CGFloat(words.count - 1) * point * 0.42
            if total <= 2 * .pi * radius * 0.86 { break }
            point = (point * 0.88).rounded(.down)
        }
        let sway = still ? 0 : sin(wave * 0.32) * 0.09
        let start = -Double.pi / 2 - Double(total / 2 / radius) + sway
        // A quiet band under the ring, so the line reads against the lace.
        c.drawLayer { layer in
            layer.addFilter(.blur(radius: point * 0.5)); layer.opacity = 0.50
            var band = Path()
            band.addArc(center: centre, radius: radius, startAngle: .radians(start - 0.08), endAngle: .radians(start + Double(total / radius) + 0.08), clockwise: false)
            layer.stroke(band, with: .color(.black), style: StrokeStyle(lineWidth: point * 1.9, lineCap: .round))
        }
        var cursor: CGFloat = 0
        for (index, run) in runs.enumerated() {
            let age = time.since(index)
            let glow = Trip.colour(palette, t * 0.013 + Double(index) * 0.105, saturation: 0.80)
            for (place, glyph) in run.enumerated() {
                let middle = cursor + (glyph.minX + glyph.maxX) / 2
                let angle = start + Double(middle / radius)
                // A sung letter stands up from the ring and stays up; the ring itself breathes.
                let risen = age < 0 ? 0 : (still ? 1 : KineticPhrase.spring((age - Double(place) * 0.03) / 0.42))
                let out = radius + CGFloat(risen) * point * 0.34 + (still ? 0 : CGFloat(sin(wave * 0.9 + Double(index) * 0.7)) * point * 0.05)
                var letter = c
                letter.translateBy(x: centre.x + cos(angle) * out, y: centre.y + sin(angle) * out)
                letter.rotate(by: .radians(angle + .pi / 2))
                let shape = glyph.path.offsetBy(dx: -(glyph.minX + glyph.maxX) / 2, dy: point * 0.34)
                if age >= 0 {
                    letter.drawLayer { layer in
                        layer.blendMode = .plusLighter
                        layer.addFilter(.blur(radius: point * 0.26)); layer.opacity = 0.70
                        layer.fill(shape, with: .color(glow))
                    }
                }
                letter.fill(shape, with: .color(.white.opacity(age >= 0 ? 1 : 0.40)))
            }
            cursor += (run.last?.maxX ?? 0) + point * 0.42
        }

        // The word being sung, at the heart.
        guard words.indices.contains(activeWord) else { return }
        let age = time.since(activeWord)
        guard still || age >= 0 else { return }
        var heart = (short * 0.150 * scale).rounded()
        var run = Trip.glyphs(words[activeWord], font: LyricSheetKit.face(typography, size: heart, weight: .heavy))
        let limit = short * 0.50
        if let width = run.last?.maxX, width > limit {
            heart = (heart * limit / width).rounded(.down)
            run = Trip.glyphs(words[activeWord], font: LyricSheetKit.face(typography, size: heart, weight: .heavy))
        }
        let width = run.last?.maxX ?? 0
        let glow = Trip.colour(palette, t * 0.013 + Double(activeWord) * 0.105, saturation: 0.85)
        c.fill(Path(ellipseIn: CGRect(x: centre.x - short * 0.25, y: centre.y - short * 0.16, width: short * 0.50, height: short * 0.32)), with: .radialGradient(
            Gradient(colors: [.black.opacity(0.74), .black.opacity(0)]), center: centre, startRadius: 0, endRadius: short * 0.25))
        let swell = still ? 1 : 1 + 0.05 * exp(-max(0, age) * 3)
        for (place, glyph) in run.enumerated() {
            // Each letter opens from the centre of the word, turning as it comes, like a petal.
            let open = still ? 1 : KineticPhrase.spring((age - Double(place) * 0.045) / 0.48)
            guard open > 0 else { continue }
            let middle = (glyph.minX + glyph.maxX) / 2 - width / 2
            var letter = c
            letter.opacity = min(1, open * 2.5)
            letter.translateBy(x: centre.x + middle * CGFloat(0.25 + 0.75 * min(1, open)) * swell, y: centre.y)
            letter.rotate(by: .degrees((1 - min(1, open)) * (place.isMultiple(of: 2) ? -55 : 55)))
            letter.scaleBy(x: open * swell, y: open * swell)
            let shape = glyph.path.offsetBy(dx: -(glyph.minX + glyph.maxX) / 2, dy: heart * 0.34)
            letter.drawLayer { layer in
                layer.blendMode = .plusLighter
                layer.addFilter(.blur(radius: heart * 0.20)); layer.opacity = 0.75
                layer.fill(shape, with: .color(glow))
            }
            letter.fill(shape, with: .color(.white))
        }
    }

    /// One petal, pointing along +x from the origin: a leaf with a soft shoulder.
    private func petal(length: CGFloat, width: CGFloat) -> Path {
        var path = Path()
        path.move(to: .zero)
        path.addCurve(to: CGPoint(x: length, y: 0), control1: CGPoint(x: length * 0.28, y: -width), control2: CGPoint(x: length * 0.78, y: -width * 0.72))
        path.addCurve(to: .zero, control1: CGPoint(x: length * 0.78, y: width * 0.72), control2: CGPoint(x: length * 0.28, y: width))
        path.closeSubpath()
        return path
    }

    private func draw(_ c: GraphicsContext, size: CGSize) {
        let time = clock
        let t = Trip.time(time, motion: motionAmount, still: still)
        let pulse = Trip.pulse(time, word: activeWord, still: still)
        let centre = CGPoint(x: size.width / 2, y: size.height / 2)
        let reach = hypot(size.width, size.height) / 2
        let short = min(size.width, size.height)
        let full = Path(CGRect(origin: .zero, size: size))
        c.fill(full, with: .color(.black))
        c.fill(full, with: .radialGradient(
            Gradient(colors: [Trip.colour(palette, t * 0.010 + 0.70, saturation: 0.9, brightness: 0.30), .black]),
            center: centre, startRadius: 0, endRadius: reach))

        let words = max(1, current.split(whereSeparator: \.isWhitespace).count)
        let rings = 7
        // How far the flower has opened: one ring for each word sung, spread over the seven.
        let sung = still ? Double(words) : Double(max(0, activeWord)) + min(1, max(0, time.progress(max(0, activeWord))))
        let opened = sung / Double(words) * Double(rings)

        func flower(_ target: GraphicsContext, glow: Bool) {
            for ring in stride(from: rings, through: 1, by: -1) {
                let order = Double(ring)
                // A ring is lit once the line has reached it; until then it waits in the dark.
                let lit = min(1, max(0, opened - (order - 1)))
                let alive = 0.22 + 0.78 * lit
                let breathing = 1 + 0.035 * sin(t * 0.33 + order * 0.9) + (ring == Int(opened.rounded(.up)) ? 0.05 * pulse : 0)
                let radius = reach * 0.150 * order * breathing
                let count = ring <= 2 ? 8 : (ring <= 4 ? 12 : 16)
                let length = reach * 0.215 * (0.86 + 0.05 * order), width = length * (0.30 - 0.012 * order)
                let turn = t * 0.045 * (ring.isMultiple(of: 2) ? -1 : 1) + order * 0.37
                let shape = petal(length: length, width: width)
                let colour = Trip.colour(palette, t * 0.013 + order * 0.105, saturation: 0.92, brightness: alive)
                let pale = Trip.colour(palette, t * 0.013 + order * 0.105 + 0.07, saturation: 0.40, brightness: alive)
                for index in 0..<count {
                    var leaf = target
                    leaf.translateBy(x: centre.x, y: centre.y)
                    leaf.rotate(by: .radians(turn + Double(index) * 2 * .pi / Double(count)))
                    leaf.translateBy(x: radius - length * 0.5, y: 0)
                    if glow {
                        leaf.fill(shape, with: .color(colour))
                    } else {
                        leaf.fill(shape, with: .linearGradient(Gradient(colors: [colour.opacity(0.55), colour, pale]),
                                                               startPoint: .zero, endPoint: CGPoint(x: length, y: 0)))
                        leaf.stroke(shape, with: .color(.white.opacity(0.10 + 0.30 * lit)), lineWidth: max(0.8, short * 0.0016))
                    }
                }
            }
        }
        // The flower throws its own light: the same shapes, soft and added back.
        c.drawLayer { layer in
            layer.blendMode = .plusLighter
            layer.addFilter(.blur(radius: short * 0.035)); layer.opacity = 0.55
            flower(layer, glow: true)
        }
        var petals = c
        petals.blendMode = .screen
        petals.drawLayer { layer in flower(layer, glow: false) }

        // Fine geometry over the petals: circles that cross at the centre of every ring.
        var lines = c
        lines.blendMode = .plusLighter
        for index in 0..<12 {
            let angle = t * 0.02 + Double(index) * .pi / 6
            let r = reach * 0.30
            let at = CGPoint(x: centre.x + cos(angle) * r, y: centre.y + sin(angle) * r)
            lines.stroke(Path(ellipseIn: CGRect(x: at.x - r, y: at.y - r, width: r * 2, height: r * 2)),
                         with: .color(.white.opacity(0.055 + 0.04 * pulse)), lineWidth: max(0.8, short * 0.0014))
        }
        c.fill(full, with: .radialGradient(Gradient(colors: [.clear, .black.opacity(0.60)]), center: centre,
                                           startRadius: short * 0.44, endRadius: reach))

        lyric(c, size: size, time: time, t: t)
    }
}
