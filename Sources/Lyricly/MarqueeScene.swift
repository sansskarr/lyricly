import SwiftUI
import AppKit

/// Timing for the marquee. Pure functions of the song clock.
enum MarqueeTiming {
    /// Letters go up one after another, each a beat behind the last.
    static func delay(letter: Int) -> Double { Double(letter) * 0.032 }
    /// 0 before a letter is hung, then a quick drop onto the rail with one small settle.
    static func hang(since: Double, letter: Int, still: Bool) -> Double {
        guard since.isFinite else { return 0 }
        let local = since - delay(letter: letter)
        guard local >= 0 else { return 0 }
        return still ? 1 : max(0.001, KineticPhrase.spring(local / 0.22))
    }
    /// Which bulbs lead the chase. Every third bulb is bright and the pattern walks round the frame.
    static func bulb(_ index: Int, clock: Double, flash: Double, still: Bool) -> Double {
        if still { return 0.82 }
        let step = Int((clock * 5.5).rounded(.down))
        let lead = ((index - step) % 3 + 3) % 3 == 0
        return min(1, (lead ? 1.0 : 0.34) + 0.5 * flash)
    }
}

/// A picture palace at night, seen from the pavement. The line goes up on the lit sign letter by
/// letter as it is sung, bulbs chase round the frame, neon traces the crest, the canopy blazes
/// underneath, and all of it runs down the wet street.
struct MarqueeScene: View {
    let current: String
    let activeWord: Int
    let wordPosition: Double
    var wordBoundaries: [Double]? = nil
    var playbackTime: Double? = nil
    var trackTitle: String = ""
    var trackArtist: String = ""
    var palette: StudioPalette = .album
    var settings: StudioSettings = StudioSettings()
    var motionAmount: Double = 1
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    private var still: Bool { systemReduceMotion || motionAmount == 0 }
    private var clock: SongClock { SongClock(playbackTime: playbackTime, boundaries: wordBoundaries, wordPosition: wordPosition, activeWord: activeWord) }

    private let warm = Color(red: 1.0, green: 0.85, blue: 0.56)
    private let hot = Color(red: 1.0, green: 0.96, blue: 0.86)
    private let brass = Color(red: 0.80, green: 0.60, blue: 0.30)
    private var neon: Color { StyleKit.turned(palette.accent, by: 0, saturation: 1.15, brightness: 1.1) }
    /// The second letter colour every marquee keeps in the box: the palette accent, deepened to read on a lit panel.
    private var showInk: Color { StyleKit.mix(StyleKit.turned(palette.accent, by: 0, saturation: 1.25, brightness: 0.80), .black, 0.08) }

    private struct Tile { let text: String; let x: CGFloat; let width: CGFloat; let row: Int; let word: Int; let letter: Int }

    // Fixed architecture on the 1200 × 675 stage.
    private let fascia = CGRect(x: 118, y: 112, width: 964, height: 350)
    private var panel: CGRect { fascia.insetBy(dx: 46, dy: 46) }
    private let pavement: CGFloat = 566

    var body: some View {
        GeometryReader { geometry in
            let scale = min(geometry.size.width / 1200, geometry.size.height / 675)
            Canvas { context, size in
                night(context, size: size)
                var stage = context
                stage.translateBy(x: size.width / 2 - 600 * scale, y: size.height / 2 - 337.5 * scale)
                stage.scaleBy(x: scale, y: scale)
                theatre(stage)
                // The lens: a last soft falloff over everything.
                context.fill(Path(CGRect(origin: .zero, size: size)), with: .radialGradient(
                    Gradient(colors: [.clear, .black.opacity(0.58)]), center: CGPoint(x: size.width / 2, y: size.height * 0.46),
                    startRadius: min(size.width, size.height) * 0.50, endRadius: max(size.width, size.height) * 0.72))
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(current)
    }

    private func night(_ c: GraphicsContext, size: CGSize) {
        let full = Path(CGRect(origin: .zero, size: size))
        c.fill(full, with: .color(Color(red: 0.030, green: 0.022, blue: 0.026)))
        // The whole frontage is lit by its own sign.
        c.fill(full, with: .radialGradient(Gradient(colors: [warm.opacity(0.34), warm.opacity(0.10), .clear]),
            center: CGPoint(x: size.width / 2, y: size.height * 0.44), startRadius: 0, endRadius: max(size.width, size.height) * 0.60))
    }

    private static let hasMarqueeFace = NSFont(name: "HelveticaNeue-CondensedBlack", size: 12) != nil
    private func font(_ size: CGFloat) -> Font {
        Self.hasMarqueeFace ? .custom("HelveticaNeue-CondensedBlack", fixedSize: size)
            : .system(size: size, weight: .black).width(.condensed)
    }

    /// Changeable letters on up to three rails, centred. Scripts that shape across letters go up a word at a time.
    private func set(in c: GraphicsContext, width: CGFloat, rowHeight: CGFloat) -> (tiles: [Tile], rows: Int, size: CGFloat) {
        let words = current.split(whereSeparator: \.isWhitespace).map(String.init)
        guard !words.isEmpty else { return ([], 0, rowHeight) }
        var size = rowHeight
        for _ in 0..<16 {
            var measured: [String: CGFloat] = [:]
            func measure(_ text: String) -> CGFloat {
                if let hit = measured[text] { return hit }
                let value = StyleKit.textWidth(text, font: font(size), in: c) + size * 0.05
                measured[text] = value
                return value
            }
            let units: [[String]] = words.map { KineticPhrase.needsNativeShaping($0) ? [$0] : $0.uppercased().map(String.init) }
            let wordWidths = units.map { $0.reduce(CGFloat.zero) { $0 + measure($1) } }
            let space = size * 0.30
            let rows = StyleKit.balancedWrap(wordWidths, gap: space, limit: width)
            let widest = rows.map { row in row.reduce(CGFloat.zero) { $0 + wordWidths[$1] } + CGFloat(row.count - 1) * space }.max() ?? 0
            let tallest: CGFloat = rows.count == 1 ? 132 : (rows.count == 2 ? 104 : 74)
            // Fewer rows may carry taller letters; nothing may overrun the panel.
            if rows.count > 3 || widest > width { size *= 0.90; continue }
            if size > tallest + 0.5 { size = tallest; continue }
            var tiles: [Tile] = []
            for (rowIndex, row) in rows.enumerated() {
                let total = row.reduce(CGFloat.zero) { $0 + wordWidths[$1] } + CGFloat(row.count - 1) * space
                var x = 600 - total / 2
                for index in row {
                    for (letter, text) in units[index].enumerated() {
                        let w = measure(text)
                        tiles.append(Tile(text: text, x: x, width: w, row: rowIndex, word: index, letter: letter))
                        x += w
                    }
                    x += space
                }
            }
            return (tiles, rows.count, size)
        }
        return ([], 0, size)
    }

    private func theatre(_ c: GraphicsContext) {
        let time = clock
        let beat = time.since(max(0, activeWord))
        let flash = still || beat < 0 ? 0 : exp(-beat * 7)
        frontage(c)
        crest(c, flash: flash)
        canopy(c)
        box(c)
        letters(c, time: time)
        bulbs(c, clock: time.ambient, flash: flash)
        street(c, flash: flash)
    }

    /// Fluted stone either side of the sign, picked out by its light.
    private func frontage(_ c: GraphicsContext) {
        for side in [-1.0, 1.0] {
            for flute in 0..<7 {
                let x = 600 + side * (520 + Double(flute) * 17)
                c.fill(Path(CGRect(x: x, y: -40, width: 9, height: pavement + 40)), with: .linearGradient(
                    Gradient(colors: [warm.opacity(0.0), warm.opacity(0.085 - Double(flute) * 0.010), warm.opacity(0.0)]),
                    startPoint: CGPoint(x: 0, y: 40), endPoint: CGPoint(x: 0, y: pavement)))
            }
        }
    }

    /// The stepped crest above the sign, outlined in neon, with the bill on a brass plate.
    private func crest(_ c: GraphicsContext, flash: Double) {
        let tiers: [CGRect] = [CGRect(x: 300, y: 76, width: 600, height: 38), CGRect(x: 392, y: 44, width: 416, height: 34),
                               CGRect(x: 478, y: 16, width: 244, height: 30)]
        var silhouette = Path()
        for tier in tiers { silhouette.addRect(tier) }
        c.fill(silhouette, with: .linearGradient(Gradient(colors: [Color(red: 0.16, green: 0.11, blue: 0.10), Color(red: 0.07, green: 0.05, blue: 0.05)]),
                                                 startPoint: CGPoint(x: 0, y: 16), endPoint: CGPoint(x: 0, y: 114)))
        // One continuous tube round the stepped outline.
        var tube = Path()
        tube.addLines([CGPoint(x: 300, y: 112), CGPoint(x: 300, y: 78), CGPoint(x: 392, y: 78), CGPoint(x: 392, y: 46), CGPoint(x: 478, y: 46), CGPoint(x: 478, y: 18),
                       CGPoint(x: 722, y: 18), CGPoint(x: 722, y: 46), CGPoint(x: 808, y: 46), CGPoint(x: 808, y: 78), CGPoint(x: 900, y: 78), CGPoint(x: 900, y: 112)])
        let hum = still ? 1 : 0.94 + 0.06 * sin(clock.ambient * 23)
        c.drawLayer { layer in
            layer.blendMode = .plusLighter
            layer.addFilter(.blur(radius: 22)); layer.opacity = (0.55 + 0.25 * flash) * hum
            layer.stroke(tube, with: .color(neon), style: StrokeStyle(lineWidth: 12, lineCap: .round, lineJoin: .round))
        }
        c.drawLayer { layer in
            layer.blendMode = .plusLighter
            layer.addFilter(.blur(radius: 5)); layer.opacity = 0.9 * hum
            layer.stroke(tube, with: .color(neon), style: StrokeStyle(lineWidth: 7, lineCap: .round, lineJoin: .round))
        }
        c.stroke(tube, with: .color(neon), style: StrokeStyle(lineWidth: 4.5, lineCap: .round, lineJoin: .round))
        c.stroke(tube, with: .color(.white.opacity(0.92)), style: StrokeStyle(lineWidth: 1.8, lineCap: .round, lineJoin: .round))
        // The bill.
        let bill = [trackTitle, trackArtist].filter { !$0.isEmpty }.joined(separator: "  \u{00B7}  ").uppercased()
        let text = StyleKit.text(bill.isEmpty ? "NOW SHOWING" : String(bill.prefix(38)),
                                 font: .system(size: 16, weight: .bold, design: .serif), tracking: 3, color: hot, in: c)
        let size = text.measure(in: CGSize(width: 560, height: 30))
        c.drawLayer { layer in
            layer.blendMode = .plusLighter
            layer.addFilter(.blur(radius: 6)); layer.opacity = 0.5
            layer.draw(text, at: CGPoint(x: 600, y: 96), anchor: .center)
        }
        c.draw(text, in: CGRect(x: 600 - size.width / 2, y: 96 - size.height / 2, width: size.width, height: size.height))
    }

    /// The underside of the canopy: rows of bulbs running back toward the doors.
    private func canopy(_ c: GraphicsContext) {
        let top = fascia.maxY - 6, bottom = top + 62
        var soffit = Path()
        soffit.addLines([CGPoint(x: fascia.minX + 8, y: top), CGPoint(x: fascia.maxX - 8, y: top),
                         CGPoint(x: fascia.maxX - 120, y: bottom), CGPoint(x: fascia.minX + 120, y: bottom)])
        soffit.closeSubpath()
        c.fill(soffit, with: .linearGradient(Gradient(colors: [Color(red: 0.52, green: 0.37, blue: 0.20), Color(red: 0.20, green: 0.13, blue: 0.08)]),
                                             startPoint: CGPoint(x: 0, y: top), endPoint: CGPoint(x: 0, y: bottom)))
        var glow = c
        glow.blendMode = .plusLighter
        for row in 0..<3 {
            let depth = (Double(row) + 0.5) / 3
            let y = top + (bottom - top) * (0.20 + depth * 0.66)
            let inset = 26 + 112 * (0.20 + depth * 0.66)
            let count = 19 - row * 2
            let r = 5.6 - depth * 2.0
            for i in 0..<count {
                let x = fascia.minX + inset + (fascia.width - inset * 2) * CGFloat(i) / CGFloat(count - 1)
                // A tight halo: each bulb stays its own point of light instead of smearing into its neighbours.
                glow.fill(Path(ellipseIn: CGRect(x: x - r * 3.2, y: y - r * 2.6, width: r * 6.4, height: r * 5.2)), with: .radialGradient(
                    Gradient(colors: [warm.opacity(0.85), warm.opacity(0.22), warm.opacity(0)]), center: CGPoint(x: x, y: y), startRadius: 0, endRadius: r * 3.2))
                c.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r * 0.8, width: r * 2, height: r * 1.6)), with: .radialGradient(
                    Gradient(colors: [.white, hot, warm]), center: CGPoint(x: x, y: y), startRadius: 0, endRadius: r))
            }
        }
        // The light it throws down onto the entrance.
        c.drawLayer { layer in
            layer.blendMode = .plusLighter
            layer.addFilter(.blur(radius: 30)); layer.opacity = 0.55
            var fall = Path()
            fall.addLines([CGPoint(x: fascia.minX + 110, y: bottom - 6), CGPoint(x: fascia.maxX - 110, y: bottom - 6),
                           CGPoint(x: fascia.maxX - 20, y: pavement + 10), CGPoint(x: fascia.minX + 20, y: pavement + 10)])
            fall.closeSubpath()
            layer.fill(fall, with: .linearGradient(Gradient(colors: [warm.opacity(0.75), warm.opacity(0.10)]),
                                                   startPoint: CGPoint(x: 0, y: bottom), endPoint: CGPoint(x: 0, y: pavement)))
        }
    }

    /// The sign itself: a deep bronze frame with a brass lip, and the lit acrylic panel.
    private func box(_ c: GraphicsContext) {
        c.drawLayer { layer in
            layer.addFilter(.blur(radius: 26)); layer.opacity = 0.85
            layer.fill(Path(roundedRect: fascia.offsetBy(dx: 0, dy: 18), cornerRadius: 18), with: .color(.black))
        }
        let body = Path(roundedRect: fascia, cornerRadius: 18)
        c.fill(body, with: .linearGradient(
            Gradient(stops: [.init(color: Color(red: 0.30, green: 0.20, blue: 0.12), location: 0), .init(color: Color(red: 0.15, green: 0.10, blue: 0.07), location: 0.5),
                             .init(color: Color(red: 0.07, green: 0.05, blue: 0.04), location: 1)]),
            startPoint: CGPoint(x: 0, y: fascia.minY), endPoint: CGPoint(x: 0, y: fascia.maxY)))
        // Brass lips: one round the outside, one round the panel. Bright above, dark below.
        for (rect, radius, width) in [(fascia.insetBy(dx: 2.5, dy: 2.5), 16.0, 3.0), (panel.insetBy(dx: -7, dy: -7), 9.0, 5.0)] {
            c.stroke(Path(roundedRect: rect, cornerRadius: radius), with: .linearGradient(
                Gradient(stops: [.init(color: Color(red: 1.0, green: 0.90, blue: 0.62), location: 0), .init(color: brass, location: 0.35),
                                 .init(color: Color(red: 0.32, green: 0.22, blue: 0.10), location: 1)]),
                startPoint: CGPoint(x: rect.minX, y: rect.minY), endPoint: CGPoint(x: rect.maxX, y: rect.maxY)), lineWidth: width)
        }
        // Acrylic over fluorescent tubes: bright, warm, slightly uneven.
        c.drawLayer { layer in
            layer.blendMode = .plusLighter
            layer.addFilter(.blur(radius: 40)); layer.opacity = 0.60
            layer.fill(Path(roundedRect: panel, cornerRadius: 5), with: .color(warm))
        }
        c.fill(Path(roundedRect: panel, cornerRadius: 5), with: .linearGradient(
            Gradient(colors: [Color(red: 1.0, green: 0.985, blue: 0.93), Color(red: 0.995, green: 0.95, blue: 0.84)]),
            startPoint: CGPoint(x: 0, y: panel.minY), endPoint: CGPoint(x: 0, y: panel.maxY)))
        for tube in 0..<8 {
            let x = panel.minX + panel.width * (CGFloat(tube) + 0.5) / 8
            c.fill(Path(CGRect(x: x - 40, y: panel.minY, width: 80, height: panel.height)), with: .linearGradient(
                Gradient(colors: [.white.opacity(0), .white.opacity(0.26), .white.opacity(0)]),
                startPoint: CGPoint(x: x - 40, y: 0), endPoint: CGPoint(x: x + 40, y: 0)))
        }
        // Three sheets of acrylic, butted together.
        for seam in [1.0, 2.0] {
            let x = panel.minX + panel.width * seam / 3
            c.fill(Path(CGRect(x: x, y: panel.minY + 2, width: 1, height: panel.height - 4)), with: .color(.black.opacity(0.10)))
            c.fill(Path(CGRect(x: x + 1, y: panel.minY + 2, width: 1, height: panel.height - 4)), with: .color(.white.opacity(0.55)))
        }
        // The panel sits back in its frame.
        c.stroke(Path(roundedRect: panel.insetBy(dx: 2, dy: 2), cornerRadius: 4), with: .linearGradient(
            Gradient(colors: [.black.opacity(0.34), .black.opacity(0.04)]), startPoint: CGPoint(x: 0, y: panel.minY), endPoint: CGPoint(x: 0, y: panel.minY + 40)), lineWidth: 6)
    }

    private func letters(_ c: GraphicsContext, time: SongClock) {
        let layout = set(in: c, width: panel.width - 64, rowHeight: 132 * settings.normalized.textScale)
        let rails = max(1, layout.rows)
        let band = panel.insetBy(dx: 0, dy: 10)
        let pitch = band.height / CGFloat(rails)
        for rail in 0..<rails {
            let y = band.minY + pitch * (CGFloat(rail) + 0.5) + layout.size * 0.40
            c.fill(Path(CGRect(x: panel.minX + 8, y: y, width: panel.width - 16, height: 2.2)), with: .color(.black.opacity(0.13)))
            c.fill(Path(CGRect(x: panel.minX + 8, y: y + 2.2, width: panel.width - 16, height: 1)), with: .color(.white.opacity(0.7)))
        }
        let words = current.split(whereSeparator: \.isWhitespace).map(String.init)
        let hero = words.count > 2 ? KineticPhrase.emphasis(words) : -1
        for tile in layout.tiles {
            let hang = MarqueeTiming.hang(since: time.since(tile.word), letter: tile.letter, still: still)
            guard hang > 0 else { continue }
            let seed = tile.word * 53 + tile.letter
            let centre = band.minY + pitch * (CGFloat(tile.row) + 0.5)
            var letter = c
            letter.opacity = min(1, hang * 4)
            // Hung by hand: no two letters sit quite alike.
            letter.translateBy(x: tile.x + tile.width / 2, y: centre - (1 - hang) * 22 + (StyleKit.hash(seed, 121) - 0.5) * 2.4)
            letter.rotate(by: .degrees((StyleKit.hash(seed, 122) - 0.5) * 1.8 + (1 - hang) * 7))
            let showing = tile.word == activeWord || tile.word == hero
            var resolved = StyleKit.text(tile.text, font: font(layout.size), color: nil, in: letter)
            // Moulded plastic: a little lighter where the panel's light wraps the top edge.
            resolved.shading = showing
                ? .linearGradient(Gradient(colors: [StyleKit.mix(showInk, .white, 0.16), showInk, StyleKit.mix(showInk, .black, 0.28)]),
                                  startPoint: CGPoint(x: 0, y: -layout.size * 0.45), endPoint: CGPoint(x: 0, y: layout.size * 0.45))
                : .linearGradient(Gradient(colors: [Color(red: 0.20, green: 0.18, blue: 0.17), Color(red: 0.06, green: 0.055, blue: 0.055)]),
                                  startPoint: CGPoint(x: 0, y: -layout.size * 0.45), endPoint: CGPoint(x: 0, y: layout.size * 0.45))
            // It stands off the acrylic and throws a soft shadow down.
            var shadow = letter
            shadow.opacity *= 0.24
            shadow.addFilter(.blur(radius: 3))
            var dark = resolved; dark.shading = .color(.black)
            shadow.draw(dark, at: CGPoint(x: 2, y: 5), anchor: .center)
            letter.draw(resolved, at: .zero, anchor: .center)
        }
    }

    private func bulbs(_ c: GraphicsContext, clock: Double, flash: Double) {
        let track = fascia.insetBy(dx: 22, dy: 22)
        let across = 27, down = 9
        var points: [CGPoint] = []
        for i in 0..<across { points.append(CGPoint(x: track.minX + track.width * CGFloat(i) / CGFloat(across), y: track.minY)) }
        for i in 0..<down { points.append(CGPoint(x: track.maxX, y: track.minY + track.height * CGFloat(i) / CGFloat(down))) }
        for i in 0..<across { points.append(CGPoint(x: track.maxX - track.width * CGFloat(i) / CGFloat(across), y: track.maxY)) }
        for i in 0..<down { points.append(CGPoint(x: track.minX, y: track.maxY - track.height * CGFloat(i) / CGFloat(down))) }
        var glow = c
        glow.blendMode = .plusLighter
        for (index, point) in points.enumerated() {
            let level = MarqueeTiming.bulb(index, clock: clock, flash: flash, still: still)
            // Brass cup, halo, glass.
            c.fill(Path(ellipseIn: CGRect(x: point.x - 10.5, y: point.y - 10.5, width: 21, height: 21)), with: .radialGradient(
                Gradient(colors: [Color(red: 0.34, green: 0.24, blue: 0.12), Color(red: 0.05, green: 0.035, blue: 0.03)]),
                center: CGPoint(x: point.x - 2, y: point.y - 3), startRadius: 0, endRadius: 12))
            glow.fill(Path(ellipseIn: CGRect(x: point.x - 34, y: point.y - 34, width: 68, height: 68)), with: .radialGradient(
                Gradient(colors: [warm.opacity(0.70 * level), warm.opacity(0.18 * level), warm.opacity(0)]),
                center: point, startRadius: 0, endRadius: 34))
            c.fill(Path(ellipseIn: CGRect(x: point.x - 7.5, y: point.y - 7.5, width: 15, height: 15)), with: .radialGradient(
                Gradient(colors: [.white.opacity(0.40 + 0.60 * level), warm.opacity(0.35 + 0.65 * level), Color(red: 0.62, green: 0.36, blue: 0.12)]),
                center: CGPoint(x: point.x - 1.5, y: point.y - 2), startRadius: 0, endRadius: 9))
            // The bulbs leading the chase flare through the lens.
            if level > 0.95 {
                for (dx, dy) in [(15.0, 0.0), (0.0, 15.0)] {
                    glow.stroke(Path { $0.move(to: CGPoint(x: point.x - dx, y: point.y - dy)); $0.addLine(to: CGPoint(x: point.x + dx, y: point.y + dy)) },
                                with: .linearGradient(Gradient(colors: [hot.opacity(0), hot.opacity(0.85), hot.opacity(0)]),
                                                      startPoint: CGPoint(x: point.x - dx, y: point.y - dy), endPoint: CGPoint(x: point.x + dx, y: point.y + dy)),
                                lineWidth: 1.3)
                }
            }
        }
    }

    /// Wet asphalt: everything above runs down it in long, broken streaks.
    private func street(_ c: GraphicsContext, flash: Double) {
        var ground = c
        ground.clip(to: Path(CGRect(x: -800, y: pavement, width: 2800, height: 400)))
        ground.fill(Path(CGRect(x: -800, y: pavement, width: 2800, height: 400)), with: .linearGradient(
            Gradient(colors: [Color(red: 0.035, green: 0.026, blue: 0.028), .black]), startPoint: CGPoint(x: 0, y: pavement), endPoint: CGPoint(x: 0, y: 675)))
        // The lit panel.
        ground.drawLayer { layer in
            layer.blendMode = .plusLighter
            layer.addFilter(.blur(radius: 20)); layer.opacity = 0.62
            layer.fill(Path(CGRect(x: panel.minX + 40, y: pavement + 6, width: panel.width - 80, height: 120)), with: .linearGradient(
                Gradient(colors: [warm.opacity(0.95), warm.opacity(0)]), startPoint: CGPoint(x: 0, y: pavement), endPoint: CGPoint(x: 0, y: pavement + 120)))
        }
        // The canopy bulbs, each a streak: no two the same length, width or strength.
        ground.drawLayer { layer in
            layer.blendMode = .plusLighter
            layer.addFilter(.blur(radius: 3.4))
            for i in 0..<26 {
                let x = fascia.minX + 70 + (fascia.width - 140) * CGFloat(StyleKit.hash(i, 131))
                let length = 34 + StyleKit.hash(i, 132) * 86
                let width = 1.6 + StyleKit.hash(i, 136) * 5.0
                let strength = 0.30 + StyleKit.hash(i, 137) * 0.60
                layer.fill(Path(roundedRect: CGRect(x: x - width / 2, y: pavement + 3, width: width, height: length), cornerRadius: width / 2), with: .linearGradient(
                    Gradient(colors: [hot.opacity(strength), hot.opacity(0)]), startPoint: CGPoint(x: 0, y: pavement), endPoint: CGPoint(x: 0, y: pavement + length)))
            }
        }
        // The crest's neon, further down and fainter.
        ground.drawLayer { layer in
            layer.blendMode = .plusLighter
            layer.addFilter(.blur(radius: 34)); layer.opacity = 0.20 + 0.10 * flash
            layer.fill(Path(ellipseIn: CGRect(x: 330, y: pavement + 50, width: 540, height: 90)), with: .color(neon))
        }
        // Ripples in the standing water break the reflections up.
        for i in 0..<16 {
            let y = pavement + 8 + StyleKit.hash(i, 133) * 96
            let x = 140 + StyleKit.hash(i, 134) * 820
            let w = 60 + StyleKit.hash(i, 135) * 190
            ground.fill(Path(CGRect(x: x, y: y, width: w, height: 1.6)), with: .linearGradient(
                Gradient(colors: [.black.opacity(0), .black.opacity(0.55), .black.opacity(0)]), startPoint: CGPoint(x: x, y: 0), endPoint: CGPoint(x: x + w, y: 0)))
        }
        // The kerb catches a line of light.
        c.fill(Path(CGRect(x: -800, y: pavement - 1, width: 2800, height: 2)), with: .linearGradient(
            Gradient(colors: [warm.opacity(0), warm.opacity(0.42), warm.opacity(0)]), startPoint: CGPoint(x: 80, y: 0), endPoint: CGPoint(x: 1120, y: 0)))
    }
}
