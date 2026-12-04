import SwiftUI
import AppKit

/// Timing curves for Visual. Pure functions of the song clock.
enum VisualLyricMotion {
    /// Critically damped: quick to leave, slow to arrive, and it never overshoots.
    static func scroll(lineAge: Double, still: Bool) -> Double {
        guard !still, lineAge.isFinite else { return 1 }
        let t = max(0, lineAge) * 11
        return t > 14 ? 1 : 1 - (1 + t) * exp(-t)
    }
    /// A word rises a little as it is sung and settles once it has passed. 0 at rest, 1 fully lifted.
    static func lift(progress: Double, sinceEnd: Double, still: Bool) -> Double {
        guard !still, progress.isFinite, progress > 0 else { return 0 }
        if progress < 1 { return 1 - pow(1 - min(1, progress / 0.30), 3) }
        return sinceEnd.isFinite && sinceEnd >= 0 ? exp(-sinceEnd * 5.5) : 1
    }
    /// The glow a word keeps after it is sung: bright as it lands, then a steady, quieter light.
    static func afterglow(sinceEnd: Double, still: Bool) -> Double {
        guard !still, sinceEnd.isFinite, sinceEnd >= 0 else { return still ? 0.45 : 1 }
        return 0.45 + 0.55 * exp(-sinceEnd * 2.2)
    }
}

/// Visual: the lyric as glass, lit from inside by the song.
///
/// A sheet of lyrics in large glass lettering floats over the album's own colours. Words to come
/// are clear glass; light pours into each word exactly as far as it has been sung and stays there.
/// A word with a meaning the engine understands carries a glass medallion, and the symbol inside
/// performs that meaning: a heart beats, a sun rises, a flame flickers.
struct VisualLyricScene: View {
    let previous: String
    let current: String
    let next: String
    let activeWord: Int
    let wordPosition: Double
    var wordBoundaries: [Double]? = nil
    var playbackTime: Double? = nil
    var semanticTags: String = ""
    /// False for the waiting marks and the song's card, which are not lyrics and are never interpreted.
    var interprets: Bool = true
    var palette: StudioPalette = .album
    var typography: StudioTypography = .modern
    var density: StudioDensity = .balanced
    var settings: StudioSettings = StudioSettings()
    var motionAmount: Double = 1
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @Environment(\.colorSchemeContrast) private var contrast
    private var still: Bool { systemReduceMotion || motionAmount == 0 }
    private var clock: SongClock { SongClock(playbackTime: playbackTime, boundaries: wordBoundaries, wordPosition: wordPosition, activeWord: activeWord) }

    private var light: Color { Color(red: 1.0, green: 0.992, blue: 0.972) }
    private var tint: Color { StyleKit.mix(palette.accent, .white, 0.30) }
    private var engraving: Color { StyleKit.mix(palette.shadow, .black, 0.35) }
    /// Increase Contrast thickens the glass so unsung words stay readable over any cover.
    private var body0: Double { contrast == .increased ? 0.36 : 0.07 }

    var body: some View {
        GeometryReader { geometry in
            let scale = min(geometry.size.width / 1200, geometry.size.height / 675)
            Canvas { context, size in
                var stage = context
                stage.translateBy(x: size.width / 2 - 600 * scale, y: size.height / 2 - 337.5 * scale)
                stage.scaleBy(x: scale, y: scale)
                sheet(stage)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(current)
    }

    private func set(_ line: String, size: CGFloat, maxRows: Int, withSymbols: Bool) -> LyricSheetKit.Block {
        let words = line.split(whereSeparator: \.isWhitespace).map(String.init)
        let marks = withSymbols && interprets ? VisualSymbolBook.symbols(in: words, semanticTags: semanticTags) : [:]
        return LyricSheetKit.block(line, font: { LyricSheetKit.face(typography, size: $0, weight: .heavy) }, size: size, maxWidth: 950,
                                   maxRows: maxRows, symbols: marks, symbolEm: 0.86, leadingEm: 1.14, letterCase: settings.letterCase)
    }

    // MARK: Sheet

    private func sheet(_ c: GraphicsContext) {
        let pointSize: CGFloat = (density == .monumental ? 124 : density == .compact ? 84 : 106) * settings.normalized.textScale
        let now = set(current, size: pointSize, maxRows: 3, withSymbols: true)
        guard !now.items.isEmpty else { return }
        // Neighbouring lines are set exactly as they are when they are sung, then drawn smaller.
        // A line therefore keeps its rows as it arrives and as it leaves; nothing re-wraps mid-move.
        let usual: CGFloat = 0.44
        let showsContext = density != .monumental
        let before = showsContext ? set(previous, size: pointSize, maxRows: 3, withSymbols: true) : LyricSheetKit.Block()
        let after = showsContext ? set(next, size: pointSize, maxRows: 3, withSymbols: true) : LyricSheetKit.Block()
        let gap = now.size * 0.50
        // A long line above or below a long line would run off the screen: both neighbours are set smaller instead.
        let room = max(40, 337.5 - now.height / 2 - gap - 22)
        let rest = min(usual, room / max(1, before.height), room / max(1, after.height))
        let s = VisualLyricMotion.scroll(lineAge: clock.lineAge, still: still)
        let centre = CGPoint(x: 600, y: 337.5)
        let travel = now.height / 2 + gap + after.height * rest / 2

        // The line just sung climbs away, cooling from lit glass to clear; the line to come waits below.
        if !before.items.isEmpty {
            let settled = -(now.height / 2 + gap + before.height * rest / 2)
            quiet(c, before, at: CGPoint(x: centre.x, y: centre.y + settled * s), scale: rest + (1 - rest) * (1 - s),
                  strength: 0.60 + 0.40 * (1 - s), lit: pow(1 - s, 2))
        }
        if !after.items.isEmpty {
            let settled = now.height / 2 + gap + after.height * rest / 2
            quiet(c, after, at: CGPoint(x: centre.x, y: centre.y + settled + (1 - s) * (after.height * rest + gap)), scale: rest, strength: 0.60 * s, lit: 0)
        }
        var stage = c
        stage.translateBy(x: centre.x, y: centre.y + (1 - s) * travel)
        let grow = rest + (1 - rest) * s
        stage.scaleBy(x: grow, y: grow)
        line(stage, now)
    }

    /// A neighbouring line: thin clear glass, enough to read ahead and behind. `lit` carries the last of the
    /// light in a line that has just been sung, so it cools instead of switching off.
    private func quiet(_ c: GraphicsContext, _ block: LyricSheetKit.Block, at point: CGPoint, scale: CGFloat, strength: Double, lit: Double) {
        guard strength > 0.02 else { return }
        var layer = c
        layer.translateBy(x: point.x, y: point.y)
        layer.scaleBy(x: scale, y: scale)
        var shape = block.union
        for item in block.items where item.symbol != nil { shape.addPath(Path(ellipseIn: item.symbolRect)) }
        let box = shape.boundingRect
        var lens = layer
        lens.blendMode = .overlay
        lens.fill(shape, with: .color(.white.opacity(0.30 * strength)))
        lens.blendMode = .plusLighter
        lens.fill(shape, with: .linearGradient(Gradient(colors: [.white.opacity(0.20 * strength), .white.opacity(0.08 * strength)]),
                                               startPoint: CGPoint(x: 0, y: box.minY), endPoint: CGPoint(x: 0, y: box.maxY)))
        if lit > 0.01 { layer.fill(shape, with: .color(light.opacity(0.92 * lit))) }
        layer.stroke(shape, with: .color(.white.opacity(0.50 * strength)), lineWidth: 0.9 / max(0.3, scale))
        // A medallion never loses its symbol: engraved while the glass is still lit, pale once it has cooled.
        for item in block.items {
            guard let name = item.symbol else { continue }
            let glyph = Text(Image(systemName: name)).font(.system(size: item.symbolRect.width * 0.50, weight: .bold))
            let centre = CGPoint(x: item.symbolRect.midX, y: item.symbolRect.midY)
            layer.draw(layer.resolve(glyph.foregroundColor(.white.opacity(0.80 * strength * (1 - lit)))), at: centre, anchor: .center)
            if lit > 0.01 { layer.draw(layer.resolve(glyph.foregroundColor(engraving.opacity(lit))), at: centre, anchor: .center) }
        }
    }

    // MARK: The line being sung

    private func line(_ c: GraphicsContext, _ block: LyricSheetKit.Block) {
        let time = clock
        let highlight = settings.wordHighlight
        let timed = highlight != .none

        // Every piece of glass in the line, words and medallions together.
        var everything = Path()
        for item in block.items {
            everything.addPath(item.path)
            if item.symbol != nil { everything.addPath(Path(ellipseIn: item.symbolRect)) }
        }
        let bounds = everything.boundingRect

        // One soft shadow lifts the whole line off the cover.
        // It falls only around the glass, never behind it: glass that sat on its own shadow would turn grey.
        var around = c
        around.clip(to: everything, options: .inverse)
        around.drawLayer { layer in
            layer.addFilter(.blur(radius: block.size * 0.12)); layer.opacity = 0.40
            layer.fill(everything.offsetBy(dx: 0, dy: block.size * 0.085), with: .color(.black))
        }

        // What is lit, and how brightly it still glows.
        var settled = Path()
        var settledGlow = 0.0
        var pouring: [(shape: Path, edge: CGFloat, box: CGRect)] = []
        for item in block.items {
            let since = time.since(item.index)
            let progress = timed ? time.progress(item.index) : 1
            let sung = !timed || since >= 0
            guard sung else { continue }
            var shape = item.path
            if item.symbol != nil { shape.addPath(Path(ellipseIn: item.symbolRect)) }
            if timed, progress < 1, highlight == .sweep, !still {
                pouring.append((shape, item.span.minX + item.span.width * progress, item.span))
            } else {
                settled.addPath(shape)
                settledGlow = max(settledGlow, timed ? VisualLyricMotion.afterglow(sinceEnd: time.sinceEnd(item.index), still: still) : 0.45)
            }
        }
        // Light spills from lit glass onto the cover behind it.
        if !settled.isEmpty {
            c.drawLayer { layer in
                layer.blendMode = .plusLighter
                layer.addFilter(.blur(radius: block.size * (highlight == .glow ? 0.26 : 0.20)))
                layer.opacity = (highlight == .glow ? 0.62 : 0.44) * settledGlow
                layer.fill(settled, with: .color(StyleKit.mix(light, tint, 0.35)))
            }
        }
        for pour in pouring {
            c.drawLayer { layer in
                layer.blendMode = .plusLighter
                layer.addFilter(.blur(radius: block.size * 0.20)); layer.opacity = 0.50
                var part = layer
                part.clip(to: Path(CGRect(x: pour.box.minX - 6, y: pour.box.minY - 40, width: max(0, pour.edge - pour.box.minX + 6), height: pour.box.height + 80)))
                part.fill(pour.shape, with: .color(StyleKit.mix(light, tint, 0.35)))
            }
        }

        for item in block.items {
            let since = time.since(item.index)
            let progress = timed ? time.progress(item.index) : 1
            let sung = !timed || since >= 0
            let active = timed && sung && progress < 1
            var word = c
            if timed {
                let lift = VisualLyricMotion.lift(progress: progress, sinceEnd: time.sinceEnd(item.index), still: still) * motionAmount
                word.translateBy(x: 0, y: -block.size * 0.030 * lift)
            }
            // Where the light has reached: nil when the piece is empty or full.
            let edge: CGFloat? = active && highlight == .sweep && !still ? item.span.minX + item.span.width * progress : nil
            let lit: Double = sung ? (active && highlight == .sweep && !still ? progress : 1) : 0
            pane(word, item.path, lit: lit, edge: edge, top: bounds.minY, bottom: bounds.maxY, size: block.size)

            guard let name = item.symbol else { continue }
            let disc = Path(ellipseIn: item.symbolRect)
            pane(word, disc, lit: lit, edge: edge, top: item.symbolRect.minY, bottom: item.symbolRect.maxY, size: block.size)
            // The symbol takes the light when it reaches the medallion's centre, and then performs.
            let reached = sung && (edge.map { $0 >= item.symbolRect.midX } ?? true)
            let pose = timed ? SymbolGesture.gesture(for: name).pose(since: reached ? time.since(item.index) : -1, ambient: time.ambient, still: still)
                             : SymbolGesture.Pose()
            var mark = word
            mark.clip(to: disc)
            mark.translateBy(x: item.symbolRect.midX + pose.dx * block.size / 100, y: item.symbolRect.midY + pose.dy * block.size / 100)
            mark.rotate(by: .degrees(pose.degrees))
            mark.scaleBy(x: pose.scale, y: pose.scale)
            mark.opacity = pose.opacity
            let glyph = mark.resolve(Text(Image(systemName: name)).font(.system(size: item.symbolRect.width * 0.50, weight: .bold))
                .foregroundColor(reached ? engraving : .white.opacity(0.92)))
            mark.draw(glyph, at: .zero, anchor: .center)
        }
    }

    /// One piece of glass. `lit` is how much light is inside; `edge` is where the light has reached while it pours.
    private func pane(_ c: GraphicsContext, _ shape: Path, lit: Double, edge: CGFloat?, top: CGFloat, bottom: CGFloat, size: CGFloat) {
        let box = shape.boundingRect
        var inside = c
        inside.clip(to: shape)
        // Clear glass keeps the colour of what is behind it and makes it brighter and richer, the way a thick
        // lens does. Plain white would wash the cover out to grey.
        var lens = inside
        lens.blendMode = .overlay
        lens.fill(shape, with: .color(.white.opacity(0.34)))
        lens.blendMode = .plusLighter
        lens.fill(shape, with: .color(.white.opacity(body0)))
        inside.fill(shape, with: .linearGradient(Gradient(colors: [.white.opacity(0.20), .white.opacity(0.0)]),
                                                 startPoint: CGPoint(x: 0, y: box.minY), endPoint: CGPoint(x: 0, y: box.minY + box.height * 0.66)))
        if lit > 0 {
            var filled = inside
            if let edge { filled.clip(to: Path(CGRect(x: box.minX - 4, y: box.minY - 20, width: max(0, edge - box.minX + 4), height: box.height + 40))) }
            filled.fill(shape, with: .linearGradient(Gradient(colors: [.white, light, StyleKit.mix(light, tint, 0.16)]),
                                                     startPoint: CGPoint(x: 0, y: top), endPoint: CGPoint(x: 0, y: bottom)))
            // The front of the light is brighter than the light itself.
            if let edge, edge > box.minX - 8, edge < box.maxX + 8 {
                inside.drawLayer { layer in
                    layer.blendMode = .plusLighter
                    layer.addFilter(.blur(radius: size * 0.055))
                    layer.fill(Path(CGRect(x: edge - size * 0.045, y: box.minY - 10, width: size * 0.10, height: box.height + 20)), with: .color(.white))
                }
            }
        }
        // The polished edge: bright where the light meets it, a thin shade underneath.
        c.stroke(shape, with: .linearGradient(Gradient(stops: [.init(color: .white.opacity(0.95), location: 0), .init(color: .white.opacity(0.32), location: 0.5),
                                                              .init(color: .white.opacity(0.12), location: 1)]),
                                              startPoint: CGPoint(x: box.minX, y: box.minY), endPoint: CGPoint(x: box.maxX, y: box.maxY)),
                 lineWidth: max(1.2, size * 0.016))
        var under = c
        under.clip(to: shape)
        under.stroke(shape.offsetBy(dx: 0, dy: -size * 0.022), with: .color(.black.opacity(0.13)), lineWidth: size * 0.022)
    }
}
