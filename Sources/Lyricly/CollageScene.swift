import SwiftUI
import AppKit

/// How a lyric is cut up for the collage: into phrases of a word or two, each lettered in its own way,
/// a few phrases to a page. Pure, so the cutting is tested without drawing anything.
enum CollageLyric {
    enum Treatment: Int, CaseIterable, Equatable {
        /// Letters cut from different magazines, each on its own scrap.
        case cutout
        /// A fat marker, with a line scrawled under it.
        case marker
        /// One word thrown large and soft, like a slide projected on the wall.
        case glow
        /// Outlines only, printed twice a little out of register.
        case outline
        /// Shaded in with a pen, inside a wobbling outline.
        case hatch
        /// Tall, narrow letters, stretched as far as they will go.
        case tall
        /// The word three times, on three peeling labels.
        case label
        /// Dragged sideways across a scanner.
        case streak
        /// A rubber stamp, boxed.
        case stamp
        /// Thick paint.
        case brush
    }

    struct Chunk: Equatable {
        var words: Range<Int>
        var text: [String]
        var treatment: Treatment
        var page: Int
        var letters: Int { text.reduce(0) { $0 + $1.count } }
    }

    static let loving: Set<String> = ["LOVE", "LOVER", "LOVING", "LOVED", "HEART", "HEARTS", "KISS", "BABY", "DARLING",
                                      "DIL", "PYAAR", "PYAR", "ISHQ", "MOHABBAT", "JAAN"]

    /// A word as the collage letters it: capitals, with the punctuation around it cut away.
    static func word(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .punctuationCharacters)
        return (trimmed.isEmpty ? raw : trimmed).uppercased()
    }

    static func hash(_ index: Int, _ salt: Int = 0) -> Double {
        var value = UInt64(truncatingIfNeeded: index &* 2_654_435_761 &+ salt &* 40_503 &+ 977)
        value ^= value >> 13; value = value &* 1_274_126_177; value ^= value >> 16
        return Double(value % 10_000) / 10_000
    }

    /// Short words keep company ("IS IN"); a long word stands alone. At most three phrases share a page,
    /// and no phrase is lettered the same way as the one before it.
    static func chunks(_ line: String, seed: Int) -> [Chunk] {
        let words = line.split(whereSeparator: \.isWhitespace).map { word(String($0)) }
        var result: [Chunk] = []
        var index = 0, page = 0, onPage = 0, lettersOnPage = 0
        var last: Treatment?
        while index < words.count {
            var end = index + 1, letters = words[index].count
            // A small word never ends a phrase if the next will fit beside it: "THE MORNING", not "THE".
            while end < words.count, end - index < 3,
                  letters + words[end].count <= 8 || (words[end - 1].count <= 3 && letters + words[end].count <= 11) {
                letters += words[end].count; end += 1
            }
            // Nor is a small word left hanging on the end of one: it goes with what follows.
            // (unless that would leave a small word standing alone instead).
            while end - index > 1, end < words.count, words[end - 1].count <= 3, !(end - index == 2 && words[index].count <= 3) {
                end -= 1; letters -= words[end].count
            }
            if onPage == 3 || (onPage > 0 && lettersOnPage + letters > 17) { page += 1; onPage = 0; lettersOnPage = 0 }
            let all = Treatment.allCases
            var pick = all[Int(hash(seed &* 31 &+ result.count, 5) * Double(all.count)) % all.count]
            // Some letterings only suit some phrases.
            if pick == .label, end - index > 1 || letters < 4 { pick = .stamp }
            if pick == .tall, letters > 7 { pick = .hatch }
            if pick == .glow, letters > 9 { pick = .brush }
            if pick == last { pick = all[(pick.rawValue + 3) % all.count] }
            last = pick
            result.append(Chunk(words: index..<end, text: Array(words[index..<end]), treatment: pick, page: page))
            onPage += 1; lettersOnPage += letters
            index = end
        }
        return result
    }
}

/// A page from a sketchbook that will not sit still. The song's cover is redrawn in ballpoint on ruled
/// paper, and every phrase of the lyric is lettered a different way: cut from magazines, scrawled in
/// marker, stamped, hatched, painted. Each word lands as it is sung; a few phrases fill a page, and the
/// page is torn away for the next.
struct CollageScene: View {
    let current: String
    let activeWord: Int
    let wordPosition: Double
    var wordBoundaries: [Double]? = nil
    var playbackTime: Double? = nil
    var artworkURL: URL? = nil
    var identity: String = ""
    var palette: StudioPalette = .album
    var settings: StudioSettings = StudioSettings()
    var motionAmount: Double = 1
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @Environment(\.pictureIsOffscreen) private var offscreen
    private var still: Bool { systemReduceMotion || motionAmount == 0 }
    private var clock: SongClock { SongClock(playbackTime: playbackTime, boundaries: wordBoundaries, wordPosition: wordPosition, activeWord: activeWord) }

    private struct Tone {
        var dark: Bool
        var paper: Color
        var ink: Color
        var scrap: Color
        var rule: Color
        var a: Color
        var b: Color
        var c: Color
        var pen: Color
    }

    private func tone(dark: Bool) -> Tone {
        var a = Color(red: 1.0, green: 0.42, blue: 0.10), b = Color(red: 1.0, green: 0.37, blue: 0.64)
        var c = Color(red: 1.0, green: 0.74, blue: 0.18), pen = Color(red: 0.17, green: 0.21, blue: 0.58)
        if palette != .album {
            a = palette.accent
            b = StyleKit.turned(palette.accent, by: -38, saturation: 0.9, brightness: 1.1)
            c = StyleKit.turned(palette.accent, by: 34, saturation: 0.8, brightness: 1.3)
            pen = StyleKit.mix(palette.accent, Color(red: 0.08, green: 0.09, blue: 0.30), 0.62)
        }
        return dark
            ? Tone(dark: true, paper: Color(red: 0.105, green: 0.062, blue: 0.045), ink: Color(red: 0.97, green: 0.95, blue: 0.90),
                   scrap: Color(red: 0.05, green: 0.05, blue: 0.06), rule: .white.opacity(0.07), a: a, b: b, c: c,
                   pen: StyleKit.mix(Color(red: 0.96, green: 0.86, blue: 0.76), a, 0.18))
            : Tone(dark: false, paper: Color(red: 0.955, green: 0.940, blue: 0.905), ink: Color(red: 0.07, green: 0.07, blue: 0.085),
                   scrap: .white, rule: Color(red: 0.25, green: 0.36, blue: 0.70).opacity(0.17), a: a, b: b, c: c, pen: pen)
    }

    /// What is on the table at this moment: the phrases of the page being made, and how long it has been up.
    private struct Plan {
        var seed = 0
        var chunks: [CollageLyric.Chunk] = []
        var page = 0
        var age = 0.0
        /// 1 at the instant a page is torn away, falling to 0 in a quarter of a second.
        var cut = 0.0
        var dark = false
    }

    private func plan() -> Plan {
        var plan = Plan()
        let time = clock
        plan.seed = CodeLyric.lineNumber(identity)
        var chunks = CollageLyric.chunks(current, seed: plan.seed)
        if CodeLyric.isWaiting(current) { chunks = chunks.map { var chunk = $0; chunk.treatment = .marker; return chunk } }
        let reached = chunks.last { time.since($0.words.lowerBound) >= 0 } ?? chunks.first
        plan.page = reached?.page ?? 0
        plan.chunks = chunks.filter { $0.page == plan.page }
        plan.age = max(0, time.since(plan.chunks.first?.words.lowerBound ?? 0))
        plan.cut = still ? 0 : 1 - StyleKit.ease(plan.age / 0.26)
        plan.dark = ((plan.seed * 2 + plan.page) / 3) % 2 == 1
        return plan
    }

    var body: some View {
        GeometryReader { geometry in
            let size = geometry.size
            let plan = plan()
            let tone = tone(dark: plan.dark)
            let shaded = Trip.carries("lensFocus", "inkSketch") && !offscreen
            ZStack {
                Canvas { context, size in
                    guard size.width > 40, size.height > 40 else { return }
                    paper(context, size: size, tone: tone)
                }
                drawing(size: size, plan: plan, tone: tone, shaded: shaded)
                let words = Canvas { context, size in
                    guard size.width > 40, size.height > 40 else { return }
                    lyric(context, size: size, plan: plan, tone: tone)
                }
                if shaded {
                    // A page torn away drags everything on it, and a cheap lens parts the colours at the edges.
                    let unit = min(size.width, size.height) / 540
                    let way = CollageLyric.hash(plan.seed &* 7 &+ plan.page, 3) < 0.5 ? -1.0 : 1.0
                    words.layerEffect(Trip.library.lensFocus(.float2(size), .float2(size.width / 2, size.height / 2), .float2(size.width * 4, size.height * 4),
                                                             .float(0), .float2(way * plan.cut * size.width * 0.16, plan.cut * size.height * 0.03),
                                                             .float(unit * (1.1 + 7 * plan.cut)), .float(0)),
                                      maxSampleOffset: CGSize(width: size.width * 0.2, height: size.height * 0.1))
                } else {
                    words
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(current)
    }

    // MARK: The page

    private func paper(_ c: GraphicsContext, size: CGSize, tone: Tone) {
        let unit = size.height / 540
        c.fill(Path(CGRect(origin: .zero, size: size)), with: .color(tone.paper))
        if tone.dark {
            // A lamp somewhere off the page.
            c.fill(Path(CGRect(origin: .zero, size: size)), with: .radialGradient(
                Gradient(colors: [tone.a.opacity(0.34), tone.a.opacity(0.10), .clear]),
                center: CGPoint(x: size.width * 0.30, y: size.height * 0.42), startRadius: 0, endRadius: size.width * 0.75))
        }
        var lines = Path()
        var y = 26 * unit
        while y < size.height { lines.move(to: CGPoint(x: 0, y: y)); lines.addLine(to: CGPoint(x: size.width, y: y)); y += 31 * unit }
        c.stroke(lines, with: .color(tone.rule), lineWidth: max(0.7, unit))
        var columns = Path()
        var x = 44 * unit
        while x < size.width { columns.move(to: CGPoint(x: x, y: 0)); columns.addLine(to: CGPoint(x: x, y: size.height)); x += 62 * unit }
        c.stroke(columns, with: .color(tone.rule.opacity(0.5)), lineWidth: max(0.5, unit * 0.7))
        var margin = Path()
        margin.move(to: CGPoint(x: 0, y: size.height - 22 * unit)); margin.addLine(to: CGPoint(x: size.width, y: size.height - 22 * unit))
        c.stroke(margin, with: .color(Color(red: 0.86, green: 0.25, blue: 0.24).opacity(tone.dark ? 0.35 : 0.45)), lineWidth: max(0.8, unit * 1.1))
        // The page darkens toward its edges, as paper does under one lamp.
        c.fill(Path(CGRect(origin: .zero, size: size)), with: .radialGradient(
            Gradient(colors: [.clear, .black.opacity(tone.dark ? 0.46 : 0.13)]),
            center: CGPoint(x: size.width / 2, y: size.height / 2), startRadius: size.height * 0.35, endRadius: size.width * 0.72))
    }

    /// The cover, redrawn in pen. Each page looks at a different part of it, a little closer or further.
    @ViewBuilder private func drawing(size: CGSize, plan: Plan, tone: Tone, shaded: Bool) -> some View {
        let side = (max(size.width, size.height) * 1.12).rounded()
        let key = plan.seed &* 13 &+ plan.page
        let time = clock.ambient
        let zoom = 1.04 + 0.46 * CollageLyric.hash(key, 21) + 0.07 * plan.cut
        let drift = still ? CGSize.zero : CGSize(width: sin(time * 0.11) * side * 0.012, height: cos(time * 0.09) * side * 0.010)
        let offset = CGSize(width: (CollageLyric.hash(key, 22) - 0.5) * side * 0.20 + drift.width,
                            height: (CollageLyric.hash(key, 23) - 0.5) * side * 0.16 + drift.height)
        let cover = TripCover(url: artworkURL).frame(width: side, height: side).clipped()
        Group {
            if shaded {
                // The pen's line is redrawn six times a second and never lands in quite the same place.
                let boil = still ? 0 : (time * 6).rounded(.down)
                cover.layerEffect(Trip.library.inkSketch(.float2(side, side), .color(tone.pen.opacity(tone.dark ? 0.42 : 0.52)),
                                                         .float(1.55), .float(boil.truncatingRemainder(dividingBy: 64))),
                                  maxSampleOffset: CGSize(width: 16, height: 16))
            } else {
                cover.saturation(0).contrast(1.35).opacity(tone.dark ? 0.26 : 0.20).blendMode(tone.dark ? .screen : .multiply)
            }
        }
        .scaleEffect(zoom)
        .offset(offset)
        .frame(width: size.width, height: size.height)
        .clipped()
        .allowsHitTesting(false)
    }

    // MARK: Lettering

    private static var faces: [String: NSFont] = [:]
    private static func named(_ names: [String], weight: NSFont.Weight = .black, rounded: Bool = false) -> NSFont {
        let key = names.joined(separator: "|") + "|\(weight.rawValue)|\(rounded)"
        if let kept = faces[key] { return kept }
        var font = names.lazy.compactMap { NSFont(name: $0, size: 100) }.first ?? NSFont.systemFont(ofSize: 100, weight: weight)
        if names.isEmpty, rounded, let descriptor = font.fontDescriptor.withDesign(.rounded), let round = NSFont(descriptor: descriptor, size: 100) { font = round }
        faces[key] = font
        return font
    }

    private static let magazines = ["HelveticaNeue-CondensedBlack", "Didot-Bold", "Rockwell-Bold", "Futura-Bold", "AmericanTypewriter-Bold", "Georgia-Bold", "Impact"]

    private static func face(_ treatment: CollageLyric.Treatment) -> NSFont {
        switch treatment {
        case .cutout: named(["HelveticaNeue-CondensedBlack"])
        case .marker: named([], weight: .black, rounded: true)
        case .glow, .streak: named(["HelveticaNeue-CondensedBlack", "Impact"])
        case .outline, .hatch: named([], weight: .black)
        case .tall: named(["HelveticaNeue-CondensedBold", "HelveticaNeue-CondensedBlack"])
        case .label: named(["HelveticaNeue-Bold"], weight: .bold)
        case .stamp: named(["Rockwell-Bold", "AmericanTypewriter-Bold"])
        case .brush: named(["MarkerFelt-Wide", "Chalkduster"])
        }
    }

    /// One word set at a hundred points: its letters where the face puts them, baseline at y = 0.
    private struct Word { var letters: [Path] = []; var outline = Path(); var width: CGFloat = 0; var index = 0; var x: CGFloat = 0 }

    private func set(_ text: String, treatment: CollageLyric.Treatment, seed: Int) -> Word {
        var word = Word()
        if treatment == .cutout {
            // Every letter from a different magazine.
            var x: CGFloat = 0
            for (index, character) in text.enumerated() {
                let font = Self.named([Self.magazines[Int(CollageLyric.hash(seed &+ index, 9) * 7) % 7]])
                let run = Trip.glyphs(String(character), font: font)
                var letter = Path()
                for glyph in run { letter.addPath(glyph.path) }
                word.letters.append(letter.offsetBy(dx: x, dy: 0))
                x += (run.last?.maxX ?? 40) + 15
            }
            word.width = max(1, x - 15)
        } else {
            let run = Trip.glyphs(text, font: Self.face(treatment))
            word.letters = run.map(\.path)
            word.width = max(1, run.last?.maxX ?? 1)
        }
        if treatment == .tall {
            word.letters = word.letters.map { $0.applying(CGAffineTransform(scaleX: 0.84, y: 2.35)) }
            word.width *= 0.84
        }
        for letter in word.letters { word.outline.addPath(letter) }
        return word
    }

    /// How tall a phrase stands at a hundred points, in its lettering.
    private func height(_ treatment: CollageLyric.Treatment) -> CGFloat {
        switch treatment {
        case .tall: 190
        case .label: 290
        case .cutout: 122
        case .stamp: 132
        default: 100
        }
    }

    private func lyric(_ c: GraphicsContext, size: CGSize, plan: Plan, tone: Tone) {
        let time = clock
        guard !plan.chunks.isEmpty else { return }
        // Set every phrase, then size each to its share of the page.
        struct Laid { var chunk: CollageLyric.Chunk; var words: [Word]; var width: CGFloat; var height: CGFloat; var scale: CGFloat; var key: Int }
        var laid: [Laid] = []
        for (order, chunk) in plan.chunks.enumerated() {
            let key = plan.seed &* 101 &+ plan.page &* 17 &+ order
            var words: [Word] = []
            var x: CGFloat = 0
            for (offset, text) in chunk.text.enumerated() {
                var word = set(text, treatment: chunk.treatment, seed: key &* 5 &+ offset)
                word.index = chunk.words.lowerBound + offset
                word.x = x
                x += word.width + 30
                words.append(word)
            }
            let width = max(1, x - 30), tall = height(chunk.treatment)
            let share = (0.40 + 0.30 * CollageLyric.hash(key, 31)) * (plan.chunks.count == 1 ? 1.25 : 1)
            let scale = min(size.width * share / width, size.height * (plan.chunks.count == 1 ? 0.56 : 0.34) / tall)
            laid.append(Laid(chunk: chunk, words: words, width: width, height: tall, scale: scale, key: key))
        }
        let gap = size.height * 0.035
        var total = laid.reduce(0) { $0 + $1.height * $1.scale } + gap * CGFloat(laid.count - 1)
        let limit = size.height * 0.84
        if total > limit {
            let squeeze = (limit - gap * CGFloat(laid.count - 1)) / (total - gap * CGFloat(laid.count - 1))
            for index in laid.indices { laid[index].scale *= squeeze }
            total = limit
        }
        let boil = still ? 0 : Int(time.ambient * 8)
        var top = (size.height - total) / 2
        for item in laid {
            let tall = item.height * item.scale
            let centre = CGPoint(x: size.width / 2 + CGFloat(CollageLyric.hash(item.key, 32) - 0.5) * size.width * 0.15, y: top + tall / 2)
            top += tall + gap
            var place = c
            place.translateBy(x: centre.x, y: centre.y)
            place.rotate(by: .radians((CollageLyric.hash(item.key, 33) - 0.5) * 0.17))
            place.scaleBy(x: item.scale, y: item.scale)
            // Lettering sits on a baseline; lift the phrase so its body is centred on its place.
            let lift: CGFloat = item.chunk.treatment == .tall ? item.height * 0.44 : 36
            place.translateBy(x: -item.width / 2, y: lift)
            for word in item.words {
                let age = time.since(word.index)
                guard age >= 0 else { continue }
                let landed = still ? 1 : StyleKit.ease(age / 0.15)
                var hand = place
                let middle = CGPoint(x: word.x + word.width / 2, y: -36)
                hand.translateBy(x: middle.x, y: middle.y)
                let jitter = still ? 0 : CGFloat(CollageLyric.hash(boil &+ word.index &* 7, 41) - 0.5)
                hand.scaleBy(x: 1 + 0.42 * (1 - landed), y: 1 + 0.42 * (1 - landed))
                hand.rotate(by: .radians(Double(jitter) * 0.014 + (1 - landed) * (CollageLyric.hash(word.index, 42) - 0.5) * 0.5))
                hand.translateBy(x: -middle.x + jitter * 1.6, y: -middle.y - jitter * 1.2)
                // One layer for the whole word, so a word arriving fades as one thing and not stroke over fill.
                hand.opacity = min(1, 0.2 + landed)
                hand.drawLayer { layer in
                    var layer = layer
                    letter(&layer, word: word, treatment: item.chunk.treatment, tone: tone, key: item.key &* 3 &+ word.index, boil: boil, age: age)
                }
            }
            if let lastWord = item.words.last, time.since(lastWord.index) >= 0 {
                doodle(place, chunk: item.chunk, width: item.width, height: item.height, tone: tone, key: item.key,
                       age: still ? 9 : time.since(lastWord.index))
            }
        }
    }

    private func letter(_ c: inout GraphicsContext, word: Word, treatment: CollageLyric.Treatment, tone: Tone, key: Int, boil: Int, age: Double) {
        let path = word.outline.offsetBy(dx: word.x, dy: 0)
        let box = path.boundingRect
        func wobble(_ salt: Int, _ amount: CGFloat) -> CGSize {
            CGSize(width: CGFloat(CollageLyric.hash(boil &+ key, salt) - 0.5) * amount, height: CGFloat(CollageLyric.hash(boil &+ key, salt + 1) - 0.5) * amount)
        }
        switch treatment {
        case .cutout:
            // A strip of coloured paper, then each letter on a scrap of its own.
            var strip = c
            strip.rotate(by: .radians((CollageLyric.hash(key, 51) - 0.5) * 0.05))
            strip.fill(Path(box.insetBy(dx: -20, dy: -16)), with: .color(tone.b))
            for (index, letter) in word.letters.enumerated() {
                let shape = letter.offsetBy(dx: word.x, dy: 0)
                let frame = shape.boundingRect.insetBy(dx: -9, dy: -10)
                guard !frame.isEmpty, !frame.isNull else { continue }
                let pick = Int(CollageLyric.hash(key &+ index, 52) * 3)
                var scrap = c
                scrap.translateBy(x: frame.midX, y: frame.midY)
                scrap.rotate(by: .radians((CollageLyric.hash(key &+ index, 53) - 0.5) * 0.22))
                scrap.translateBy(x: -frame.midX, y: -frame.midY)
                scrap.fill(Path(frame), with: .color(pick == 0 ? .white : (pick == 1 ? Color(red: 0.06, green: 0.06, blue: 0.07) : tone.c)))
                scrap.fill(shape, with: .color(pick == 1 ? .white : Color(red: 0.06, green: 0.06, blue: 0.07)))
            }
        case .marker:
            c.stroke(path, with: .color(tone.ink), style: StrokeStyle(lineWidth: 7, lineCap: .round, lineJoin: .round))
            c.fill(path, with: .color(tone.ink))
        case .glow:
            c.drawLayer { layer in
                layer.addFilter(.blur(radius: 13))
                layer.fill(path, with: .color(tone.c))
            }
            c.fill(path.offsetBy(dx: wobble(54, 2).width, dy: 0), with: .color(tone.a))
        case .outline:
            c.stroke(path.offsetBy(dx: 5, dy: 4), with: .color(tone.a), style: StrokeStyle(lineWidth: 3, lineJoin: .round))
            c.stroke(path, with: .color(tone.ink), style: StrokeStyle(lineWidth: 3.4, lineJoin: .round))
        case .hatch:
            var inside = c
            inside.clip(to: path)
            var strokes = Path()
            var x = box.minX - box.height
            while x < box.maxX {
                strokes.move(to: CGPoint(x: x, y: box.maxY + 4)); strokes.addLine(to: CGPoint(x: x + box.height * 0.8, y: box.minY - 4))
                x += 9
            }
            inside.stroke(strokes, with: .color(tone.a), style: StrokeStyle(lineWidth: 5, lineCap: .round))
            inside.fill(Path(box), with: .color(tone.c.opacity(0.30)))
            // The outline goes round twice, and the two never agree.
            let first = wobble(55, 3), second = wobble(57, 4)
            c.stroke(path.offsetBy(dx: first.width, dy: first.height), with: .color(tone.ink), style: StrokeStyle(lineWidth: 3, lineJoin: .round))
            c.stroke(path.offsetBy(dx: second.width, dy: second.height), with: .color(tone.ink.opacity(0.7)), style: StrokeStyle(lineWidth: 1.6, lineJoin: .round))
        case .tall:
            c.fill(path.offsetBy(dx: 5, dy: 5), with: .color(tone.a.opacity(0.85)))
            c.fill(path, with: .color(tone.ink))
        case .label:
            let turns = [-0.11, 0.05, -0.04], sizes: [CGFloat] = [0.74, 1.0, 0.66]
            for row in 0..<3 {
                var sticker = c
                sticker.translateBy(x: box.midX + CGFloat(row - 1) * 16, y: box.midY + CGFloat(row - 1) * 96)
                sticker.rotate(by: .radians(turns[row]))
                sticker.scaleBy(x: sizes[row], y: sizes[row])
                sticker.translateBy(x: -box.midX, y: -box.midY)
                let frame = box.insetBy(dx: -22, dy: -14)
                sticker.fill(Path(roundedRect: frame, cornerRadius: 30), with: .color(tone.scrap.opacity(0.92)))
                sticker.stroke(Path(roundedRect: frame, cornerRadius: 30), with: .color(tone.ink), lineWidth: 3)
                sticker.fill(path, with: .color(tone.ink))
            }
        case .streak:
            let way: CGFloat = CollageLyric.hash(key, 58) < 0.5 ? -1 : 1
            for step in stride(from: 7, through: 1, by: -1) {
                c.fill(path.offsetBy(dx: way * CGFloat(step) * 10, dy: 0),
                       with: .color((step % 2 == 0 ? tone.b : tone.pen).opacity(0.55 * pow(0.74, Double(step)))))
            }
            c.fill(path, with: .color(tone.ink))
            // Three bands of the word slip sideways, as a scanner drags a page.
            for band in 0..<3 {
                let y = box.minY + box.height * CGFloat(CollageLyric.hash(key &+ band, 59))
                var slice = c
                slice.clip(to: Path(CGRect(x: box.minX - 60, y: y, width: box.width + 120, height: 6)))
                slice.fill(path.offsetBy(dx: CGFloat(CollageLyric.hash(boil / 2 &+ key &+ band, 60) - 0.5) * 46, dy: 0), with: .color(tone.a))
            }
        case .stamp:
            let frame = box.insetBy(dx: -20, dy: -16)
            let shift = wobble(61, 1.6)
            c.stroke(Path(frame.offsetBy(dx: shift.width, dy: shift.height)), with: .color(tone.a), lineWidth: 6)
            c.stroke(Path(frame.insetBy(dx: 9, dy: 9)), with: .color(tone.a.opacity(0.8)), lineWidth: 1.8)
            c.fill(path, with: .color(tone.a))
        case .brush:
            c.stroke(path, with: .color(tone.a), style: StrokeStyle(lineWidth: 12, lineCap: .round, lineJoin: .round))
            c.fill(path, with: .color(tone.a))
            c.stroke(path.offsetBy(dx: -3, dy: -4), with: .color(tone.c.opacity(0.75)), style: StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))
        }
    }

    /// What a hand adds once a phrase is down: a heart beside a loving word, a line under a scrawl,
    /// now and then an arrow or a burst. Drawn as a pen would draw it, from one end to the other.
    private func doodle(_ c: GraphicsContext, chunk: CollageLyric.Chunk, width: CGFloat, height: CGFloat, tone: Tone, key: Int, age: Double) {
        let drawn = min(1, max(0, age / 0.34))
        guard drawn > 0 else { return }
        let style = StrokeStyle(lineWidth: 4.2, lineCap: .round, lineJoin: .round)
        if chunk.text.contains(where: CollageLyric.loving.contains) {
            var heart = Path()
            heart.move(to: CGPoint(x: 0, y: 30))
            heart.addCurve(to: CGPoint(x: 0, y: -22), control1: CGPoint(x: -64, y: -10), control2: CGPoint(x: -30, y: -64))
            heart.addCurve(to: CGPoint(x: 0, y: 30), control1: CGPoint(x: 30, y: -64), control2: CGPoint(x: 64, y: -10))
            var place = c
            place.translateBy(x: width + 62, y: -44)
            place.rotate(by: .radians(0.16))
            place.scaleBy(x: 1.25 * (0.6 + 0.4 * drawn), y: 1.25 * (0.6 + 0.4 * drawn))
            place.fill(heart.applying(CGAffineTransform(scaleX: 1.34, y: 1.34)), with: .color(.white))
            place.fill(heart, with: .color(tone.b))
            return
        }
        let pick = CollageLyric.hash(key, 71)
        if chunk.treatment == .marker || pick < 0.22 {
            var line = Path()
            line.move(to: CGPoint(x: -6, y: 22))
            var x: CGFloat = -6
            var up = true
            while x < width + 6 { x += 26; line.addQuadCurve(to: CGPoint(x: x, y: 22), control: CGPoint(x: x - 13, y: up ? 10 : 34)); up.toggle() }
            c.stroke(line.trimmedPath(from: 0, to: drawn), with: .color(chunk.treatment == .marker ? tone.a : tone.ink), style: style)
        } else if pick < 0.44 {
            var arrow = Path()
            arrow.move(to: CGPoint(x: width + 22, y: -92))
            arrow.addCurve(to: CGPoint(x: width + 70, y: 4), control1: CGPoint(x: width + 96, y: -100), control2: CGPoint(x: width + 30, y: -30))
            arrow.move(to: CGPoint(x: width + 44, y: -8)); arrow.addLine(to: CGPoint(x: width + 70, y: 4)); arrow.addLine(to: CGPoint(x: width + 80, y: -22))
            c.stroke(arrow.trimmedPath(from: 0, to: drawn), with: .color(tone.ink), style: style)
        } else if pick < 0.60 {
            var burst = Path()
            for ray in 0..<7 {
                let angle = Double(ray) * 2 * .pi / 7 + 0.3
                burst.move(to: CGPoint(x: -52 + cos(angle) * 10, y: -height * 0.55 - 30 + sin(angle) * 10))
                burst.addLine(to: CGPoint(x: -52 + cos(angle) * 30, y: -height * 0.55 - 30 + sin(angle) * 30))
            }
            c.stroke(burst.trimmedPath(from: 0, to: drawn), with: .color(tone.a), style: StrokeStyle(lineWidth: 5, lineCap: .round))
        }
    }
}
