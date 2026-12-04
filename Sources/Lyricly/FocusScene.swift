import SwiftUI
import AppKit

/// One word at a time, travelling through depth, over the song's own cover seen through slow, thick
/// glass. The word still to come is close to the eye, huge and out of focus; the word being sung is
/// sharp and bright at the middle; the words already sung have gone on up a tunnel toward its far end,
/// smaller and fainter each time. As each word is sung the whole column moves a place deeper, on a
/// spring, trailing itself.
struct FocusScene: View {
    var previous: String = ""
    let current: String
    var next: String = ""
    let activeWord: Int
    let wordPosition: Double
    var wordBoundaries: [Double]? = nil
    var playbackTime: Double? = nil
    var artworkURL: URL? = nil
    var identity: String = ""
    var palette: StudioPalette = .album
    var typography: StudioTypography = .modern
    var settings: StudioSettings = StudioSettings()
    var motionAmount: Double = 1
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @Environment(\.pictureIsOffscreen) private var offscreen
    private var still: Bool { systemReduceMotion || motionAmount == 0 }
    private var clock: SongClock { SongClock(playbackTime: playbackTime, boundaries: wordBoundaries, wordPosition: wordPosition, activeWord: activeWord) }

    var body: some View {
        GeometryReader { geometry in
            let size = geometry.size
            ZStack {
                backdrop(size: size)
                Canvas { context, size in
                    guard size.width > 40, size.height > 40 else { return }
                    draw(context, size: size)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(current)
    }

    /// The cover, close and nearly sharp, bending slowly as if behind glass.
    @ViewBuilder private func backdrop(size: CGSize) -> some View {
        let t = still ? 0 : clock.ambient
        let short = min(size.width, size.height)
        // Larger than the screen, so the glass never bends in anything from beyond the picture's edge.
        let breathe = 1.34 + (still ? 0 : 0.04 * sin(t * 0.09))
        let cover = TripCover(url: artworkURL)
            .frame(width: size.width * breathe, height: size.height * breathe)
            .clipped()
            .saturation(1.06)
            .contrast(1.05)
        ZStack {
            Color.black
            Group {
                if Trip.carries("glassFlow"), !offscreen {
                    cover.distortionEffect(Trip.library.glassFlow(.float2(size), .float(t), .float(short * 0.085)),
                                           maxSampleOffset: CGSize(width: short * 0.14, height: short * 0.14))
                } else {
                    cover
                }
            }
            .blur(radius: short * 0.004)
            .offset(x: still ? 0 : sin(t * 0.05) * size.width * 0.02, y: still ? 0 : cos(t * 0.04) * size.height * 0.02)
            if palette != .album {
                Rectangle().fill(palette.accent).blendMode(.color).opacity(0.72)
            }
        }
        .frame(width: size.width, height: size.height)
        .clipped()
    }

    /// How far a word has come toward its place: fast, a little past it, and back.
    private func spring(_ u: Double) -> Double {
        guard u > 0 else { return 0 }
        return 1 - exp(-7.5 * u) * cos(8.5 * u)
    }

    private func draw(_ c: GraphicsContext, size: CGSize) {
        let time = clock
        let W = size.width, H = size.height
        let t = still ? 0 : time.ambient

        // Haze drifting across the glass, and the corners falling away, so white lettering reads on any cover.
        c.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.black.opacity(0.20)))
        let haze = CGPoint(x: W * (0.74 + 0.10 * sin(t * 0.07)), y: H * (0.34 + 0.08 * cos(t * 0.06)))
        c.fill(Path(CGRect(origin: .zero, size: size)), with: .radialGradient(
            Gradient(colors: [.white.opacity(0.20), .white.opacity(0.07), .clear]), center: haze, startRadius: 0, endRadius: W * 0.55))
        c.fill(Path(CGRect(origin: .zero, size: size)), with: .radialGradient(
            Gradient(stops: [.init(color: .clear, location: 0.45), .init(color: .black.opacity(0.62), location: 1)]),
            center: CGPoint(x: W / 2, y: H / 2), startRadius: 0, endRadius: hypot(W, H) * 0.56))

        let words = current.split(whereSeparator: \.isWhitespace).map { settings.letterCase.apply(String($0)) }
        guard !words.isEmpty else { return }
        let before = previous.split(whereSeparator: \.isWhitespace).last.map { settings.letterCase.apply(String($0)) }
        let after = next.split(whereSeparator: \.isWhitespace).first.map { settings.letterCase.apply(String($0)) }
        func word(_ index: Int) -> String? {
            if index == -1 { return before }
            if index == words.count { return after }
            return words.indices.contains(index) ? words[index] : nil
        }
        let seed = CodeLyric.lineNumber(identity)
        /// Where a word sits to one side of the middle, the same every time it is drawn.
        func side(_ index: Int) -> CGFloat { CGFloat(CollageLyric.hash(seed &* 37 &+ index, 51) - 0.5) * W * 0.20 }

        let newest = words.indices.filter { time.since($0) >= 0 }.last ?? -1
        let age = newest < 0 ? 9 : time.since(newest)
        let arrived = still || newest < 0 ? 1 : spring(age / 0.42)
        let focus = Double(newest) - 1 + arrived
        // How fast the column is moving, for the trails.
        let speed = still || newest < 0 ? 0 : (spring((age + 0.016) / 0.42) - spring(max(0, age - 0.016) / 0.42)) / 0.032 * 0.42

        let em = (H * 0.205 * CGFloat(settings.normalized.textScale)).rounded()
        let face = LyricSheetKit.face(typography, size: em, weight: .heavy)
        let leaning = NSFontManager.shared.convert(LyricSheetKit.face(typography, size: em, weight: .bold), toHaveTrait: .italicFontMask)
        let font = Font(face as CTFont), italic = Font(leaning as CTFont)
        let centre = CGPoint(x: W / 2, y: H * 0.54)
        let symbols = VisualSymbolBook.symbols(in: current.split(whereSeparator: \.isWhitespace).map(String.init))

        // The words travel through depth, as down a tunnel. Each has a place on one line of sight: the word
        // still to come is close to the eye, huge and out of focus below the middle; the word being sung
        // is at the distance the eye is focused on; the words already sung have gone on up the tunnel
        // toward its far end, each smaller and fainter than the last. As a word is sung the whole line of
        // them moves one place deeper.
        let far = CGPoint(x: W / 2, y: H * 0.25)
        func depth(_ away: Double) -> (scale: CGFloat, at: CGPoint, opacity: Double, soft: CGFloat) {
            // Size falls off with distance behind the focus and grows fast in front of it.
            let scale = away <= 0 ? 1 / (1 + 1.25 * -away) : 1 + 1.22 * away
            let opacity: Double
            if away > 0 { opacity = max(0, 1 - 0.56 * away) }                  // near: large, soft, half there
            else { opacity = max(0, 1 - 0.22 * -away - 0.10 * pow(-away, 2)) } // far: fading with distance
            let soft = away > 0 ? em * 0.075 * CGFloat(away) : em * 0.012 * CGFloat(min(3, -away))
            return (CGFloat(scale), .zero, opacity, soft)
        }
        func spot(_ index: Int, _ away: Double) -> CGPoint {
            // Everything converges on the tunnel's far end: a thing half the size is half as far from it.
            let scale = depth(away).scale
            let home = CGPoint(x: centre.x + side(index), y: centre.y)
            return CGPoint(x: far.x + (home.x - far.x) * scale, y: far.y + (home.y - far.y) * scale)
        }

        for index in (newest - 3)...(newest + 1) {
            guard let text = word(index) else { continue }
            let away = Double(index) - focus
            guard away > -3.6, away < 1.25 else { continue }
            let now = depth(away)
            guard now.opacity > 0.01 else { continue }
            let isFocus = abs(away) < 0.5
            let lettering = isFocus || away > 0 ? font : italic
            let natural = StyleKit.textWidth(text, font: lettering, in: c)
            let fit = min(1, W * 0.80 / max(1, natural))
            c.drawLayer { layer in
                if now.soft > 0.4 { layer.addFilter(.blur(radius: now.soft)) }
                layer.addFilter(.shadow(color: .black.opacity(0.42), radius: em * 0.08 * now.scale, x: 0, y: em * 0.025))
                let drawn = StyleKit.text(text, font: lettering, color: .white, in: layer)
                func set(_ at: Double, opacity: Double) {
                    let d = depth(at)
                    var word = layer
                    var point = spot(index, at)
                    // The word in focus is kept wholly on screen, whichever side it was set to.
                    if abs(at) < 0.5 {
                        let half = natural * d.scale * fit / 2
                        point.x = half * 2 > W * 0.92 ? W / 2 : min(max(point.x, W * 0.04 + half), W * 0.96 - half)
                    }
                    word.translateBy(x: point.x, y: point.y)
                    word.scaleBy(x: d.scale * fit, y: d.scale * fit)
                    word.opacity = opacity
                    word.draw(drawn, at: .zero, anchor: .center)
                }
                // Moving fast, a word is drawn again a little way back along the way it came.
                if abs(speed) > 0.35 {
                    for step in 1...4 { set(away + Double(step) * 0.055 * speed, opacity: now.opacity * 0.22 / Double(step)) }
                }
                set(away, opacity: now.opacity)
                // A word the song's pictures know brings its mark with it.
                if index == newest, let symbol = symbols[index] {
                    let point = spot(index, away)
                    var mark = layer
                    mark.translateBy(x: min(W * 0.96, point.x + natural * now.scale * fit / 2 + em * 0.12 * now.scale), y: point.y)
                    mark.opacity = now.opacity * min(1, max(0, arrived))
                    mark.draw(mark.resolve(Text(Image(systemName: symbol)).font(.system(size: em * 0.46 * now.scale, weight: .bold)).foregroundColor(.white)),
                              at: .zero, anchor: .leading)
                }
            }
        }

        // A glow on the word being sung, laid over it, so it is the brightest thing on the screen.
        if let text = word(newest), arrived > 0.2 {
            let away = Double(newest) - focus
            let now = depth(away)
            let natural = StyleKit.textWidth(text, font: font, in: c)
            let fit = min(1, W * 0.80 / max(1, natural))
            let half = natural * now.scale * fit / 2
            var point = spot(newest, away)
            point.x = half * 2 > W * 0.92 ? W / 2 : min(max(point.x, W * 0.04 + half), W * 0.96 - half)
            c.drawLayer { layer in
                layer.addFilter(.blur(radius: em * 0.11))
                layer.opacity = 0.34
                layer.blendMode = .plusLighter
                layer.translateBy(x: point.x, y: point.y)
                layer.scaleBy(x: now.scale * fit, y: now.scale * fit)
                layer.draw(StyleKit.text(text, font: font, color: .white, in: layer), at: .zero, anchor: .center)
            }
        }
    }
}
