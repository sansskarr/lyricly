import SwiftUI
import AppKit

/// Sleeve: the record itself is the hero. The album cover sits large and lit on the left, mirrored
/// in a dark polished surface, and the lyric runs beside it as a sheet. Symbols sit in the line in
/// the same ink as the words and perform their meaning as their word is sung.
struct SleeveScene: View {
    let previous: String
    let current: String
    let next: String
    let activeWord: Int
    let wordPosition: Double
    var wordBoundaries: [Double]? = nil
    var playbackTime: Double? = nil
    var artworkURL: URL? = nil
    var trackTitle: String = ""
    var trackArtist: String = ""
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

    private var ink: Color { Color(red: 1.0, green: 0.99, blue: 0.97) }
    private var tint: Color { StyleKit.mix(palette.accent, .white, 0.25) }
    private var rest: Double { contrast == .increased ? 0.58 : 0.38 }

    var body: some View {
        GeometryReader { geometry in
            let scale = min(geometry.size.width / 1200, geometry.size.height / 675)
            Canvas { context, size in
                var stage = context
                stage.translateBy(x: size.width / 2 - 600 * scale, y: size.height / 2 - 337.5 * scale)
                stage.scaleBy(x: scale, y: scale)
                if let cover = context.resolveSymbol(id: 0) { sleeve(stage, cover: cover) }
                lyric(stage)
            } symbols: {
                SleeveCover(url: artworkURL).frame(width: 380, height: 380).clipped().tag(0)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(current)
    }

    // MARK: The record

    private func sleeve(_ c: GraphicsContext, cover: GraphicsContext.ResolvedSymbol) {
        let time = clock
        // It hangs in the room rather than sitting on a page: a very slow float.
        let float = still ? 0 : sin(time.ambient * 0.55) * 3.5
        let rect = CGRect(x: 72, y: 112 + float, width: 380, height: 380)
        let shape = Path(roundedRect: rect, cornerRadius: 26, style: .continuous)
        c.drawLayer { layer in
            layer.addFilter(.blur(radius: 40)); layer.opacity = 0.66
            layer.fill(shape.offsetBy(dx: 0, dy: 32), with: .color(.black))
        }
        record(c, cover: cover, sleeve: rect)
        var art = c
        art.clip(to: shape)
        art.draw(cover, in: rect)
        // Lit from the upper left, falling off to the lower right.
        art.fill(shape, with: .linearGradient(Gradient(colors: [.white.opacity(0.20), .white.opacity(0), .black.opacity(0.18)]),
                                              startPoint: CGPoint(x: rect.minX, y: rect.minY), endPoint: CGPoint(x: rect.maxX, y: rect.maxY)))
        // As each line begins, light crosses the sleeve once.
        if !still, time.lineAge >= 0, time.lineAge < 1.1 {
            let travel = time.lineAge / 1.1
            let x = rect.minX - 160 + (rect.width + 320) * travel
            var band = Path()
            band.addLines([CGPoint(x: x, y: rect.minY), CGPoint(x: x + 110, y: rect.minY), CGPoint(x: x - 30, y: rect.maxY), CGPoint(x: x - 140, y: rect.maxY)])
            band.closeSubpath()
            art.fill(band, with: .linearGradient(Gradient(colors: [.white.opacity(0), .white.opacity(0.22 * sin(.pi * travel)), .white.opacity(0)]),
                                                 startPoint: CGPoint(x: x - 140, y: 0), endPoint: CGPoint(x: x + 110, y: 0)))
        }
        c.stroke(shape, with: .linearGradient(Gradient(colors: [.white.opacity(0.60), .white.opacity(0.08)]),
                                              startPoint: CGPoint(x: rect.minX, y: rect.minY), endPoint: CGPoint(x: rect.maxX, y: rect.maxY)), lineWidth: 1.4)

        // Its reflection in a dark, polished surface.
        var mirror = c
        mirror.clipToLayer { mask in
            mask.fill(Path(CGRect(x: rect.minX - 2, y: rect.maxY + 8, width: rect.width + 4, height: 104)), with: .linearGradient(
                Gradient(colors: [.black.opacity(0.36), .black.opacity(0)]), startPoint: CGPoint(x: 0, y: rect.maxY + 8), endPoint: CGPoint(x: 0, y: rect.maxY + 112)))
        }
        mirror.translateBy(x: 0, y: rect.maxY * 2 + 8)
        mirror.scaleBy(x: 1, y: -1)
        mirror.clip(to: shape)
        mirror.addFilter(.blur(radius: 3))
        mirror.draw(cover, in: rect)

        // The credit, set quietly beneath.
        if !trackTitle.isEmpty {
            c.draw(c.resolve(Text(trackTitle).font(.system(size: 23, weight: .bold)).foregroundColor(.white.opacity(0.96))),
                   in: CGRect(x: rect.minX + 2, y: 584, width: rect.width, height: 30))
        }
        if !trackArtist.isEmpty {
            c.draw(c.resolve(Text(trackArtist).font(.system(size: 18, weight: .medium)).foregroundColor(.white.opacity(0.62))),
                   in: CGRect(x: rect.minX + 2, y: 615, width: rect.width, height: 26))
        }
    }

    /// The record itself, half out of its sleeve and turning while the song plays. It stops when the music
    /// does, because it turns on the song's own clock. The light on it stays where the lamp is; only the
    /// label and the faint marks in the grooves go round.
    private func record(_ c: GraphicsContext, cover: GraphicsContext.ResolvedSymbol, sleeve rect: CGRect) {
        let radius: CGFloat = 172
        let centre = CGPoint(x: rect.maxX - 22, y: rect.midY)
        let turn = still ? 0.6 : clock.ambient * 2.2
        let disc = Path(ellipseIn: CGRect(x: centre.x - radius, y: centre.y - radius, width: radius * 2, height: radius * 2))
        c.drawLayer { layer in
            layer.addFilter(.blur(radius: 26)); layer.opacity = 0.60
            layer.fill(disc.offsetBy(dx: 6, dy: 22), with: .color(.black))
        }
        c.fill(disc, with: .radialGradient(Gradient(colors: [Color(white: 0.15), Color(white: 0.07), Color(white: 0.12), Color(white: 0.05)]),
                                           center: centre, startRadius: radius * 0.34, endRadius: radius))
        // Grooves: fine rings, a little uneven, as a pressed record is.
        for groove in 0..<26 {
            let r = radius * (0.40 + 0.57 * CGFloat(groove) / 25)
            c.stroke(Path(ellipseIn: CGRect(x: centre.x - r, y: centre.y - r, width: r * 2, height: r * 2)),
                     with: .color(.white.opacity(0.035 + 0.060 * StyleKit.hash(groove, 311))), lineWidth: 0.8)
        }
        // The gaps between songs turn with the record: a few slightly brighter rings broken into arcs.
        var turning = c
        turning.translateBy(x: centre.x, y: centre.y)
        turning.rotate(by: .radians(turn))
        for band in 0..<3 {
            let r = radius * (0.52 + 0.17 * CGFloat(band))
            var arc = Path()
            arc.addArc(center: .zero, radius: r, startAngle: .degrees(Double(band) * 70), endAngle: .degrees(Double(band) * 70 + 250), clockwise: false)
            turning.stroke(arc, with: .color(.white.opacity(0.07)), lineWidth: 1.6)
        }
        // The lamp's light lies across the vinyl in two soft fans and does not turn.
        var sheen = c
        sheen.clip(to: disc)
        sheen.blendMode = .plusLighter
        for side in [0.0, 180.0] {
            var fan = Path()
            fan.move(to: centre)
            fan.addArc(center: centre, radius: radius, startAngle: .degrees(-58 + side), endAngle: .degrees(-34 + side), clockwise: false)
            fan.closeSubpath()
            sheen.drawLayer { layer in
                layer.addFilter(.blur(radius: 9)); layer.opacity = 0.50
                layer.fill(fan, with: .radialGradient(Gradient(colors: [.white.opacity(0), .white.opacity(0.9), .white.opacity(0.25)]),
                                                      center: centre, startRadius: radius * 0.36, endRadius: radius))
            }
        }
        // The label is the cover again, small, going round.
        let label: CGFloat = radius * 0.335
        var paper = c
        paper.translateBy(x: centre.x, y: centre.y)
        paper.rotate(by: .radians(turn))
        paper.clip(to: Path(ellipseIn: CGRect(x: -label, y: -label, width: label * 2, height: label * 2)))
        paper.draw(cover, in: CGRect(x: -label, y: -label, width: label * 2, height: label * 2))
        paper.fill(Path(ellipseIn: CGRect(x: -label, y: -label, width: label * 2, height: label * 2)), with: .color(.black.opacity(0.12)))
        c.stroke(Path(ellipseIn: CGRect(x: centre.x - label, y: centre.y - label, width: label * 2, height: label * 2)), with: .color(.black.opacity(0.5)), lineWidth: 1.5)
        c.fill(Path(ellipseIn: CGRect(x: centre.x - 5, y: centre.y - 5, width: 10, height: 10)), with: .color(Color(white: 0.02)))
        c.stroke(Path(ellipseIn: CGRect(x: centre.x - 5, y: centre.y - 5, width: 10, height: 10)), with: .color(.white.opacity(0.25)), lineWidth: 1)
        c.stroke(disc, with: .linearGradient(Gradient(colors: [.white.opacity(0.42), .white.opacity(0.10)]),
                                             startPoint: CGPoint(x: centre.x, y: centre.y - radius), endPoint: CGPoint(x: centre.x, y: centre.y + radius)), lineWidth: 1.2)
    }

    // MARK: The lyric beside it

    private func set(_ line: String, size: CGFloat, maxRows: Int, withSymbols: Bool) -> LyricSheetKit.Block {
        let words = line.split(whereSeparator: \.isWhitespace).map(String.init)
        let marks = withSymbols && interprets ? VisualSymbolBook.symbols(in: words, semanticTags: semanticTags) : [:]
        return LyricSheetKit.block(line, font: { LyricSheetKit.face(typography, size: $0) }, size: size, maxWidth: 520, maxRows: maxRows,
                                   symbols: marks, symbolEm: 0.74, leading: true, leadingEm: 1.12, letterCase: settings.letterCase)
    }

    private func lyric(_ c: GraphicsContext) {
        let pointSize: CGFloat = (density == .monumental ? 96 : density == .compact ? 68 : 82) * settings.normalized.textScale
        let now = set(current, size: pointSize, maxRows: 4, withSymbols: true)
        guard !now.items.isEmpty else { return }
        // Neighbouring lines are set exactly as they are when sung, then drawn smaller, so nothing re-wraps mid-move.
        let usual: CGFloat = 0.50
        let showsContext = density != .monumental
        let before = showsContext ? set(previous, size: pointSize, maxRows: 4, withSymbols: true) : LyricSheetKit.Block()
        let after = showsContext ? set(next, size: pointSize, maxRows: 4, withSymbols: true) : LyricSheetKit.Block()
        let left: CGFloat = 640, centreY: CGFloat = 308
        let gap = now.size * 0.54
        // A long line above a long line would run off the top: both neighbours are set smaller instead.
        let room = max(40, centreY - now.height / 2 - gap - 26)
        let small = min(usual, room / max(1, before.height), room / max(1, after.height))
        let s = VisualLyricMotion.scroll(lineAge: clock.lineAge, still: still)
        let travel = now.height / 2 + gap + after.height * small / 2

        func quiet(_ block: LyricSheetKit.Block, y: CGFloat, scale: CGFloat, opacity: Double, blur: CGFloat) {
            guard opacity > 0.01, !block.items.isEmpty else { return }
            c.drawLayer { layer in
                if blur > 0.3 { layer.addFilter(.blur(radius: blur)) }
                layer.opacity = opacity
                layer.translateBy(x: left, y: y)
                layer.scaleBy(x: scale, y: scale)
                layer.fill(block.union, with: .color(ink))
                // Symbols stay with their words in the lines above and below.
                for item in block.items {
                    guard let name = item.symbol else { continue }
                    layer.draw(layer.resolve(Text(Image(systemName: name)).font(.system(size: block.size * 0.62, weight: .bold)).foregroundColor(ink)),
                               at: CGPoint(x: item.symbolRect.midX, y: item.symbolRect.midY), anchor: .center)
                }
            }
        }
        quiet(before, y: centreY - (now.height / 2 + gap + before.height * small / 2) * s, scale: small + (1 - small) * (1 - s),
              opacity: rest * 0.86 + (0.95 - rest * 0.86) * (1 - s), blur: 1.5 * s)
        quiet(after, y: centreY + now.height / 2 + gap + after.height * small / 2 + (1 - s) * (after.height * small + gap), scale: small,
              opacity: rest * 0.86 * s, blur: 1.5)

        var stage = c
        stage.translateBy(x: left, y: centreY + (1 - s) * travel)
        let grow = small + (1 - small) * s
        stage.scaleBy(x: grow, y: grow)
        line(stage, now)
    }

    private func line(_ c: GraphicsContext, _ block: LyricSheetKit.Block) {
        let time = clock
        let highlight = settings.wordHighlight
        let timed = highlight != .none
        for item in block.items {
            let since = time.since(item.index)
            let progress = timed ? time.progress(item.index) : 1
            let ended = time.sinceEnd(item.index)
            let sung = !timed || since >= 0
            let active = timed && sung && progress < 1
            // A word and its symbol are one unit: the same light crosses both.
            let span = item.span
            func shading(offset: CGFloat = 0) -> GraphicsContext.Shading {
                if !timed { return .color(ink.opacity(0.97)) }
                if active, highlight == .sweep, !still {
                    let edge = span.minX + span.width * progress - offset
                    let feather = max(16, span.width * 0.09)
                    return .linearGradient(Gradient(colors: [ink.opacity(0.98), ink.opacity(rest)]),
                                           startPoint: CGPoint(x: edge - feather, y: 0), endPoint: CGPoint(x: edge + feather, y: 0))
                }
                return .color(ink.opacity(sung ? 0.98 : rest))
            }
            var word = c
            if timed {
                let lift = VisualLyricMotion.lift(progress: progress, sinceEnd: ended, still: still) * motionAmount
                word.translateBy(x: 0, y: -block.size * 0.030 * lift)
            }
            if active, !still {
                word.drawLayer { layer in
                    layer.blendMode = .plusLighter
                    layer.addFilter(.blur(radius: block.size * (highlight == .glow ? 0.20 : 0.13)))
                    layer.opacity = (highlight == .glow ? 0.50 : 0.24) * sin(.pi * progress)
                    layer.fill(item.path, with: .color(highlight == .glow ? tint : ink))
                }
            }
            word.fill(item.path, with: shading())
            guard let name = item.symbol else { continue }
            // The symbol performs once its word has been sung through.
            let reached = sung && !active
            let pose = timed ? SymbolGesture.gesture(for: name).pose(since: reached ? max(0, ended) : -1, ambient: time.ambient, still: still)
                             : SymbolGesture.Pose()
            var mark = word
            mark.translateBy(x: item.symbolRect.midX + pose.dx * block.size / 100, y: item.symbolRect.midY + pose.dy * block.size / 100)
            mark.rotate(by: .degrees(pose.degrees))
            mark.scaleBy(x: pose.scale, y: pose.scale)
            mark.opacity = pose.opacity
            var glyph = mark.resolve(Text(Image(systemName: name)).font(.system(size: block.size * 0.62, weight: .bold)))
            glyph.shading = shading(offset: item.symbolRect.midX)
            if timed, ended >= 0, ended < 1.2, !still {
                // One breath of the album's colour as the symbol takes the light.
                mark.drawLayer { layer in
                    layer.blendMode = .plusLighter
                    layer.addFilter(.blur(radius: block.size * 0.15)); layer.opacity = 0.60 * exp(-ended * 3.0)
                    var glow = glyph; glow.shading = .color(tint)
                    layer.draw(glow, at: .zero, anchor: .center)
                }
            }
            mark.draw(glyph, at: .zero, anchor: .center)
        }
    }
}

/// The cover image itself: the listener's artwork, or the demo cover when a track has none.
private struct SleeveCover: View {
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
