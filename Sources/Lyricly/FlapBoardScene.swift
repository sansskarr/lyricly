import SwiftUI
import AppKit

/// Timing for one split-flap cell. A cell rests blank, then tumbles through a few
/// intermediate characters and lands on its letter just after its word is sung.
enum FlapTiming {
    static let step = 0.07
    /// Intermediate flips before a cell lands; deterministic per cell.
    static func flips(cell: Int) -> Int { 2 + (cell &* 31 &+ 7) % 3 }
    /// Each letter in a word starts a beat after the one before it.
    static func delay(letter: Int) -> Double { Double(letter) * 0.028 }

    /// The settled character index (0 = blank … flips = target) and the progress of the flip in flight.
    static func state(since: Double, cell: Int, letter: Int, still: Bool) -> (shown: Int, progress: Double, total: Int) {
        let total = flips(cell: cell)
        guard since.isFinite else { return (0, 0, total) }
        if still { return (since >= 0 ? total : 0, 0, total) }
        let local = since - delay(letter: letter)
        guard local > 0 else { return (0, 0, total) }
        let stepped = local / step
        guard stepped < Double(total) else { return (total, 0, total) }
        return (Int(stepped), stepped - floor(stepped), total)
    }
}

/// The lyric on a split-flap departures board. Every line works: no word needs a matching picture.
///
/// Almost all of a departures board is still at any moment: the room, the housing, the header, and every
/// flap that is not turning. Drawing all of it sixty times a second was most of what this style cost, so
/// it is drawn in two layers. The still layer is everything at rest; it is kept as one picture and redrawn
/// only when a flap lands or the lit word changes. The moving layer draws only the flaps in flight.
struct FlapBoardScene: View {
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

    private func since(_ word: Int) -> Double {
        if let time = playbackTime, time.isFinite, let bounds = wordBoundaries,
           bounds.indices.contains(word), bounds[word].isFinite { return time - bounds[word] }
        guard wordPosition.isFinite else { return -1 }
        return (wordPosition - Double(word)) * 0.45
    }

    var body: some View {
        let plan = FlapBoardPainter.plan(for: current)
        // Where every flap is right now.
        let flaps: [Int: FlapBoardPainter.Flap] = Dictionary(uniqueKeysWithValues: plan.cells.map { cell in
            let index = cell.row * plan.columns + cell.column
            let state = FlapTiming.state(since: since(cell.word), cell: index, letter: cell.letter, still: still)
            return (index, FlapBoardPainter.Flap(shown: state.shown, progress: state.progress, total: state.total,
                                                 lit: cell.word == activeWord && state.shown >= state.total))
        })
        let focusRow = plan.cells.last { $0.word <= activeWord }?.row ?? 0
        let moving = FlapBoardPainter(current: current, palette: palette, trackTitle: trackTitle, trackArtist: trackArtist,
                                      flaps: flaps, focusRow: focusRow)
        ZStack {
            FlapBoardStill(painter: moving.atRest)
                .equatable()
            // Each word that lands is answered by the hall: the board's light on the floor swells and settles.
            let landing = still ? 0 : exp(-max(0, since(max(0, activeWord)) - 0.25) * 3.2) * (since(max(0, activeWord)) > 0.25 ? 1 : 0)
            if moving.flaps.values.contains(where: { $0.progress > 0 }) || landing > 0.03 {
                GeometryReader { geometry in
                    let scale = min(geometry.size.width / 1200, geometry.size.height / 675)
                    Canvas { context, size in
                        var stage = context
                        stage.translateBy(x: size.width / 2 - 600 * scale, y: size.height / 2 - 337.5 * scale)
                        stage.scaleBy(x: scale, y: scale)
                        moving.board(stage, pass: .moving)
                        if landing > 0.03 {
                            stage.drawLayer { layer in
                                layer.blendMode = .plusLighter
                                layer.addFilter(.blur(radius: 44)); layer.opacity = 0.30 * landing
                                layer.fill(Path(ellipseIn: CGRect(x: 210, y: 600, width: 780, height: 90)), with: .color(palette.accent))
                            }
                        }
                    }
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(current)
    }
}

/// Everything on the board that is not turning, as one kept picture.
private struct FlapBoardStill: View, Equatable {
    let painter: FlapBoardPainter

    var body: some View {
        GeometryReader { geometry in
            let scale = min(geometry.size.width / 1200, geometry.size.height / 675)
            Canvas { context, size in
                painter.room(context, size: size)
                var stage = context
                stage.translateBy(x: size.width / 2 - 600 * scale, y: size.height / 2 - 337.5 * scale)
                stage.scaleBy(x: scale, y: scale)
                painter.board(stage, pass: .still)
            }
        }
        .drawingGroup(opaque: true)
    }
}

/// Draws the board from a description of where every flap is. Two descriptions that are equal draw the
/// same picture, which is what lets the still layer be kept.
@MainActor struct FlapBoardPainter: Equatable {
    struct Flap: Equatable { var shown: Int; var progress: Double; var total: Int; var lit: Bool }
    enum Pass { case still, moving }
    struct Cell: Equatable { let text: String; let word: Int; let letter: Int; let row: Int; let column: Int; let span: Int }
    struct Plan { let cells: [Cell]; let columns: Int }

    let current: String
    let palette: StudioPalette
    let trackTitle: String
    let trackArtist: String
    var flaps: [Int: Flap]
    var focusRow: Int

    /// The same board with every flap at rest on the letter it last showed.
    var atRest: FlapBoardPainter {
        var copy = self
        copy.flaps = flaps.mapValues { Flap(shown: $0.shown, progress: 0, total: $0.total, lit: $0.lit) }
        return copy
    }

    private static let alphabet = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789")
    private static var plans: [String: Plan] = [:]

    /// Choose the widest flaps that keep the line within four rows. Kept per line: it is asked for every frame.
    static func plan(for line: String) -> Plan {
        if let kept = plans[line] { return kept }
        let words = line.split(whereSeparator: \.isWhitespace).map(String.init)
        let native = words.contains(where: KineticPhrase.needsNativeShaping)
        // A word longer than the board is wide would lose its end, so the board is at least as wide as the longest.
        let longest = words.filter { !KineticPhrase.needsNativeShaping($0) }.map(\.count).max() ?? 0
        var columns = min(30, max(14, longest))
        var cells = layout(line, columns: columns)
        // Wide flaps hold whole words; they are given more rows before the flaps are made any smaller.
        let rowsAllowed = native ? 4 : 3, widest = native ? 20 : 30
        while (cells.map(\.row).max() ?? 0) > rowsAllowed, columns < widest { columns += 2; cells = layout(line, columns: columns) }
        let plan = Plan(cells: cells, columns: columns)
        if plans.count > 48 { plans.removeAll(keepingCapacity: true) }
        plans[line] = plan
        return plan
    }

    private var amber: Color { palette.accent }
    private var ivory: Color { Color(red: 0.96, green: 0.94, blue: 0.88) }

    func room(_ c: GraphicsContext, size: CGSize) {
        let shadow = NSColor(palette.shadow).usingColorSpace(.deviceRGB) ?? .black
        let base = Color(nsColor: shadow.blended(withFraction: 0.80, of: .black) ?? .black)
        c.fill(Path(CGRect(origin: .zero, size: size)), with: .color(base))
        // A concourse at night: one soft pool of light from above the board.
        c.fill(Path(CGRect(origin: .zero, size: size)), with: .radialGradient(
            Gradient(colors: [palette.accent.opacity(0.16), .clear]), center: CGPoint(x: size.width / 2, y: size.height * 0.08),
            startRadius: 0, endRadius: max(size.width, size.height) * 0.62))
        c.fill(Path(CGRect(origin: .zero, size: size)), with: .radialGradient(
            Gradient(colors: [.clear, .black.opacity(0.66)]), center: CGPoint(x: size.width / 2, y: size.height * 0.45),
            startRadius: min(size.width, size.height) * 0.42, endRadius: max(size.width, size.height) * 0.74))
    }

    /// Latin lyrics get a flap per letter. Scripts that shape across letters keep whole words on one wide flap.
    private static func layout(_ line: String, columns: Int) -> [Cell] {
        let words = line.split(whereSeparator: \.isWhitespace).map(String.init)
        // While the music plays without words the board shows three marks, centred on the middle row with a
        // flap between each, the way a board shows that it is working rather than broken.
        if !words.isEmpty, words.allSatisfy({ $0 == "\u{25CF}" }) {
            let span = words.count * 2 - 1
            let start = max(0, (columns - span) / 2)
            return words.indices.map { Cell(text: words[$0], word: $0, letter: 0, row: 1, column: start + $0 * 2, span: 1) }
        }
        var cells: [Cell] = []
        var row = 0, column = 0
        for (index, word) in words.enumerated() {
            let native = KineticPhrase.needsNativeShaping(word)
            let letters = native ? [word] : word.uppercased().map(String.init)
            let length = native ? max(2, Int((Double(word.count) * 0.62).rounded(.up)) + 1) : letters.count
            if column > 0, column + length > columns { row += 1; column = 0 }
            if native {
                cells.append(Cell(text: word, word: index, letter: 0, row: row, column: column, span: length))
            } else {
                for (offset, letter) in letters.enumerated() where column + offset < columns {
                    cells.append(Cell(text: letter, word: index, letter: offset, row: row, column: column + offset, span: 1))
                }
            }
            column += length + 1
        }
        return cells
    }

    func board(_ c: GraphicsContext, pass: Pass) {
        let plan = Self.plan(for: current)
        let columns = plan.columns, cells = plan.cells
        let rows = max(3, (cells.map(\.row).max() ?? 0) + 1)
        let gap = 5.0
        let cellW = min(64, (1000 - Double(columns - 1) * gap) / Double(columns))
        let cellH = min(cellW * 1.42, (392 - Double(rows - 1) * 10) / Double(rows))
        let gridW = Double(columns) * cellW + Double(columns - 1) * gap
        let gridH = Double(rows) * cellH + Double(rows - 1) * 10
        let originX = 600 - gridW / 2, originY = 352 - gridH / 2

        // Housing: a matte enclosure with a lit header, hung in the room.
        let housing = CGRect(x: originX - 42, y: originY - 86, width: gridW + 84, height: gridH + 86 + 44)
        let bay = CGRect(x: originX - 14, y: originY - 12, width: gridW + 28, height: gridH + 24)
        var occupied: [Int: Cell] = [:]
        for cell in cells { occupied[cell.row * 100 + cell.column] = cell }
        func rect(row: Int, column: Int, span: Int) -> CGRect {
            CGRect(x: originX + Double(column) * (cellW + gap), y: originY + Double(row) * (cellH + 10),
                   width: Double(span) * cellW + Double(span - 1) * gap, height: cellH)
        }
        func band(_ target: GraphicsContext) {
            // The glazing in front of the flaps catches the concourse lights in one soft diagonal band.
            var band = Path()
            band.addLines([CGPoint(x: bay.minX + bay.width * 0.10, y: bay.minY), CGPoint(x: bay.minX + bay.width * 0.34, y: bay.minY),
                           CGPoint(x: bay.minX + bay.width * 0.16, y: bay.maxY), CGPoint(x: bay.minX - bay.width * 0.08, y: bay.maxY)])
            band.closeSubpath()
            target.fill(band, with: .linearGradient(Gradient(colors: [.white.opacity(0.060), .white.opacity(0.012)]),
                                                    startPoint: CGPoint(x: 0, y: bay.minY), endPoint: CGPoint(x: 0, y: bay.maxY)))
        }
        if pass == .moving {
            // Only the flaps in flight, each drawn whole over its place in the still picture, and the
            // glazing's band put back over them.
            var turning = Path()
            for cell in cells {
                let index = cell.row * columns + cell.column
                guard let state = flaps[index], state.progress > 0 else { continue }
                let place = rect(row: cell.row, column: cell.column, span: cell.span)
                flap(c, rect: place, cell: cell, index: index)
                turning.addRect(place)
            }
            var glass = c
            glass.clip(to: Path(roundedRect: bay, cornerRadius: 10))
            glass.clip(to: turning)
            band(glass)
            return
        }
        c.drawLayer { layer in
            layer.addFilter(.blur(radius: 30))
            layer.opacity = 0.7
            layer.fill(Path(roundedRect: housing.offsetBy(dx: 0, dy: 26), cornerRadius: 22), with: .color(.black))
        }
        c.fill(Path(roundedRect: housing, cornerRadius: 22), with: .linearGradient(
            Gradient(colors: [Color(white: 0.155), Color(white: 0.085)]),
            startPoint: CGPoint(x: 0, y: housing.minY), endPoint: CGPoint(x: 0, y: housing.maxY)))
        c.stroke(Path(roundedRect: housing.insetBy(dx: 0.75, dy: 0.75), cornerRadius: 22), with: .linearGradient(
            Gradient(colors: [.white.opacity(0.22), .white.opacity(0.03)]),
            startPoint: CGPoint(x: 0, y: housing.minY), endPoint: CGPoint(x: 0, y: housing.maxY)), lineWidth: 1.5)
        for (x, y) in [(housing.minX + 18, housing.minY + 18), (housing.maxX - 18, housing.minY + 18),
                       (housing.minX + 18, housing.maxY - 18), (housing.maxX - 18, housing.maxY - 18)] {
            c.fill(Path(ellipseIn: CGRect(x: x - 4, y: y - 4, width: 8, height: 8)), with: .color(.black.opacity(0.55)))
            c.stroke(Path(ellipseIn: CGRect(x: x - 4, y: y - 4, width: 8, height: 8)), with: .color(.white.opacity(0.10)), lineWidth: 1)
        }
        header(c, rect: CGRect(x: originX, y: originY - 62, width: gridW, height: 40))

        // Recess the flap bay.
        c.fill(Path(roundedRect: bay, cornerRadius: 10), with: .color(.black.opacity(0.62)))

        for row in 0..<rows {
            // A row lamp shows where the song is.
            let lampY = originY + Double(row) * (cellH + 10) + cellH / 2
            let lit = row == focusRow && !cells.isEmpty
            if lit {
                c.drawLayer { layer in
                    layer.addFilter(.blur(radius: 7)); layer.opacity = 0.9
                    layer.fill(Path(ellipseIn: CGRect(x: originX - 33, y: lampY - 6, width: 12, height: 12)), with: .color(amber))
                }
            }
            c.fill(Path(ellipseIn: CGRect(x: originX - 31, y: lampY - 4, width: 8, height: 8)),
                   with: .color(lit ? amber : .white.opacity(0.10)))
            var column = 0
            while column < columns {
                let cell = occupied[row * 100 + column]
                let span = cell?.span ?? 1
                flap(c, rect: rect(row: row, column: column, span: span), cell: cell, index: row * columns + column)
                column += span
            }
        }
        var glass = c
        glass.clip(to: Path(roundedRect: bay, cornerRadius: 10))
        band(glass)
        glass.stroke(Path(roundedRect: bay.insetBy(dx: 1, dy: 1), cornerRadius: 9), with: .linearGradient(
            Gradient(colors: [.black.opacity(0.85), .white.opacity(0.06)]), startPoint: CGPoint(x: 0, y: bay.minY), endPoint: CGPoint(x: 0, y: bay.maxY)), lineWidth: 2)
        // A lit edge along the top of the housing, and the board's glow on the floor far below.
        c.fill(Path(CGRect(x: housing.minX + 26, y: housing.minY + 1, width: housing.width - 52, height: 1.5)), with: .linearGradient(
            Gradient(colors: [.white.opacity(0), .white.opacity(0.34), .white.opacity(0)]), startPoint: CGPoint(x: housing.minX, y: 0), endPoint: CGPoint(x: housing.maxX, y: 0)))
        c.drawLayer { layer in
            layer.blendMode = .plusLighter
            layer.addFilter(.blur(radius: 40)); layer.opacity = 0.22
            layer.fill(Path(ellipseIn: CGRect(x: housing.minX + 80, y: 628, width: housing.width - 160, height: 60)), with: .color(amber))
        }
    }

    /// Split-flap boards are set in a plain bold grotesque; rounded letters read as a toy.
    private static let hasFlapFace = NSFont(name: "HelveticaNeue-Bold", size: 12) != nil
    private func flapFont(_ size: CGFloat) -> Font {
        Self.hasFlapFace ? .custom("HelveticaNeue-Bold", fixedSize: size) : .system(size: size, weight: .bold)
    }

    private func header(_ c: GraphicsContext, rect: CGRect) {
        c.draw(StyleKit.text("NOW PLAYING", font: .system(size: 14, weight: .bold), tracking: 3.2, color: amber, in: c),
               at: CGPoint(x: rect.minX + 2, y: rect.midY), anchor: .leading)
        let title = [trackTitle, trackArtist].filter { !$0.isEmpty }.joined(separator: "  ·  ").uppercased()
        guard !title.isEmpty else { return }
        let text = StyleKit.text(title, font: .system(size: 14, weight: .semibold), tracking: 2.2, color: ivory.opacity(0.62), in: c)
        let size = text.measure(in: CGSize(width: rect.width - 190, height: 30))
        c.draw(text, in: CGRect(x: rect.maxX - size.width - 2, y: rect.midY - size.height / 2, width: size.width, height: size.height))
    }

    private func glyph(_ cell: Cell?, shown: Int, total: Int, index: Int) -> String {
        guard let cell, shown > 0 else { return "" }
        if shown >= total { return cell.text }
        // Tumbling flaps show neighbouring letters, as a real drum would on its way round.
        guard cell.span == 1, let scalar = cell.text.unicodeScalars.first,
              let position = Self.alphabet.firstIndex(of: Character(scalar)) else { return "" }
        let count = Self.alphabet.count
        return String(Self.alphabet[((position - (total - shown)) % count + count) % count])
    }

    private func flap(_ c: GraphicsContext, rect: CGRect, cell: Cell?, index: Int) {
        let radius = min(7, rect.width * 0.12)
        let body = Path(roundedRect: rect, cornerRadius: radius)
        let state = flaps[index] ?? Flap(shown: 0, progress: 0, total: 1, lit: false)
        let settledOn = glyph(cell, shown: state.shown, total: state.total, index: index)
        let arriving = state.progress > 0 ? glyph(cell, shown: state.shown + 1, total: state.total, index: index) : settledOn
        let active = state.lit
        let ink = active ? amber : ivory
        let top = CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: rect.height / 2)
        let bottom = CGRect(x: rect.minX, y: rect.midY, width: rect.width, height: rect.height / 2)
        let mark = cell?.text == "\u{25CF}"
        let fontSize = cell?.span ?? 1 > 1 ? min(rect.height * 0.66, rect.width * 0.46) : (mark ? min(rect.height, rect.width) * 1.05 : min(rect.height * 0.70, rect.width * 1.02))

        func plate(_ target: GraphicsContext, _ text: String, clip: CGRect, shade: Double = 0) {
            var half = target
            half.clip(to: Path(clip))
            half.fill(body, with: .linearGradient(Gradient(colors: [Color(white: 0.20), Color(white: 0.135), Color(white: 0.17), Color(white: 0.105)]),
                                                  startPoint: CGPoint(x: 0, y: rect.minY), endPoint: CGPoint(x: 0, y: rect.maxY)))
            if text.isEmpty, mark {
                // A mark that has not turned yet is still printed on its flap, faintly: the board is waiting, not dead.
                let waiting = StyleKit.text("\u{25CF}", font: flapFont(fontSize), color: ivory.opacity(0.16), in: half)
                half.draw(waiting, at: CGPoint(x: rect.midX, y: rect.midY + rect.height * 0.012), anchor: .center)
            }
            if !text.isEmpty {
                let resolved = StyleKit.text(text, font: flapFont(fontSize), color: ink, in: half)
                half.draw(resolved, at: CGPoint(x: rect.midX, y: rect.midY + rect.height * 0.012), anchor: .center)
            }
            if shade > 0 { half.fill(body, with: .color(.black.opacity(shade))) }
        }

        if state.progress > 0 {
            // New letter waits behind the top; the old one still shows below.
            plate(c, arriving, clip: top)
            plate(c, settledOn, clip: bottom)
            let p = state.progress
            if p < 0.5 {
                // The old top half falls toward the hinge.
                var falling = c
                falling.translateBy(x: 0, y: rect.midY); falling.scaleBy(x: 1, y: max(0.02, 1 - p * 2)); falling.translateBy(x: 0, y: -rect.midY)
                plate(falling, settledOn, clip: top, shade: p * 0.9)
            } else {
                // It lands as the new bottom half.
                var landing = c
                landing.translateBy(x: 0, y: rect.midY); landing.scaleBy(x: 1, y: max(0.02, p * 2 - 1)); landing.translateBy(x: 0, y: -rect.midY)
                plate(landing, arriving, clip: bottom, shade: (1 - p) * 0.9)
            }
        } else {
            plate(c, settledOn, clip: rect)
        }
        // The hinge, its shadow, and the two side pins.
        c.fill(Path(CGRect(x: rect.minX, y: rect.midY - 1, width: rect.width, height: 2)), with: .color(.black.opacity(0.85)))
        c.fill(Path(CGRect(x: rect.minX, y: rect.midY + 1, width: rect.width, height: 3)), with: .linearGradient(
            Gradient(colors: [.black.opacity(0.35), .clear]), startPoint: CGPoint(x: 0, y: rect.midY + 1), endPoint: CGPoint(x: 0, y: rect.midY + 4)))
        for x in [rect.minX, rect.maxX - 3] {
            c.fill(Path(CGRect(x: x, y: rect.midY - 5, width: 3, height: 10)), with: .color(.black.opacity(0.7)))
        }
        c.stroke(Path(roundedRect: rect.insetBy(dx: 0.5, dy: 0.5), cornerRadius: radius), with: .linearGradient(
            Gradient(colors: [.white.opacity(0.16), .white.opacity(0.02)]),
            startPoint: CGPoint(x: 0, y: rect.minY), endPoint: CGPoint(x: 0, y: rect.maxY)), lineWidth: 1)
        if active {
            c.drawLayer { layer in
                layer.blendMode = .plusLighter
                layer.addFilter(.blur(radius: 10)); layer.opacity = 0.35
                let resolved = StyleKit.text(settledOn, font: flapFont(fontSize), color: amber, in: layer)
                layer.draw(resolved, at: CGPoint(x: rect.midX, y: rect.midY), anchor: .center)
            }
        }
    }
}
