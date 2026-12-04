import SwiftUI
import AppKit

/// One phrase at a time, in an italic serif on a field of flat colour, and never just written down:
/// the words are tumbled, tiled into wallpaper, run out along the spokes of a sun, wound round a ring.
/// Whatever the pattern, it is made only of words already sung, and grows as the phrase does.
struct RefrainScene: View {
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

    /// A field and the ink that reads on it.
    private func field(_ choice: Int) -> (ground: Color, ink: Color) {
        let black = Color(red: 0.02, green: 0.02, blue: 0.025), white = Color(red: 0.985, green: 0.985, blue: 0.98)
        if palette == .album {
            switch choice {
            case 0: return (black, white)
            case 1: return (Color(red: 0.35, green: 0.0, blue: 0.88), white)
            case 2: return (Color(red: 0.985, green: 0.71, blue: 0.955), black)
            case 3: return (Color(red: 0.99, green: 0.71, blue: 0.0), black)
            default: return (white, black)
            }
        }
        let accent = palette.accent
        switch choice {
        case 0: return (StyleKit.mix(accent, .black, 0.70), white)
        case 1: return (StyleKit.mix(accent, .black, 0.25), white)
        case 2: return (StyleKit.mix(accent, .white, 0.62), black)
        case 3: return (StyleKit.turned(StyleKit.mix(accent, .white, 0.25), by: 48), black)
        default: return (StyleKit.mix(accent, .white, 0.52), black)
        }
    }

    private static let serif = ["Didot-Italic", "BodoniSvtyTwoITCTT-BookIta", "Baskerville-Italic", "Georgia-Italic"]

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
        let W = size.width, H = size.height, short = min(W, H)
        let centre = CGPoint(x: W / 2, y: H / 2)
        let tone = field(moment.turn(5, salt: 21))
        c.fill(Path(CGRect(origin: .zero, size: size)), with: .color(tone.ground))
        guard let chunk = moment.chunk else { return }
        let key = moment.key
        let font = Lettering.face(Self.serif, weight: .regular)
        let t = still ? 0 : time.ambient
        let sungCount = moment.sung(time)
        guard sungCount > 0 else { return }

        // Every phrase lands: set a little large, it settles into place, and then only breathes.
        let landing = still ? 0 : 1 - StyleKit.ease(moment.age / 0.30)
        var c = c
        c.translateBy(x: centre.x, y: centre.y)
        let breath = 1 + 0.07 * landing + (still ? 0 : 0.007 * sin(t * 0.6))
        c.scaleBy(x: breath, y: breath)
        c.translateBy(x: -centre.x, y: -centre.y)

        /// The face's hairlines are finer than a screen across a room can hold, so every letter is drawn a
        /// touch heavier than it was cut.
        func set(_ context: GraphicsContext, _ path: Path) {
            context.fill(path, with: .color(tone.ink))
            context.stroke(path, with: .color(tone.ink), style: StrokeStyle(lineWidth: 1.3, lineJoin: .round))
        }

        if CodeLyric.isWaiting(current) {
            // Music without words: three marks, one for each beat of the wait, each with a small bow.
            for mark in 0..<3 {
                let since = time.since(mark)
                guard since >= 0 else { continue }
                let bow = still ? 0 : sin(min(1, since / 0.5) * .pi) * short * 0.03
                let radius = short * 0.034
                c.fill(Path(ellipseIn: CGRect(x: centre.x + CGFloat(mark - 1) * short * 0.17 - radius, y: centre.y - radius - bow, width: radius * 2, height: radius * 2)),
                       with: .color(tone.ink))
            }
            return
        }

        let words = chunk.words.map { moment.written.indices.contains($0) ? moment.written[$0] : "" }
        let said = Array(words.prefix(sungCount))
        let phrase = said.joined(separator: " ")
        let progress = still ? 1 : moment.progress(time)

        var layout = ReviewAid.layout.map { $0 % 6 } ?? Int(CollageLyric.hash(key, 22) * 6) % 6
        let letters = words.reduce(0) { $0 + $1.count }
        if (layout == 1 || layout == 3), letters > 11 { layout = 2 }
        if layout == 5, words.count > 2 { layout = 0 }
        if layout == 4, letters > 8 { layout = 0 }

        switch layout {
        case 0:
            // Written large. Each letter drops in on its own tilt, a beat after the one before, and settles
            // as its word is sung, though never quite straight.
            let rows = words.enumerated().map { Lettering.row([$1], first: chunk.words.lowerBound + $0, font: font) }
            let widest = rows.map(\.width).max() ?? 1
            // Scripts with marks above and below the line need more room between rows.
            let pitch: CGFloat = words.contains(where: KineticPhrase.needsNativeShaping) ? 112 : 86
            let s = min(W * 0.76 / widest, H * 0.74 / (CGFloat(rows.count) * pitch + 44))
            let top = centre.y - CGFloat(rows.count - 1) * pitch * s / 2
            for (order, row) in rows.enumerated() {
                guard let word = row.words.first, time.since(word.index) >= 0 else { continue }
                let left = centre.x - row.width * s / 2 + CGFloat(CollageLyric.hash(key &+ order, 23) - 0.5) * W * 0.07
                let baseline = top + CGFloat(order) * pitch * s + 30 * s
                for (place, letter) in word.letters.enumerated() {
                    let box = letter.boundingRect
                    guard !box.isNull, !box.isEmpty else { continue }
                    let age = time.since(word.index) - (still ? 0 : Double(place) * 0.035)
                    guard age >= 0 else { continue }
                    let settle = still ? 1 : StyleKit.ease(age / 0.5)
                    let seed = key &* 7 &+ word.index &* 31 &+ place
                    let lean = (CollageLyric.hash(seed, 24) - 0.5) * (0.42 + 1.5 * (1 - settle)) + sin(t * 0.9 + Double(place)) * 0.05
                    var hand = c
                    hand.translateBy(x: left + box.midX * s,
                                     y: baseline + box.midY * s + CGFloat(CollageLyric.hash(seed, 25) - 0.5) * 18 * s - CGFloat(1 - settle) * 46 * s)
                    hand.rotate(by: .radians(lean))
                    hand.scaleBy(x: s, y: s)
                    hand.translateBy(x: -box.midX, y: -box.midY)
                    hand.opacity = min(1, 0.25 + settle * 1.5)
                    set(hand, letter)
                }
            }
        case 1:
            // A sun: the phrase run out along eight spokes from a small clear centre, growing outward as it is sung.
            let row = Lettering.row([phrase], font: font, tracking: 30)
            let spokes = 8
            let reach = hypot(W, H) * 0.56
            let s = min(short * 0.50 / row.width, short * 0.14 / 100)
            // The spokes start far enough out that the letters of one do not run into the next.
            let hub = max(short * 0.13, s * 112)
            let grown = still ? 1 : StyleKit.ease(min(1, progress / 0.7))
            var rays = c
            let lit = hub + (reach - hub) * grown
            rays.clip(to: Path(ellipseIn: CGRect(x: centre.x - lit, y: centre.y - lit, width: lit * 2, height: lit * 2)))
            for spoke in 0..<spokes {
                var along = hub
                while along < reach {
                    var arm = rays
                    arm.translateBy(x: centre.x, y: centre.y)
                    arm.rotate(by: .radians(Double(spoke) * 2 * .pi / Double(spokes) + t * 0.09 + CollageLyric.hash(key, 31)))
                    arm.translateBy(x: along, y: 30 * s)
                    arm.scaleBy(x: s, y: s)
                    set(arm, row.words[0].path)
                    along += (row.width + 80) * s
                }
            }
        case 2:
            // Wallpaper: the phrase in rows from edge to edge, each row sliding against the next.
            let row = Lettering.row([phrase], font: font)
            let s = H / 8.6 / 100
            let pitch = (row.width + 64) * s
            let lines = Int((H / (116 * s)).rounded(.up)) + 1
            let shown = max(1, Int((min(1, progress / 0.75) * Double(lines)).rounded(.up)))
            for line in 0..<min(lines, shown) {
                let slide = CGFloat(t) * 15 * (line % 2 == 0 ? 1 : -1) + CGFloat(line % 2) * pitch / 2
                var x = (slide.truncatingRemainder(dividingBy: pitch)) - pitch
                while x < W {
                    var place = c
                    place.translateBy(x: x, y: (CGFloat(line) + 0.70) * 116 * s)
                    place.scaleBy(x: s, y: s)
                    set(place, row.words[0].path)
                    x += pitch
                }
            }
        case 3:
            // Wound round a ring and growing as it goes, like a shell.
            let row = Lettering.row([phrase], font: font, tracking: 6)
            let turns = 1.20 * min(1, progress / 0.8) + 0.40
            var angle = t * 0.14 - .pi * 0.9
            let begin = angle
            let end = angle + turns * 2 * .pi
            var guardCount = 0
            while angle < end, guardCount < 60 {
                guardCount += 1
                let along = (angle - begin) / (3.2 * .pi)
                let radius = short * (0.19 + 0.30 * along)
                let s = short * (0.070 + 0.17 * along) / 100
                var place = c
                place.translateBy(x: centre.x + CGFloat(cos(angle)) * radius, y: centre.y + CGFloat(sin(angle)) * radius)
                place.rotate(by: .radians(angle + .pi / 2))
                place.scaleBy(x: s, y: s)
                set(place, row.words[0].path)
                angle += Double((row.width + 38) * s / radius)
            }
        case 4:
            // Said once in the middle, and again, smaller, in each corner of the field as it is sung.
            let row = Lettering.row([phrase], font: font)
            let main = min(W * 0.46 / row.width, H * 0.30 / 100)
            let places: [(x: CGFloat, y: CGFloat, size: CGFloat)] = [(0.50, 0.50, 1.0), (0.17, 0.20, 0.36), (0.82, 0.80, 0.42), (0.80, 0.17, 0.26),
                                                                    (0.20, 0.84, 0.30), (0.50, 0.11, 0.20), (0.52, 0.91, 0.22)]
            let shown = max(1, Int((min(1, progress / 0.8) * Double(places.count)).rounded(.up)))
            for (index, spot) in places.prefix(shown).enumerated() {
                let s = min(main * spot.size, W * (index == 0 ? 0.46 : 0.27) / row.width)
                let bob = CGFloat(sin(t * 0.5 + Double(index) * 1.7)) * H * 0.008
                var place = c
                place.translateBy(x: W * spot.x - row.width * s / 2, y: H * spot.y + 30 * s + bob)
                place.scaleBy(x: s, y: s)
                set(place, row.words[0].path)
            }
        default:
            // Simply said: the newest word alone in the middle, modest or very large.
            let row = Lettering.row([said[said.count - 1]], font: font)
            let large = CollageLyric.hash(key, 30) < 0.6
            let s = min(W * 0.78 / row.width, H * (large ? 0.40 : 0.16) / 100)
            var place = c
            place.translateBy(x: centre.x - row.width * s / 2, y: centre.y + 30 * s)
            place.scaleBy(x: s, y: s)
            set(place, row.words[0].path)
        }
    }
}
