import SwiftUI
import AppKit

/// A lyric rewritten as a line of code: "I know everything about you" becomes
/// `i.know(everything.about(you));`. Pure, so the grammar is tested without drawing anything.
enum CodeLyric {
    enum Role: Equatable { case me, you, call, plain, mark, comment }

    /// A run of characters in one colour. `word` is the sung word whose time types it, so a word brings
    /// its own punctuation with it. `spaces` are blank columns before it; `row` is its line of code.
    struct Piece: Equatable {
        var text: String
        var role: Role
        var word: Int
        var row: Int = 0
        var spaces: Int = 0
    }

    static let mine: Set<String> = ["i", "im", "ive", "id", "ill", "me", "my", "mine", "myself", "we", "us", "our", "ours",
                                    "main", "mai", "mera", "meri", "mere", "mujhe", "mujhko", "hum", "humein", "hamara"]
    static let yours: Set<String> = ["you", "your", "youre", "yours", "youll", "youve", "u", "ur", "yourself", "ya",
                                     "tu", "tum", "tera", "teri", "tere", "tujhe", "tujhko", "tumhe", "aap", "tumhara"]

    /// A word as a name a compiler would accept: lower case, letters and digits only, in any script.
    static func identifier(_ word: String) -> String {
        let kept = word.lowercased().unicodeScalars.filter { CharacterSet.alphanumerics.contains($0) || CharacterSet.nonBaseCharacters.contains($0) }
        let name = String(String.UnicodeScalarView(kept))
        return name.isEmpty ? "_" : name
    }

    static func role(of name: String, called: Bool) -> Role {
        if mine.contains(name) { return .me }
        if yours.contains(name) { return .you }
        return called ? .call : .plain
    }

    /// The line as code. Words alternate between a property and a call, so every other word opens a
    /// bracket and the last word closes them all. A long line continues on a second row as a chained call.
    static func pieces(_ line: String) -> [Piece] {
        let names = line.split(whereSeparator: \.isWhitespace).map { identifier(String($0)) }
        guard !names.isEmpty else { return [] }
        let rows = max(1, Int((Double(names.count) / 7).rounded(.up)))
        let perRow = Int((Double(names.count) / Double(rows)).rounded(.up))
        var result: [Piece] = []
        for row in 0..<rows {
            let start = row * perRow, end = min(names.count, start + perRow)
            guard start < end else { break }
            var open = 0
            for index in start..<end {
                let place = index - start
                let last = index == end - 1
                let opens = !last && place % 2 == 1
                if place == 0, row > 0 { result.append(Piece(text: ".", role: .mark, word: index, row: row, spaces: 2)) }
                result.append(Piece(text: names[index], role: role(of: names[index], called: opens || (last && end - start <= 2 && place > 0)),
                                    word: index, row: row, spaces: place == 0 && row == 0 ? 0 : 0))
                if opens { open += 1; result.append(Piece(text: "(", role: .mark, word: index, row: row)) }
                else if !last { result.append(Piece(text: ".", role: .mark, word: index, row: row)) }
                else {
                    // A line with no bracket still ends as a call, so it reads as something that runs.
                    var tail = open == 0 ? "()" : String(repeating: ")", count: open)
                    if row == rows - 1 { tail += ";" }
                    result.append(Piece(text: tail, role: .mark, word: index, row: row))
                }
            }
        }
        return result
    }

    /// Words kept as written, behind a comment mark: the song's title, or the dots that count a break in.
    static func comment(_ text: String, row: Int = 0) -> [Piece] {
        let words = text.split(whereSeparator: \.isWhitespace).map(String.init)
        var result = [Piece(text: "//", role: .comment, word: 0, row: row)]
        for (index, word) in words.enumerated() {
            result.append(Piece(text: word == "\u{25CF}" ? "." : word, role: .comment, word: index, row: row, spaces: 1))
        }
        return result
    }

    /// True for the three marks that stand for music without words.
    static func isWaiting(_ line: String) -> Bool {
        let words = line.split(whereSeparator: \.isWhitespace)
        return !words.isEmpty && words.allSatisfy { $0 == "\u{25CF}" }
    }

    /// The number the editor shows beside a line, from the presentation's own identity ("…|line-12").
    static func lineNumber(_ identity: String) -> Int {
        guard let last = identity.split(separator: "|").last else { return 3 }
        let digits = last.reversed().prefix { $0.isNumber }.reversed()
        return (Int(String(digits)) ?? 0) + 3
    }
}

/// The lyric typed into an editor, filmed close. A caret types each word as it is sung, and the word
/// stays selected while it lasts; the lens stays on the caret, soft everywhere else, and swings to the
/// next line when the song does. Lines alternate between two hands: the listener's block caret and a
/// second caret flying the artist's name.
struct CodeScene: View {
    var previous: String = ""
    let current: String
    let activeWord: Int
    let wordPosition: Double
    var wordBoundaries: [Double]? = nil
    var playbackTime: Double? = nil
    var trackTitle: String = ""
    var trackArtist: String = ""
    var identity: String = ""
    var palette: StudioPalette = .album
    var settings: StudioSettings = StudioSettings()
    var motionAmount: Double = 1
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @Environment(\.pictureIsOffscreen) private var offscreen
    private var still: Bool { systemReduceMotion || motionAmount == 0 }
    private var clock: SongClock { SongClock(playbackTime: playbackTime, boundaries: wordBoundaries, wordPosition: wordPosition, activeWord: activeWord) }

    private struct Theme {
        var ground = Color(red: 0.040, green: 0.040, blue: 0.058)
        var band = Color(red: 0.082, green: 0.082, blue: 0.108)
        var gutter = Color(red: 0.26, green: 0.28, blue: 0.36)
        var plain = Color(red: 0.76, green: 0.82, blue: 0.96)
        var mark = Color(red: 0.55, green: 0.63, blue: 0.84)
        var call = Color(red: 0.96, green: 0.97, blue: 1.0)
        var comment = Color(red: 0.47, green: 0.51, blue: 0.60)
        var me = Color(red: 1.0, green: 0.30, blue: 0.37)
        var you = Color(red: 1.0, green: 0.71, blue: 0.20)
        var select = Color(red: 0.21, green: 0.33, blue: 0.78)
        var caret = Color(red: 1.0, green: 0.24, blue: 0.32)
    }

    private var theme: Theme {
        var theme = Theme()
        guard palette != .album else { return theme }
        theme.me = palette.accent
        theme.caret = palette.accent
        theme.you = StyleKit.turned(palette.accent, by: 42, saturation: 0.85, brightness: 1.25)
        theme.select = StyleKit.mix(palette.accent, .black, 0.50)
        theme.band = StyleKit.mix(theme.band, palette.accent, 0.05)
        return theme
    }

    private enum Kind { case lyric, waiting, card }
    private var kind: Kind {
        if CodeLyric.isWaiting(current) { return .waiting }
        return StyleKit.isLyricIdentity(identity) ? .lyric : .card
    }

    /// One row of code as it will be set: its pieces and where each starts.
    private struct Row { var pieces: [CodeLyric.Piece] = []; var starts: [CGFloat] = []; var width: CGFloat = 0 }

    /// Everything the camera decides for a frame, shared by the drawing and the lens.
    private struct Shot {
        var em: CGFloat = 40
        var advance: CGFloat = 24
        var leading: CGFloat = 70
        var rows: [Row] = []
        var before: [Row] = []
        /// How many characters of each piece are typed, by row and piece.
        var typed: [[Int]] = []
        var caret = CGPoint.zero
        var caretRow = 0
        var camera = CGPoint.zero
        var angle = 0.0
        var zoom: CGFloat = 1
        var smear = CGVector.zero
        var focus = CGPoint.zero
        var typing = false
    }

    private static var widths: [String: CGFloat] = [:]
    private static func face(_ size: CGFloat, weight: NSFont.Weight = .semibold) -> NSFont {
        NSFont.monospacedSystemFont(ofSize: size, weight: weight)
    }
    private static func width(_ text: String, size: CGFloat) -> CGFloat {
        let key = "\(size)|\(text)"
        if let kept = widths[key] { return kept }
        let value = (text as NSString).size(withAttributes: [.font: face(size)]).width
        if widths.count > 3000 { widths.removeAll(keepingCapacity: true) }
        widths[key] = value
        return value
    }

    private func rows(_ pieces: [CodeLyric.Piece], em: CGFloat, advance: CGFloat) -> [Row] {
        var result: [Row] = []
        for piece in pieces {
            while result.count <= piece.row { result.append(Row()) }
            let start = result[piece.row].width + CGFloat(piece.spaces) * advance
            result[piece.row].pieces.append(piece)
            result[piece.row].starts.append(start)
            result[piece.row].width = start + Self.width(piece.text, size: em)
        }
        return result
    }

    /// Characters of a word's run typed so far, as a fraction-bearing count: the first lands at once and
    /// the rest follow at a typist's pace, never slower than the word is sung.
    private func typedCount(word: Int, of total: Int, clock: SongClock) -> Double {
        let since = clock.since(word)
        guard since >= 0, total > 0 else { return 0 }
        var span = 0.45
        if let bounds = wordBoundaries, bounds.indices.contains(word + 1), bounds[word + 1] > bounds[word] { span = bounds[word + 1] - bounds[word] }
        let each = max(0.014, min(0.07, span * 0.78 / Double(total)))
        return min(Double(total), 1 + since / each)
    }

    private func shot(in size: CGSize) -> Shot {
        var shot = Shot()
        let time = clock
        let kind = kind
        let unit = min(size.width, size.height * 1.7)
        shot.em = (unit / (kind == .card ? 19 : 11.5) * settings.normalized.textScale).rounded()
        shot.advance = Self.width("0", size: shot.em)
        shot.leading = (shot.em * 1.95).rounded()

        var pieces: [CodeLyric.Piece]
        switch kind {
        case .lyric: pieces = CodeLyric.pieces(current)
        case .waiting: pieces = CodeLyric.comment(current)
        case .card:
            pieces = CodeLyric.comment(current)
            if !trackArtist.isEmpty { pieces += CodeLyric.comment(trackArtist, row: 1).map { var piece = $0; piece.word = -1; return piece } }
        }
        shot.rows = rows(pieces, em: shot.em, advance: shot.advance)
        if kind != .card, !previous.isEmpty, !CodeLyric.isWaiting(previous) {
            shot.before = rows(CodeLyric.pieces(previous), em: shot.em, advance: shot.advance)
        }

        // How much of each word's run is typed, then shared out along its pieces in order.
        var totals: [Int: Int] = [:]
        for piece in pieces { totals[piece.word, default: 0] += piece.text.count }
        var remaining: [Int: Double] = [:]
        for (word, total) in totals { remaining[word] = word < 0 ? Double(total) : typedCount(word: word, of: total, clock: time) }
        var travel = CGPoint.zero
        shot.typed = shot.rows.map { Array(repeating: 0, count: $0.pieces.count) }
        for (rowIndex, row) in shot.rows.enumerated() {
            for (index, piece) in row.pieces.enumerated() {
                let left = remaining[piece.word] ?? 0
                guard left > 0 else { continue }
                let take = min(Double(piece.text.count), left)
                remaining[piece.word] = left - take
                let whole = Int(take.rounded(.down))
                shot.typed[rowIndex][index] = min(piece.text.count, take > Double(whole) ? whole + 1 : whole)
                let shown = String(piece.text.prefix(shot.typed[rowIndex][index]))
                shot.caret = CGPoint(x: row.starts[index] + Self.width(shown, size: shot.em), y: CGFloat(rowIndex) * shot.leading)
                shot.caretRow = rowIndex
                // The camera follows where the typing has reached between characters, not character by character.
                travel = CGPoint(x: row.starts[index] + Self.width(String(piece.text.prefix(whole)), size: shot.em)
                                    + CGFloat(take - Double(whole)) * shot.advance, y: CGFloat(rowIndex) * shot.leading)
            }
        }
        let active = max(0, activeWord)
        shot.typing = time.since(active) >= 0 && time.since(active) < 0.5 || (0.001..<0.999).contains(time.progress(active))

        let number = CodeLyric.lineNumber(identity)
        func lean(_ line: Int) -> Double { (StyleKit.hash(line, 71) - 0.5) * 0.105 }
        shot.focus = CGPoint(x: size.width * (kind == .card ? 0.5 : 0.60), y: size.height * 0.47)
        if kind == .card {
            let widest = shot.rows.map(\.width).max() ?? 0
            shot.camera = CGPoint(x: widest / 2, y: CGFloat(shot.rows.count - 1) * shot.leading / 2)
            shot.angle = still ? 0 : -0.035
            return shot
        }
        if still {
            shot.camera = shot.caret
            return shot
        }
        // The swing from the end of the line above to the start of this one: a third of a second,
        // fast in the middle, with the lens pulled back a little and the picture dragged along.
        let age = max(0, time.lineAge)
        let duration = 0.30
        let u = min(1, age / duration)
        let p = StyleKit.ease(u)
        let from = CGPoint(x: shot.before.last?.width ?? 0, y: -shot.leading)
        shot.camera = CGPoint(x: from.x + (travel.x - from.x) * p, y: from.y + (travel.y - from.y) * p)
        shot.angle = lean(number - 1) + (lean(number) - lean(number - 1)) * p + sin(time.ambient * 0.42) * 0.006
        shot.zoom = 1 - 0.12 * CGFloat(sin(.pi * u)) + 0.012 * CGFloat(sin(time.ambient * 0.31))
        if u < 1 {
            let speed = 3 * pow(1 - u, 2) / duration
            let reach = CGVector(dx: (travel.x - from.x) * speed * 0.035, dy: (travel.y - from.y) * speed * 0.035)
            shot.smear = CGVector(dx: -(reach.dx * cos(shot.angle) - reach.dy * sin(shot.angle)) * shot.zoom,
                                  dy: -(reach.dx * sin(shot.angle) + reach.dy * cos(shot.angle)) * shot.zoom)
        }
        return shot
    }

    var body: some View {
        GeometryReader { geometry in
            let size = geometry.size
            let shot = shot(in: size)
            let picture = Canvas { context, size in
                guard size.width > 40, size.height > 40 else { return }
                draw(context, size: size, shot: shot)
            }
            if Trip.carries("lensFocus"), !offscreen {
                let limit = max(size.width, size.height) * 0.5
                let smear = CGVector(dx: max(-limit, min(limit, shot.smear.dx)), dy: max(-limit, min(limit, shot.smear.dy)))
                picture.layerEffect(Trip.library.lensFocus(.float2(size), .float2(shot.focus),
                                                           .float2(size.width * 0.30, size.height * 0.20), .float(shot.em * 0.085),
                                                           .float2(smear.dx, smear.dy), .float(shot.em * 0.012), .float(0.62)),
                                    maxSampleOffset: CGSize(width: limit + shot.em, height: limit + shot.em))
            } else {
                picture
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(current)
    }

    private func colour(_ role: CodeLyric.Role, _ theme: Theme) -> Color {
        switch role {
        case .me: theme.me
        case .you: theme.you
        case .call: theme.call
        case .plain: theme.plain
        case .mark: theme.mark
        case .comment: theme.comment
        }
    }

    private func draw(_ c: GraphicsContext, size: CGSize, shot: Shot) {
        let theme = theme
        let time = clock
        let kind = kind
        c.fill(Path(CGRect(origin: .zero, size: size)), with: .color(theme.ground))

        var world = c
        world.translateBy(x: shot.focus.x, y: shot.focus.y)
        world.rotate(by: .radians(shot.angle))
        world.scaleBy(x: shot.zoom, y: shot.zoom)
        world.translateBy(x: -shot.camera.x, y: -shot.camera.y)

        let em = shot.em, leading = shot.leading
        let font = Font(Self.face(em) as CTFont)
        let reach = hypot(size.width, size.height) * 2

        // The editor's line highlight sits on the row being typed.
        let bandY = CGFloat(shot.caretRow) * leading
        world.fill(Path(CGRect(x: shot.camera.x - reach, y: bandY - leading * 0.5, width: reach * 2, height: leading)), with: .color(theme.band))

        // Line numbers, in the margin. Only in view when the line has just begun, as in a real close-up.
        let number = CodeLyric.lineNumber(identity)
        let small = Font(Self.face(em * 0.46, weight: .medium) as CTFont)
        func gutter(_ value: Int, y: CGFloat) {
            guard value > 0 else { return }
            world.draw(StyleKit.text(String(value), font: small, color: theme.gutter, in: world), at: CGPoint(x: -shot.advance * 1.7, y: y), anchor: .trailing)
        }

        func set(_ row: Row, y: CGFloat, typed: [Int]?, dim: Double) {
            for (index, piece) in row.pieces.enumerated() {
                let count = typed?[index] ?? piece.text.count
                guard count > 0 else { continue }
                let shown = count >= piece.text.count ? piece.text : String(piece.text.prefix(count))
                let ink = colour(piece.role, theme).opacity(dim)
                let weighted = piece.role == .call || piece.role == .me || piece.role == .you ? Font(Self.face(em, weight: .bold) as CTFont) : font
                world.draw(StyleKit.text(shown, font: weighted, color: ink, in: world), at: CGPoint(x: row.starts[index], y: y), anchor: .leading)
            }
        }

        // The line above, already written.
        for (index, row) in shot.before.enumerated() {
            let y = CGFloat(index - shot.before.count) * leading
            gutter(number - shot.before.count + index, y: y)
            set(row, y: y, typed: nil, dim: 0.78)
        }

        // The word being sung stays selected for as long as it lasts, then lets go.
        if kind == .lyric {
            for (rowIndex, row) in shot.rows.enumerated() {
                for (index, piece) in row.pieces.enumerated() where piece.role != .mark && shot.typed[rowIndex][index] > 0 {
                    let ending = time.sinceEnd(piece.word)
                    let held = ending < 0 ? 1.0 : (still ? 0 : max(0, 1 - ending / 0.32))
                    guard time.since(piece.word) >= 0, held > 0.01 else { continue }
                    let shown = String(piece.text.prefix(shot.typed[rowIndex][index]))
                    let box = CGRect(x: row.starts[index] - em * 0.04, y: CGFloat(rowIndex) * leading - em * 0.62,
                                     width: Self.width(shown, size: em) + em * 0.08, height: em * 1.24)
                    world.fill(Path(box), with: .color(theme.select.opacity(0.92 * held)))
                }
            }
        }

        for (rowIndex, row) in shot.rows.enumerated() {
            let y = CGFloat(rowIndex) * leading
            gutter(number + rowIndex, y: y)
            set(row, y: y, typed: shot.typed[rowIndex], dim: 1)
        }

        // The caret. It holds steady while it types and blinks when it waits, on the song's own clock.
        let lit = still || shot.typing || (time.ambient / 1.06).truncatingRemainder(dividingBy: 1) < 0.56
        let guest = kind == .lyric && number % 2 == 0
        let at = shot.caret
        if guest {
            let name = CodeLyric.identifier(trackArtist.split(whereSeparator: { " ,&;".contains($0) }).first.map(String.init) ?? "")
            let tag = String((name == "_" ? "you" : name).prefix(10))
            let tagFont = Font(Self.face(em * 0.44, weight: .bold) as CTFont)
            let label = StyleKit.text(tag, font: tagFont, color: Color(red: 0.10, green: 0.07, blue: 0.02), in: world)
            let width = label.measure(in: CGSize(width: 2000, height: 200)).width + em * 0.36
            world.fill(Path(CGRect(x: at.x + em * 0.02, y: at.y - em * 0.98, width: em * 0.085, height: em * 1.56)), with: .color(theme.you))
            let flag = CGRect(x: at.x + em * 0.02, y: at.y - em * 1.12, width: width, height: em * 0.62)
            world.fill(Path(roundedRect: flag, cornerRadius: em * 0.09), with: .color(theme.you))
            world.draw(label, at: CGPoint(x: flag.midX, y: flag.midY), anchor: .center)
        } else if lit {
            world.fill(Path(CGRect(x: at.x + em * 0.07, y: at.y - em * 0.60, width: shot.advance * 0.82, height: em * 1.20)), with: .color(theme.caret))
        }
    }
}
