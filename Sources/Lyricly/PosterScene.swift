import SwiftUI
import AppKit

/// Which phrase of the line is on screen, for the styles that show one phrase at a time.
@MainActor struct PhraseMoment {
    var seed: Int
    var chunks: [CollageLyric.Chunk]
    /// The line's words as written, for styles that keep the lyric's own capitals.
    var written: [String]
    var index = 0
    /// Seconds since the phrase's first word began.
    var age = 0.0

    init(line: String, identity: String, clock: SongClock) {
        seed = CodeLyric.lineNumber(identity)
        chunks = CollageLyric.chunks(line, seed: seed)
        written = line.split(whereSeparator: \.isWhitespace).map { raw in
            let trimmed = String(raw).trimmingCharacters(in: CharacterSet(charactersIn: ",.;:!?\"()[]"))
            // A typed apostrophe is a straight tick; set in a real face it should be the curled one.
            return (trimmed.isEmpty ? String(raw) : trimmed).replacingOccurrences(of: "'", with: "\u{2019}")
        }
        index = chunks.lastIndex { clock.since($0.words.lowerBound) >= 0 } ?? 0
        age = chunks.isEmpty ? 0 : max(0, clock.since(chunks[index].words.lowerBound))
    }

    var chunk: CollageLyric.Chunk? { chunks.indices.contains(index) ? chunks[index] : nil }
    /// The same for every frame of a phrase, different for the next.
    var key: Int { seed &* 131 &+ index }

    /// How many of the phrase's words have begun.
    func sung(_ clock: SongClock) -> Int { chunk.map { $0.words.filter { clock.since($0) >= 0 }.count } ?? 0 }

    /// 0…1 across the time the phrase takes to sing.
    func progress(_ clock: SongClock) -> Double {
        guard let chunk, !chunk.words.isEmpty else { return 0 }
        return min(1, chunk.words.reduce(0.0) { $0 + clock.progress($1) } / Double(chunk.words.count))
    }

    /// A choice among `count` that is never the one the phrase before made.
    func turn(_ count: Int, salt: Int, at place: Int? = nil) -> Int {
        var value = seed % count
        let last = place ?? index
        guard last >= 0 else { return value }
        for step in 0...last { value += 1 + Int(CollageLyric.hash(seed &* 131 &+ step, salt) * Double(count - 1)) % (count - 1) }
        return value % count
    }
}

/// Review aid: `--layout N` (or `LYRICLY_LAYOUT=N`) holds the phrase styles on one of their layouts, so each
/// can be looked at on its own. Without it, nothing changes.
enum ReviewAid {
    static let layout: Int? = {
        if let value = ProcessInfo.processInfo.environment["LYRICLY_LAYOUT"].flatMap(Int.init) { return value }
        let arguments = CommandLine.arguments
        guard let index = arguments.firstIndex(of: "--layout"), index + 1 < arguments.count else { return nil }
        return Int(arguments[index + 1])
    }()
}

/// Type as outlines at a hundred points, for styles that scale, stretch and stroke their letters.
@MainActor enum Lettering {
    private static var faces: [String: NSFont] = [:]

    static func face(_ names: [String] = [], weight: NSFont.Weight = .black, width: NSFont.Width = .standard) -> NSFont {
        let key = names.joined(separator: "|") + "|\(weight.rawValue)|\(width.rawValue)"
        if let kept = faces[key] { return kept }
        let font = names.lazy.compactMap { NSFont(name: $0, size: 100) }.first ?? NSFont.systemFont(ofSize: 100, weight: weight, width: width)
        faces[key] = font
        return font
    }

    struct Word { var path: Path; var x: CGFloat; var width: CGFloat; var index: Int; var letters: [Path] }

    /// Words on one baseline (y = 0), `tracking` added after every letter and `gap` between words.
    static func row(_ texts: [String], first: Int = 0, font: NSFont, tracking: CGFloat = 0, gap: CGFloat = 30) -> (words: [Word], width: CGFloat) {
        var words: [Word] = []
        var x: CGFloat = 0
        for (offset, text) in texts.enumerated() {
            let run = Trip.glyphs(text, font: font)
            // Devanagari and its like join their letters and hang marks on them. Let out, or taken letter by
            // letter, such a word falls to pieces, so it is always set whole and moved as one.
            let joined = KineticPhrase.needsNativeShaping(text)
            let tracking = joined ? 0 : tracking
            var path = Path()
            var letters: [Path] = []
            for (place, glyph) in run.enumerated() {
                let letter = glyph.path.offsetBy(dx: CGFloat(place) * tracking, dy: 0)
                letters.append(letter)
                path.addPath(letter)
            }
            if joined { letters = [path] }
            let width = max(1, (run.map(\.maxX).max() ?? 1) + CGFloat(max(0, run.count - 1)) * tracking)
            words.append(Word(path: path, x: x, width: width, index: first + offset, letters: letters))
            x += width + gap + tracking
        }
        return (words, max(1, x - gap - tracking))
    }
}

/// A printed poster that changes with every phrase: three inks, slabs of flat colour, and type set as
/// large as the sheet allows. Each phrase gets its own layout; each word is printed as it is sung.
struct PosterScene: View {
    let current: String
    let activeWord: Int
    let wordPosition: Double
    var wordBoundaries: [Double]? = nil
    var playbackTime: Double? = nil
    var identity: String = ""
    var palette: StudioPalette = .album
    var settings: StudioSettings = StudioSettings()
    var motionAmount: Double = 1
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    private var still: Bool { systemReduceMotion || motionAmount == 0 }
    private var clock: SongClock { SongClock(playbackTime: playbackTime, boundaries: wordBoundaries, wordPosition: wordPosition, activeWord: activeWord) }

    private struct Inks { var ground: Color; var ink: Color; var second: Color }

    private func inks(_ choice: Int) -> Inks {
        let red = palette == .album ? Color(red: 0.77, green: 0.035, blue: 0.075) : palette.accent
        let black = Color(red: 0.035, green: 0.035, blue: 0.04), white = Color(red: 0.955, green: 0.95, blue: 0.94)
        switch choice {
        case 0: return Inks(ground: red, ink: white, second: black)
        case 1: return Inks(ground: black, ink: white, second: red)
        default: return Inks(ground: white, ink: black, second: red)
        }
    }

    var body: some View {
        Canvas { context, size in
            guard size.width > 40, size.height > 40 else { return }
            draw(context, size: size)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(current)
    }

    private func draw(_ c: GraphicsContext, size: CGSize) {
        let time = clock
        let moment = PhraseMoment(line: current, identity: identity, clock: time)
        let W = size.width, H = size.height
        let whole = CGRect(origin: .zero, size: size)
        let before = inks(moment.turn(3, salt: 1, at: moment.index - 1))
        guard let chunk = moment.chunk else { c.fill(Path(whole), with: .color(before.ground)); return }
        let choice = moment.turn(3, salt: 1)
        let now = inks(choice)
        let key = moment.key

        // The new sheet is pulled across the old one, from whichever side this phrase comes from.
        c.fill(Path(whole), with: .color(before.ground))
        let pulled = still ? 1 : StyleKit.ease(moment.age / 0.16)
        var sheet = whole
        switch Int(CollageLyric.hash(key, 3) * 4) {
        case 0: sheet.size.width = W * pulled
        case 1: sheet.origin.x = W * (1 - pulled); sheet.size.width = W * pulled
        case 2: sheet.size.height = H * pulled
        default: sheet.origin.y = H * (1 - pulled); sheet.size.height = H * pulled
        }
        var page = c
        page.clip(to: Path(sheet))
        page.fill(Path(whole), with: .color(now.ground))
        grain(page, size: size, ink: now.ink, key: key)

        let texts = chunk.text, first = chunk.words.lowerBound
        func landed(_ word: Int) -> Double {
            let since = time.since(word)
            return since < 0 ? 0 : (still ? 1 : StyleKit.ease(since / 0.10))
        }
        /// Prints the sung words of a row. `x` is the row's left edge; the baseline is `y`.
        func print(_ row: (words: [Lettering.Word], width: CGFloat), x: CGFloat, y: CGFloat, sx: CGFloat, sy: CGFloat,
                   colour: (Int) -> Color, outline: ((Int) -> Bool)? = nil) {
            for word in row.words {
                let amount = landed(word.index)
                guard amount > 0 else { continue }
                var place = page
                place.translateBy(x: x + (word.x + word.width / 2) * sx, y: y)
                let punch = 1 + 0.16 * (1 - amount)
                place.scaleBy(x: sx * punch, y: sy * punch)
                place.translateBy(x: -word.width / 2, y: 0)
                place.opacity = min(1, 0.3 + amount)
                if outline?(word.index) == true {
                    place.stroke(word.path, with: .color(colour(word.index)), style: StrokeStyle(lineWidth: 2.2, lineJoin: .round))
                } else {
                    place.fill(word.path, with: .color(colour(word.index)))
                }
            }
        }
        func small(_ text: String, at point: CGPoint, height: CGFloat, colour: Color, anchor: UnitPoint = .leading, tracking: CGFloat = 0.14) {
            let font = Font(NSFont.systemFont(ofSize: height, weight: .heavy, width: .expanded) as CTFont)
            // Letting out a joined script pulls its letters apart, so only Latin labels are let out.
            let spread = KineticPhrase.needsNativeShaping(text) ? 0 : height * tracking
            page.draw(StyleKit.text(text, font: font, tracking: spread, color: colour, in: page), at: point, anchor: anchor)
        }

        let condensed = Lettering.face(["HelveticaNeue-CondensedBlack", "Impact"])
        let wide = Lettering.face(weight: .black, width: .expanded)
        let heavy = Lettering.face(weight: .black)
        let begun = moment.sung(time) > 0
        let phrase = texts.joined(separator: " ")
        let line = current.split(whereSeparator: \.isWhitespace).prefix(4).map { CollageLyric.word(String($0)) }.joined(separator: " ")

        var layout = Int(CollageLyric.hash(key, 2) * 6) % 6
        if layout == 4, texts.count < 2 { layout = 0 }
        if layout == 5, chunk.letters > 9 { layout = 1 }
        if (layout == 0 || layout == 2), chunk.letters > 12 { layout = 1 }
        if layout == 3, chunk.letters > 14 { layout = 4 }

        switch layout {
        case 0:
            // As large as the sheet allows, stretched tall when the phrase is short.
            let row = Lettering.row(texts, first: first, font: condensed, tracking: 5)
            let cap = condensed.capHeight
            var sx = W * 0.86 / row.width
            let sy = min(sx * 2.0, H * 0.56 / cap)
            if sy < sx { sx = sy }
            print(row, x: (W - row.width * sx) / 2, y: H / 2 + cap * sy / 2, sx: sx, sy: sy, colour: { _ in choice == 0 ? now.second : now.ink })
            if begun {
                for column in 0..<4 {
                    let x = W * (0.04 + 0.25 * CGFloat(column))
                    small(line, at: CGPoint(x: x, y: H * 0.062), height: H * 0.017, colour: now.ink.opacity(0.92))
                    small(line, at: CGPoint(x: x + W * 0.03, y: H * 0.94), height: H * 0.017, colour: now.ink.opacity(0.92))
                }
            }
        case 1:
            // Wide letters across the middle, and the phrase again, very small, underneath.
            let row = Lettering.row(texts, first: first, font: wide, gap: 36)
            let cap = wide.capHeight
            let s = min(W * 0.70 / row.width, H * 0.15 / cap)
            print(row, x: (W - row.width * s) / 2, y: H * 0.49 + cap * s / 2, sx: s, sy: s, colour: { _ in now.ink })
            if begun {
                for repeatIndex in 0..<3 {
                    small(phrase, at: CGPoint(x: W / 2, y: H * (0.70 + 0.024 * CGFloat(repeatIndex))), height: H * 0.016, colour: now.ink, anchor: .center)
                    small(texts[0], at: CGPoint(x: W * 0.06, y: H * (0.09 + 0.022 * CGFloat(repeatIndex))), height: H * 0.016, colour: now.second)
                }
            }
        case 2:
            // The phrase set seven times down a column; the rows arrive while it is sung.
            let row = Lettering.row(texts, first: first, font: heavy, gap: 30)
            // Sized by the ink, so a script with marks above and below its line does not run one row into the next.
            let tallest = max(heavy.capHeight, row.words.map { $0.path.boundingRect.height }.max() ?? heavy.capHeight)
            let s = min(W * 0.56 / row.width, H * 0.094 * 0.90 / tallest)
            let rows = still ? 7 : max(1, Int((moment.progress(time) * 7).rounded(.up)))
            for index in 0..<min(7, rows) {
                print(row, x: (W - row.width * s) / 2, y: H * (0.22 + 0.094 * CGFloat(index)), sx: s, sy: s,
                      colour: { $0 == first ? now.ink : now.second }, outline: { $0 != first })
            }
        case 3:
            // The newest word, three sizes of it, climbing the sheet.
            let newest = max(0, moment.sung(time) - 1)
            let row = Lettering.row([texts[min(newest, texts.count - 1)]], first: first + newest, font: condensed)
            let cap = condensed.capHeight
            for (order, (height, y)) in [(0.060, 0.26), (0.095, 0.42), (0.26, 0.76), (0.070, 0.90)].enumerated() {
                guard time.since(first + newest) >= Double(order) * (still ? 0 : 0.05) else { continue }
                let s = min(H * height / cap, W * 0.80 / row.width)
                print(row, x: (W - row.width * s) / 2, y: H * y, sx: s, sy: s, colour: { _ in now.second })
            }
            if newest > 0 {
                let said = texts.prefix(newest).joined(separator: " ")
                for repeatIndex in 0..<3 { small(said, at: CGPoint(x: W * 0.07, y: H * (0.16 + 0.03 * CGFloat(repeatIndex))), height: H * 0.021, colour: now.ink) }
            }
        case 4:
            // A dash, the lead-in, and the last word underneath, twice the weight.
            let lead = Lettering.row(Array(texts.dropLast()), first: first, font: wide, gap: 34)
            let last = Lettering.row([texts[texts.count - 1]], first: first + texts.count - 1, font: heavy)
            let s1 = min(W * 0.46 / lead.width, H * 0.070 / wide.capHeight)
            let s2 = min(W * 0.58 / last.width, H * 0.17 / heavy.capHeight)
            let left = W / 2 - max(lead.width * s1, last.width * s2) / 2 + W * 0.02
            let top = H * 0.44
            print(lead, x: left, y: top, sx: s1, sy: s1, colour: { _ in now.ink })
            if begun {
                page.fill(Path(CGRect(x: left - W * 0.062, y: top - wide.capHeight * s1 * 0.62, width: W * 0.042, height: wide.capHeight * s1 * 0.24)), with: .color(now.ink))
                small(lead.words.isEmpty ? "" : texts.dropLast().joined(separator: " "), at: CGPoint(x: W * 0.05, y: H * 0.90), height: H * 0.014, colour: now.ink)
            }
            print(last, x: left + W * 0.012, y: top + heavy.capHeight * s2 + H * 0.03, sx: s2, sy: s2, colour: { _ in now.second })
        default:
            // Letters let out across the whole width.
            let row = Lettering.row(texts, first: first, font: condensed, tracking: 62, gap: 70)
            let cap = condensed.capHeight
            let s = min(W * 0.82 / row.width, H * 0.22 / cap)
            print(row, x: (W - row.width * s) / 2, y: H / 2 + cap * s / 2, sx: s, sy: s, colour: { _ in now.ink })
            if begun {
                small(phrase, at: CGPoint(x: W * 0.06, y: H * 0.70), height: H * 0.02, colour: now.ink, tracking: 0.5)
                small(phrase, at: CGPoint(x: W * 0.94, y: H * 0.12), height: H * 0.016, colour: now.second, anchor: .trailing, tracking: 0.5)
            }
        }

        // A printer's marks: a block of the second ink at one edge, and a field of crosses in a corner.
        let side = CollageLyric.hash(key, 6) < 0.5
        page.fill(Path(CGRect(x: side ? W * 0.96 : 0, y: H * (0.16 + 0.5 * CollageLyric.hash(key, 7)), width: W * 0.04, height: H * 0.10)), with: .color(now.second))
        var crosses = Path()
        let origin = CGPoint(x: W * (CollageLyric.hash(key, 8) < 0.5 ? 0.05 : 0.80), y: H * (side ? 0.80 : 0.10))
        let step = H * 0.017
        for row in 0..<6 {
            for column in 0..<(12 - abs(row - 3) * 2) {
                let p = CGPoint(x: origin.x + CGFloat(column) * step + CGFloat(row % 2) * step / 2, y: origin.y + CGFloat(row) * step)
                crosses.move(to: CGPoint(x: p.x - step * 0.2, y: p.y - step * 0.2)); crosses.addLine(to: CGPoint(x: p.x + step * 0.2, y: p.y + step * 0.2))
                crosses.move(to: CGPoint(x: p.x + step * 0.2, y: p.y - step * 0.2)); crosses.addLine(to: CGPoint(x: p.x - step * 0.2, y: p.y + step * 0.2))
            }
        }
        page.stroke(crosses, with: .color(now.second.opacity(0.75)), lineWidth: max(0.8, H * 0.0022))
    }

    /// Ink that did not take evenly: a scatter of specks, the same for every frame of a phrase.
    private func grain(_ c: GraphicsContext, size: CGSize, ink: Color, key: Int) {
        var specks = Path()
        let centre = CGPoint(x: size.width * CollageLyric.hash(key, 11), y: size.height * CollageLyric.hash(key, 12))
        for index in 0..<260 {
            let angle = CollageLyric.hash(key &+ index, 13) * 2 * .pi
            let reach = pow(CollageLyric.hash(key &+ index, 14), 1.6) * size.width * 0.36
            let side = 0.6 + 2.2 * CollageLyric.hash(key &+ index, 15)
            specks.addRect(CGRect(x: centre.x + cos(angle) * reach, y: centre.y + sin(angle) * reach * 0.7, width: side, height: side))
        }
        c.fill(specks, with: .color(ink.opacity(0.10)))
    }
}
