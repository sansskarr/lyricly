import SwiftUI
import AppKit

/// How many letters of a word have been struck. Letters spread across the time the word is sung,
/// so the last key lands as the word ends.
enum TypeStrike {
    static func count(letters: Int, progress: Double) -> Int {
        guard letters > 0, progress.isFinite, progress > 0 else { return 0 }
        return min(letters, Int((progress * Double(letters)).rounded(.up)))
    }
}

/// A portable typewriter under a desk lamp. Each letter is struck as its word is sung, the important
/// word goes in the red half of the ribbon, the typebar flies up from the basket, the matching key
/// goes down, and the page feeds up for every new line.
struct TypewriterScene: View {
    let previous: String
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

    private let ink = Color(red: 0.10, green: 0.09, blue: 0.11)
    private var ribbon: Color { StyleKit.mix(StyleKit.turned(palette.accent, by: 0, saturation: 1.15, brightness: 0.82), .black, 0.12) }
    /// The machine's enamel takes the palette, the way portables came in a colour you chose.
    private var enamel: Color { StyleKit.mix(StyleKit.turned(palette.accent, by: 0, saturation: 0.95, brightness: 0.62), .black, 0.22) }
    private var enamelLight: Color { StyleKit.mix(enamel, .white, 0.30) }
    private var enamelDeep: Color { StyleKit.mix(enamel, .black, 0.55) }
    private let chromeLight = Color(white: 0.96), chromeMid = Color(white: 0.62), chromeDark = Color(white: 0.24)
    private static let keyRows = ["QWERTYUIOP", "ASDFGHJKL", "ZXCVBNM"]
    private let printPoint = CGPoint(x: 600, y: 398)

    var body: some View {
        GeometryReader { geometry in
            let scale = min(geometry.size.width / 1200, geometry.size.height / 675)
            Canvas { context, size in
                desk(context, size: size)
                var stage = context
                stage.translateBy(x: size.width / 2 - 600 * scale, y: size.height / 2 - 337.5 * scale)
                stage.scaleBy(x: scale, y: scale)
                scene(stage)
                lamp(context, size: size)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(current)
    }

    // MARK: Room

    private func desk(_ c: GraphicsContext, size: CGSize) {
        let full = Path(CGRect(origin: .zero, size: size))
        c.fill(full, with: .linearGradient(
            Gradient(colors: [Color(red: 0.115, green: 0.075, blue: 0.050), Color(red: 0.045, green: 0.030, blue: 0.022)]),
            startPoint: .zero, endPoint: CGPoint(x: size.width, y: size.height)))
        // Grain: long, faint, never repeating at a glance.
        for i in 0..<70 {
            let y = StyleKit.hash(i, 141) * size.height
            let x = StyleKit.hash(i, 142) * size.width * 0.8 - size.width * 0.1
            let length = size.width * (0.2 + StyleKit.hash(i, 143) * 0.5)
            c.fill(Path(CGRect(x: x, y: y, width: length, height: 1 + StyleKit.hash(i, 144) * 1.4)), with: .linearGradient(
                Gradient(colors: [.black.opacity(0), .black.opacity(0.16 + StyleKit.hash(i, 145) * 0.14), .black.opacity(0)]),
                startPoint: CGPoint(x: x, y: 0), endPoint: CGPoint(x: x + length, y: 0)))
        }
    }

    /// The desk lamp, last: a warm pool from the upper left and the dark it leaves everywhere else.
    private func lamp(_ c: GraphicsContext, size: CGSize) {
        let full = Path(CGRect(origin: .zero, size: size))
        var light = c
        light.blendMode = .plusLighter
        light.fill(full, with: .radialGradient(
            Gradient(colors: [Color(red: 1, green: 0.84, blue: 0.58).opacity(0.13), Color(red: 1, green: 0.84, blue: 0.58).opacity(0.04), .clear]),
            center: CGPoint(x: size.width * 0.36, y: size.height * 0.20), startRadius: 0, endRadius: max(size.width, size.height) * 0.70))
        c.fill(full, with: .radialGradient(
            Gradient(colors: [.clear, .black.opacity(0.30), .black.opacity(0.78)]), center: CGPoint(x: size.width * 0.46, y: size.height * 0.40),
            startRadius: min(size.width, size.height) * 0.42, endRadius: max(size.width, size.height) * 0.78))
    }

    // MARK: Type

    private static let hasTypewriterFace = NSFont(name: "AmericanTypewriter-Bold", size: 12) != nil
    private func font(_ size: CGFloat) -> Font {
        Self.hasTypewriterFace ? .custom("AmericanTypewriter-Bold", fixedSize: size)
            : .system(size: size, weight: .bold, design: .monospaced)
    }

    private struct Glyph { let text: String; let x: CGFloat; let row: Int; let word: Int; let letter: Int; let count: Int; let width: CGFloat }

    /// Rows of measured letters, centred on the page.
    private func set(_ line: String, size: CGFloat, maxWidth: CGFloat, in c: GraphicsContext) -> (glyphs: [Glyph], rows: Int, size: CGFloat) {
        let words = line.split(whereSeparator: \.isWhitespace).map { settings.letterCase.apply(String($0)) }
        guard !words.isEmpty else { return ([], 0, size) }
        var point = size
        for _ in 0..<8 {
            var widths: [String: CGFloat] = [:]
            func measure(_ text: String) -> CGFloat {
                if let hit = widths[text] { return hit }
                let value = StyleKit.textWidth(text, font: font(point), in: c)
                widths[text] = value
                return value
            }
            let space = point * 0.34
            // Scripts that shape across letters are struck a word at a time.
            let units: [[String]] = words.map { KineticPhrase.needsNativeShaping($0) ? [$0] : $0.map(String.init) }
            let wordWidths = units.map { $0.reduce(CGFloat.zero) { $0 + measure($1) } }
            let rows = StyleKit.balancedWrap(wordWidths, gap: space, limit: maxWidth)
            let widest = rows.map { row in row.reduce(CGFloat.zero) { $0 + wordWidths[$1] } + CGFloat(row.count - 1) * space }.max() ?? 0
            if rows.count > 2 || widest > maxWidth { point *= 0.88; continue }
            var glyphs: [Glyph] = []
            for (rowIndex, row) in rows.enumerated() {
                let width = row.reduce(CGFloat.zero) { $0 + wordWidths[$1] } + CGFloat(row.count - 1) * space
                var x = 600 - width / 2
                for index in row {
                    for (letter, text) in units[index].enumerated() {
                        let w = measure(text)
                        glyphs.append(Glyph(text: text, x: x, row: rowIndex, word: index, letter: letter, count: units[index].count, width: w))
                        x += w
                    }
                    x += space
                }
            }
            return (glyphs, rows.count, point)
        }
        return ([], 0, point)
    }

    // MARK: Scene

    private func scene(_ c: GraphicsContext) {
        let time = clock
        let words = current.split(whereSeparator: \.isWhitespace).map(String.init)
        let hero = words.count > 2 ? KineticPhrase.emphasis(words) : -1
        let leading: CGFloat = 80
        // The carriage return: the page jumps up one line as each lyric line begins.
        let feed = still ? 1 : StyleKit.ease((time.lineAge + 0.30) / 0.24)
        let typed = set(current, size: 58 * settings.normalized.textScale, maxWidth: 760, in: c)
        let baseY: CGFloat = typed.rows > 1 ? 246 : 318

        // Paper, a touch askew, rising out of the machine.
        var page = c
        page.translateBy(x: 600, y: 300); page.rotate(by: .degrees(-0.7)); page.translateBy(x: -600, y: -300)
        let sheet = CGRect(x: 146, y: -70, width: 908, height: 500)
        page.drawLayer { layer in
            layer.addFilter(.blur(radius: 30)); layer.opacity = 0.80
            layer.fill(Path(sheet.offsetBy(dx: 16, dy: 26)), with: .color(.black))
        }
        page.fill(Path(sheet), with: .linearGradient(
            Gradient(colors: [Color(red: 0.945, green: 0.922, blue: 0.868), Color(red: 0.885, green: 0.852, blue: 0.785)]),
            startPoint: CGPoint(x: sheet.minX, y: sheet.minY), endPoint: CGPoint(x: sheet.maxX, y: sheet.maxY)))
        // The sheet curls back round the platen: it darkens as it turns away, and at its two edges.
        page.fill(Path(sheet), with: .linearGradient(
            Gradient(stops: [.init(color: .black.opacity(0), location: 0), .init(color: .black.opacity(0), location: 0.70),
                             .init(color: .black.opacity(0.10), location: 0.90), .init(color: .black.opacity(0.34), location: 1)]),
            startPoint: CGPoint(x: 0, y: sheet.minY), endPoint: CGPoint(x: 0, y: sheet.maxY)))
        page.fill(Path(sheet), with: .linearGradient(
            Gradient(stops: [.init(color: .black.opacity(0.10), location: 0), .init(color: .black.opacity(0), location: 0.05),
                             .init(color: .black.opacity(0), location: 0.95), .init(color: .black.opacity(0.12), location: 1)]),
            startPoint: CGPoint(x: sheet.minX, y: 0), endPoint: CGPoint(x: sheet.maxX, y: 0)))
        for i in 0..<160 {
            let x = sheet.minX + StyleKit.hash(i, 81) * sheet.width, y = sheet.minY + StyleKit.hash(i, 82) * sheet.height
            let length = 4 + StyleKit.hash(i, 83) * 12, angle = StyleKit.hash(i, 84) * Double.pi
            page.stroke(Path { $0.move(to: CGPoint(x: x, y: y)); $0.addLine(to: CGPoint(x: x + cos(angle) * length, y: y + sin(angle) * length)) },
                        with: .color(.black.opacity(0.032)), lineWidth: 0.8)
        }
        var text = page
        text.clip(to: Path(sheet))
        text.translateBy(x: 0, y: (1 - feed) * leading)

        // Letterhead.
        let head = [trackTitle, trackArtist].filter { !$0.isEmpty }.joined(separator: " \u{2014} ")
        if !head.isEmpty {
            text.draw(StyleKit.text(String(head.prefix(54)), font: font(20), color: ink.opacity(0.52), in: text),
                      at: CGPoint(x: 600, y: 52), anchor: .center)
            text.stroke(Path { $0.move(to: CGPoint(x: 340, y: 78)); $0.addLine(to: CGPoint(x: 860, y: 78)) }, with: .color(ink.opacity(0.20)), lineWidth: 1.2)
        }
        // The line before stays on the page above, already dry.
        let earlier = set(previous, size: min(typed.size, 44), maxWidth: 760, in: c)
        for glyph in earlier.glyphs where earlier.rows == 1 {
            let y = baseY - leading + 2 + (StyleKit.hash(glyph.word * 40 + glyph.letter, 91) - 0.5) * 2.4
            text.draw(StyleKit.text(glyph.text, font: font(earlier.size), color: ink.opacity(0.40), in: text),
                      at: CGPoint(x: glyph.x, y: y), anchor: .leading)
        }

        // This line, struck letter by letter.
        var caret = CGPoint(x: typed.glyphs.first?.x ?? 600, y: baseY)
        var lastStruck = ""
        var freshest = Double.infinity
        for glyph in typed.glyphs {
            let progress = time.progress(glyph.word)
            let struck = still ? (time.since(glyph.word) >= 0 ? glyph.count : 0) : TypeStrike.count(letters: glyph.count, progress: progress)
            guard glyph.letter < struck else { continue }
            let seed = glyph.word * 40 + glyph.letter
            // Every slug sits a little differently and takes ink a little differently.
            let y = baseY + CGFloat(glyph.row) * leading + (StyleKit.hash(seed, 92) - 0.5) * 3.2
            let density = 0.80 + StyleKit.hash(seed, 93) * 0.20
            var slug = text
            slug.translateBy(x: glyph.x + glyph.width / 2, y: y)
            slug.rotate(by: .degrees((StyleKit.hash(seed, 94) - 0.5) * 1.8))
            let color = glyph.word == hero ? ribbon : ink
            let resolved = StyleKit.text(glyph.text, font: font(typed.size), color: color.opacity(density), in: slug)
            // The slug presses in: a thread of light on the lower edge, and ribbon bleed around the strike.
            var pressed = resolved; pressed.shading = .color(.white.opacity(0.55))
            slug.draw(pressed, at: CGPoint(x: 0.6, y: 1.1), anchor: .center)
            slug.drawLayer { layer in
                layer.addFilter(.blur(radius: 1.6)); layer.opacity = 0.35
                layer.draw(resolved, at: .zero, anchor: .center)
            }
            slug.draw(resolved, at: .zero, anchor: .center)
            caret = CGPoint(x: glyph.x + glyph.width, y: baseY + CGFloat(glyph.row) * leading)
            lastStruck = glyph.text
            if glyph.word == activeWord, progress > 0.001 {
                let wordLength = time.since(glyph.word) / progress
                freshest = min(freshest, time.since(glyph.word) - Double(glyph.letter) / Double(max(1, glyph.count)) * wordLength)
            }
        }
        let justStruck = !still && freshest < 0.075
        let carriage = (1 - feed) * leading

        machine(c, strike: justStruck ? CGPoint(x: caret.x - 14, y: caret.y + carriage + 6) : nil,
                lastStruck: justStruck ? lastStruck.uppercased() : "", typedCount: typed.glyphs.count)

        // The type guide rides at the next position and kicks with every strike.
        var guide = page
        guide.translateBy(x: caret.x + 18, y: caret.y + carriage - (justStruck ? 3 : 0))
        var bracket = Path()
        bracket.move(to: CGPoint(x: -19, y: -36)); bracket.addLine(to: CGPoint(x: -19, y: 22)); bracket.addLine(to: CGPoint(x: -7, y: 30))
        bracket.addLine(to: CGPoint(x: 7, y: 30)); bracket.addLine(to: CGPoint(x: 19, y: 22)); bracket.addLine(to: CGPoint(x: 19, y: -36))
        guide.stroke(bracket.offsetBy(dx: 2, dy: 4), with: .color(.black.opacity(0.28)), style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))
        guide.fill(Path(CGRect(x: -19, y: 6, width: 38, height: 6)), with: .color(ribbon.opacity(0.92)))
        guide.fill(Path(CGRect(x: -19, y: 0, width: 38, height: 6)), with: .color(ink.opacity(0.92)))
        guide.stroke(bracket, with: .linearGradient(Gradient(colors: [chromeLight, chromeMid, chromeDark]),
                                                    startPoint: CGPoint(x: -19, y: -36), endPoint: CGPoint(x: 19, y: 30)),
                     style: StrokeStyle(lineWidth: 3.6, lineCap: .round, lineJoin: .round))
    }

    private func chrome(_ rect: CGRect, vertical: Bool = true) -> GraphicsContext.Shading {
        .linearGradient(Gradient(stops: [.init(color: chromeLight, location: 0), .init(color: chromeMid, location: 0.42),
                                         .init(color: chromeDark, location: 0.58), .init(color: Color(white: 0.70), location: 1)]),
                        startPoint: CGPoint(x: rect.minX, y: rect.minY),
                        endPoint: vertical ? CGPoint(x: rect.minX, y: rect.maxY) : CGPoint(x: rect.maxX, y: rect.minY))
    }

    /// Everything in front of the page: scale, platen, body, basket, spools and keys.
    private func machine(_ c: GraphicsContext, strike: CGPoint?, lastStruck: String, typedCount: Int) {
        // The paper scale: a chrome rule with graduations, holding the sheet to the platen.
        let scale = CGRect(x: 112, y: 372, width: 976, height: 19)
        c.fill(Path(roundedRect: scale.offsetBy(dx: 0, dy: 5), cornerRadius: 3), with: .color(.black.opacity(0.35)))
        c.fill(Path(roundedRect: scale, cornerRadius: 3), with: chrome(scale))
        for tick in 0...80 {
            let x = scale.minX + 28 + CGFloat(tick) * (scale.width - 56) / 80
            let long = tick.isMultiple(of: 10), mid = tick.isMultiple(of: 5)
            c.fill(Path(CGRect(x: x - 0.5, y: scale.minY + 2, width: 1, height: long ? 9 : (mid ? 6.5 : 4))), with: .color(.black.opacity(0.62)))
            if long {
                c.draw(StyleKit.text("\(tick)", font: .system(size: 6.5, weight: .semibold), color: .black.opacity(0.62), in: c),
                       at: CGPoint(x: x, y: scale.maxY - 4.5), anchor: .center)
            }
        }
        for x in [330.0, 870.0] {
            let roller = CGRect(x: x - 24, y: 364, width: 48, height: 22)
            c.fill(Path(roundedRect: roller, cornerRadius: 7), with: .linearGradient(
                Gradient(colors: [Color(white: 0.24), Color(white: 0.02)]), startPoint: CGPoint(x: 0, y: roller.minY), endPoint: CGPoint(x: 0, y: roller.maxY)))
        }

        // The platen and its knobs.
        let platen = CGRect(x: 64, y: 392, width: 1072, height: 56)
        c.fill(Path(roundedRect: platen, cornerRadius: 8), with: .linearGradient(
            Gradient(stops: [.init(color: Color(white: 0.015), location: 0), .init(color: Color(white: 0.23), location: 0.20),
                             .init(color: Color(white: 0.09), location: 0.50), .init(color: .black, location: 1)]),
            startPoint: CGPoint(x: 0, y: platen.minY), endPoint: CGPoint(x: 0, y: platen.maxY)))
        c.fill(Path(CGRect(x: 90, y: platen.minY + 10, width: 1020, height: 1.6)), with: .linearGradient(
            Gradient(colors: [.white.opacity(0), .white.opacity(0.30), .white.opacity(0.10), .white.opacity(0)]),
            startPoint: CGPoint(x: 90, y: 0), endPoint: CGPoint(x: 1110, y: 0)))
        for side in [-1.0, 1.0] {
            let centre = CGPoint(x: 600 + side * 566, y: platen.midY)
            let knob = CGRect(x: centre.x - 28, y: centre.y - 40, width: 56, height: 80)
            c.fill(Path(roundedRect: knob, cornerRadius: 12), with: .linearGradient(
                Gradient(stops: [.init(color: Color(white: 0.02), location: 0), .init(color: Color(white: 0.26), location: 0.24),
                                 .init(color: Color(white: 0.07), location: 0.6), .init(color: .black, location: 1)]),
                startPoint: CGPoint(x: 0, y: knob.minY), endPoint: CGPoint(x: 0, y: knob.maxY)))
            // Knurling.
            for groove in 0..<9 {
                let y = knob.minY + 8 + CGFloat(groove) * 8
                c.fill(Path(CGRect(x: knob.minX + 3, y: y, width: knob.width - 6, height: 1.4)), with: .color(.black.opacity(0.55)))
            }
            let cap = CGRect(x: centre.x + side * 22 - 5, y: centre.y - 22, width: 10, height: 44)
            c.fill(Path(roundedRect: cap, cornerRadius: 4), with: chrome(cap))
        }
        // Carriage return lever: a chrome arm sweeping out to the left.
        var lever = Path()
        lever.move(to: CGPoint(x: 118, y: 388))
        lever.addCurve(to: CGPoint(x: 26, y: 318), control1: CGPoint(x: 86, y: 380), control2: CGPoint(x: 44, y: 356))
        c.stroke(lever.offsetBy(dx: 4, dy: 7), with: .color(.black.opacity(0.4)), style: StrokeStyle(lineWidth: 9, lineCap: .round))
        c.stroke(lever, with: .linearGradient(Gradient(colors: [chromeDark, chromeLight, chromeMid]),
                                              startPoint: CGPoint(x: 26, y: 318), endPoint: CGPoint(x: 118, y: 392)),
                 style: StrokeStyle(lineWidth: 8, lineCap: .round))
        c.stroke(lever, with: .color(.white.opacity(0.55)), style: StrokeStyle(lineWidth: 1.6, lineCap: .round))

        // The body: enamel in the palette's colour, lit from the upper left.
        var body = Path()
        body.move(to: CGPoint(x: -400, y: 900)); body.addLine(to: CGPoint(x: -400, y: 470))
        body.addCurve(to: CGPoint(x: 600, y: 440), control1: CGPoint(x: 60, y: 470), control2: CGPoint(x: 320, y: 440))
        body.addCurve(to: CGPoint(x: 1600, y: 470), control1: CGPoint(x: 880, y: 440), control2: CGPoint(x: 1140, y: 470))
        body.addLine(to: CGPoint(x: 1600, y: 900)); body.closeSubpath()
        c.drawLayer { layer in
            layer.addFilter(.blur(radius: 10)); layer.opacity = 0.7
            layer.fill(body.offsetBy(dx: 0, dy: -8), with: .color(.black))
        }
        c.fill(body, with: .linearGradient(
            Gradient(stops: [.init(color: enamelLight, location: 0), .init(color: enamel, location: 0.16),
                             .init(color: StyleKit.mix(enamel, .black, 0.22), location: 0.55), .init(color: enamelDeep, location: 1)]),
            startPoint: CGPoint(x: 0, y: 440), endPoint: CGPoint(x: 0, y: 675)))
        // A long highlight where the top of the cover rolls over.
        var sheen = c
        sheen.clip(to: body)
        sheen.drawLayer { layer in
            layer.blendMode = .plusLighter
            layer.addFilter(.blur(radius: 7)); layer.opacity = 0.50
            var edge = Path()
            edge.move(to: CGPoint(x: 40, y: 469))
            edge.addCurve(to: CGPoint(x: 600, y: 449), control1: CGPoint(x: 220, y: 464), control2: CGPoint(x: 400, y: 449))
            edge.addCurve(to: CGPoint(x: 1000, y: 460), control1: CGPoint(x: 760, y: 449), control2: CGPoint(x: 900, y: 455))
            layer.stroke(edge, with: .linearGradient(Gradient(colors: [.white.opacity(0), .white, .white.opacity(0)]),
                                                     startPoint: CGPoint(x: 40, y: 0), endPoint: CGPoint(x: 1000, y: 0)), lineWidth: 5)
        }

        // The type basket: a dark well with a fan of steel typebars.
        let well = Path(ellipseIn: CGRect(x: 600 - 232, y: 452 - 66, width: 464, height: 132))
        var basket = c
        basket.clip(to: Path(CGRect(x: 300, y: 452, width: 600, height: 90)))
        basket.fill(well, with: .linearGradient(Gradient(colors: [.black, Color(white: 0.085)]),
                                                startPoint: CGPoint(x: 0, y: 452), endPoint: CGPoint(x: 0, y: 518)))
        let bars = 43
        for bar in 0..<bars {
            let u = Double(bar) / Double(bars - 1)
            let angle = Double.pi * (0.06 + 0.88 * u)
            let outer = CGPoint(x: 600 - cos(angle) * 214, y: 452 + sin(angle) * 58)
            let inner = CGPoint(x: 600 - cos(angle) * 46, y: 452 + sin(angle) * 13)
            let bright = 0.34 + 0.40 * abs(sin(Double(bar) * 1.7)) * (0.5 + 0.5 * sin(angle))
            basket.stroke(Path { $0.move(to: outer); $0.addLine(to: inner) },
                          with: .linearGradient(Gradient(colors: [Color(white: bright * 0.5), Color(white: bright)]), startPoint: outer, endPoint: inner),
                          style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
        }
        basket.stroke(well, with: .linearGradient(Gradient(colors: [.black.opacity(0.9), enamelLight.opacity(0.7)]),
                                                  startPoint: CGPoint(x: 0, y: 452), endPoint: CGPoint(x: 0, y: 520)), lineWidth: 3)
        // The bar for this letter is in the air, at the paper.
        if let strike {
            let root = CGPoint(x: 600 + (strike.x - 600) * 0.10, y: 474)
            c.stroke(Path { $0.move(to: root); $0.addLine(to: strike) }, with: .color(.black.opacity(0.25)),
                     style: StrokeStyle(lineWidth: 9, lineCap: .round))
            c.stroke(Path { $0.move(to: root); $0.addLine(to: strike) },
                     with: .linearGradient(Gradient(colors: [chromeDark, chromeLight]), startPoint: root, endPoint: strike),
                     style: StrokeStyle(lineWidth: 4, lineCap: .round))
            c.fill(Path(roundedRect: CGRect(x: strike.x - 7, y: strike.y - 9, width: 14, height: 14), cornerRadius: 2), with: .color(chromeMid))
        }

        // Ribbon spools either side of the basket; they wind a little with every letter.
        for side in [-1.0, 1.0] {
            let centre = CGPoint(x: 600 + side * 322, y: 476)
            let r = 46.0
            c.fill(Path(ellipseIn: CGRect(x: centre.x - r - 2, y: centre.y - r * 0.5 + 6, width: r * 2 + 4, height: r)), with: .color(.black.opacity(0.45)))
            var spool = c
            spool.translateBy(x: centre.x, y: centre.y)
            spool.scaleBy(x: 1, y: 0.50)
            spool.fill(Path(ellipseIn: CGRect(x: -r, y: -r, width: r * 2, height: r * 2)), with: .linearGradient(
                Gradient(colors: [chromeLight, chromeMid, chromeDark]), startPoint: CGPoint(x: -r, y: -r), endPoint: CGPoint(x: r, y: r)))
            spool.fill(Path(ellipseIn: CGRect(x: -r * 0.80, y: -r * 0.80, width: r * 1.6, height: r * 1.6)), with: .color(Color(white: 0.05)))
            spool.fill(Path(ellipseIn: CGRect(x: -r * 0.55, y: -r * 0.55, width: r * 1.1, height: r * 1.1)), with: .color(ribbon.opacity(0.85)))
            spool.fill(Path(ellipseIn: CGRect(x: -r * 0.36, y: -r * 0.36, width: r * 0.72, height: r * 0.72)), with: .linearGradient(
                Gradient(colors: [chromeLight, chromeDark]), startPoint: CGPoint(x: -r * 0.3, y: -r * 0.3), endPoint: CGPoint(x: r * 0.3, y: r * 0.3)))
            spool.rotate(by: .degrees(Double(typedCount) * 11 * side))
            for hole in 0..<3 {
                let a = Double(hole) * 2 * .pi / 3
                spool.fill(Path(ellipseIn: CGRect(x: cos(a) * r * 0.20 - 3.4, y: sin(a) * r * 0.20 - 3.4, width: 6.8, height: 6.8)), with: .color(.black.opacity(0.8)))
            }
        }

        // A chrome trim line follows the roll of the cover and runs out behind the keys.
        var trim = Path()
        trim.move(to: CGPoint(x: -400, y: 566))
        trim.addCurve(to: CGPoint(x: 600, y: 548), control1: CGPoint(x: 60, y: 566), control2: CGPoint(x: 320, y: 548))
        trim.addCurve(to: CGPoint(x: 1600, y: 566), control1: CGPoint(x: 880, y: 548), control2: CGPoint(x: 1140, y: 566))
        c.stroke(trim.offsetBy(dx: 0, dy: 2.5), with: .color(.black.opacity(0.40)), lineWidth: 3)
        c.stroke(trim, with: .linearGradient(Gradient(colors: [chromeDark, chromeLight, chromeMid, chromeLight, chromeDark]),
                                             startPoint: CGPoint(x: 0, y: 0), endPoint: CGPoint(x: 1200, y: 0)), lineWidth: 3)
        c.stroke(trim.offsetBy(dx: 0, dy: -1), with: .color(.white.opacity(0.45)), lineWidth: 0.8)

        // The maker's plate.
        let plate = CGRect(x: 600 - 78, y: 536, width: 156, height: 24)
        c.fill(Path(roundedRect: plate.offsetBy(dx: 0, dy: 2), cornerRadius: 12), with: .color(.black.opacity(0.4)))
        c.fill(Path(roundedRect: plate, cornerRadius: 12), with: chrome(plate))
        c.draw(StyleKit.text("Lyricly", font: .system(size: 15, weight: .semibold, design: .serif).italic(), tracking: 1.5,
                             color: .black.opacity(0.72), in: c), at: CGPoint(x: plate.midX, y: plate.midY), anchor: .center)

        // Keys: glass tops in chrome rings on their stems, larger as they come toward us.
        for (row, letters) in Self.keyRows.enumerated() {
            let pitch = 78.0 + Double(row) * 4
            let r = 21.0 + Double(row) * 2.2
            let start = 600 - Double(letters.count - 1) * pitch / 2 + Double(row) * 12
            for (column, letter) in letters.enumerated() {
                let down = String(letter) == lastStruck
                let x = start + Double(column) * pitch
                let y = 598 + Double(row) * 50 + (down ? 6 : 0)
                // Stem and the shadow it throws on the enamel.
                c.fill(Path(ellipseIn: CGRect(x: x - r * 1.05, y: y - r * 0.55 + (down ? 6 : 14), width: r * 2.1, height: r * 1.35)), with: .color(.black.opacity(0.42)))
                c.fill(Path(CGRect(x: x - 3, y: y, width: 6, height: 26)), with: .color(Color(white: 0.10)))
                let ring = CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)
                c.fill(Path(ellipseIn: ring), with: .linearGradient(
                    Gradient(stops: [.init(color: chromeLight, location: 0), .init(color: chromeMid, location: 0.45),
                                     .init(color: chromeDark, location: 0.62), .init(color: Color(white: 0.78), location: 1)]),
                    startPoint: CGPoint(x: ring.minX, y: ring.minY), endPoint: CGPoint(x: ring.maxX, y: ring.maxY)))
                let glass = ring.insetBy(dx: r * 0.17, dy: r * 0.17)
                c.fill(Path(ellipseIn: glass), with: .radialGradient(
                    Gradient(colors: down ? [StyleKit.mix(ribbon, .white, 0.2), ribbon] : [Color(white: 0.17), Color(red: 0.035, green: 0.03, blue: 0.035)]),
                    center: CGPoint(x: x - r * 0.25, y: y - r * 0.3), startRadius: 0, endRadius: r * 1.1))
                c.draw(StyleKit.text(String(letter), font: .system(size: r * 0.78, weight: .semibold, design: .serif),
                                     color: Color(red: 0.96, green: 0.94, blue: 0.87), in: c), at: CGPoint(x: x, y: y + 0.5), anchor: .center)
                // The glass catches the lamp.
                var gleam = Path()
                gleam.addArc(center: CGPoint(x: x, y: y), radius: r * 0.64, startAngle: .degrees(200), endAngle: .degrees(285), clockwise: false)
                c.stroke(gleam, with: .color(.white.opacity(0.38)), style: StrokeStyle(lineWidth: 2, lineCap: .round))
            }
        }
    }
}
