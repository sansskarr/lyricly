import SwiftUI
import AppKit

/// The lyric scrawled by hand, a phrase at a time, white on black or now and then black on white. Every
/// word is in a different hand: fat bubble letters, a loaded brush, a scratchy pen going over itself,
/// blocks knocked out of scribbled shading, a thin running script. Each word is written as it is sung,
/// and nothing holds still: the whole page is redrawn eight times a second, never quite the same.
struct ScrawlScene: View {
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
    @Environment(\.pictureIsOffscreen) private var offscreen
    private var still: Bool { systemReduceMotion || motionAmount == 0 }
    private var clock: SongClock { SongClock(playbackTime: playbackTime, boundaries: wordBoundaries, wordPosition: wordPosition, activeWord: activeWord) }

    private enum Hand: Int, CaseIterable { case bubble, brush, scratch, block, script }

    private func face(_ hand: Hand) -> NSFont {
        switch hand {
        case .bubble:
            let base = NSFont.systemFont(ofSize: 100, weight: .black)
            return base.fontDescriptor.withDesign(.rounded).flatMap { NSFont(descriptor: $0, size: 100) } ?? base
        case .brush: return Lettering.face(["SignPainter-HouseScript", "BrushScriptMT", "MarkerFelt-Wide"])
        case .scratch: return Lettering.face(["HelveticaNeue-CondensedBold", "HelveticaNeue-CondensedBlack"], weight: .bold)
        case .block: return Lettering.face(["Impact", "HelveticaNeue-CondensedBlack"])
        case .script: return Lettering.face(["SnellRoundhand-Bold", "Zapfino", "SnellRoundhand"])
        }
    }

    var body: some View {
        GeometryReader { geometry in
            let size = geometry.size
            let page = Canvas { context, size in
                guard size.width > 40, size.height > 40 else { return }
                draw(context, size: size)
            }
            if Trip.carries("handWobble"), !offscreen {
                let short = min(size.width, size.height)
                let boil = still ? 0 : (clock.ambient * 8).rounded(.down).truncatingRemainder(dividingBy: 97)
                page.distortionEffect(Trip.library.handWobble(.float2(size), .float(short * 0.011), .float(boil)),
                                      maxSampleOffset: CGSize(width: short * 0.02, height: short * 0.02))
            } else {
                page
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(current)
    }

    private func draw(_ c: GraphicsContext, size: CGSize) {
        let time = clock
        let moment = PhraseMoment(line: current, identity: identity, clock: time)
        let W = size.width, H = size.height, short = min(W, H)
        let key = moment.key
        let onPaper = CollageLyric.hash(key, 81) < 0.26
        let dark = Color(red: 0.02, green: 0.02, blue: 0.02)
        let ground: Color, ink: Color
        if palette == .album {
            ground = onPaper ? Color(red: 0.985, green: 0.985, blue: 0.98) : dark
            ink = onPaper ? dark : Color(red: 0.97, green: 0.97, blue: 0.96)
        } else {
            ground = onPaper ? StyleKit.mix(palette.accent, .white, 0.80) : StyleKit.mix(palette.accent, .black, 0.90)
            ink = onPaper ? StyleKit.mix(palette.accent, .black, 0.88) : StyleKit.mix(palette.accent, .white, 0.55)
        }
        c.fill(Path(CGRect(origin: .zero, size: size)), with: .color(ground))
        let boil = still ? 0 : Int(time.ambient * 8)
        func shake(_ seed: Int, _ amount: CGFloat) -> CGSize {
            CGSize(width: CGFloat(CollageLyric.hash(boil &+ seed, 82) - 0.5) * amount, height: CGFloat(CollageLyric.hash(boil &+ seed, 83) - 0.5) * amount)
        }

        if CodeLyric.isWaiting(current) {
            // Music without words: a pen going round and round, one more turn for each beat of the wait.
            for mark in 0..<3 where time.since(mark) >= 0 {
                let drawn = still ? 1 : min(1, time.since(mark) / 0.5)
                for pass in 0..<3 {
                    let radius = short * (0.07 + 0.085 * CGFloat(mark)) + CGFloat(pass) * short * 0.008
                    let off = shake(mark &* 7 &+ pass, short * 0.012)
                    let ring = Path(ellipseIn: CGRect(x: W / 2 - radius + off.width, y: H / 2 - radius * 0.92 + off.height, width: radius * 2, height: radius * 1.84))
                    c.stroke(ring.trimmedPath(from: 0, to: drawn), with: .color(ink), style: StrokeStyle(lineWidth: short * 0.0045, lineCap: .round))
                }
            }
            return
        }
        guard let chunk = moment.chunk else { return }

        // Each word its own hand, and no two neighbours the same.
        var hands: [Hand] = []
        for row in chunk.text.indices {
            var hand = Hand.allCases[Int(CollageLyric.hash(key &* 3 &+ row, 84) * Double(Hand.allCases.count)) % Hand.allCases.count]
            if hand == hands.last { hand = Hand.allCases[(hand.rawValue + 2) % Hand.allCases.count] }
            hands.append(hand)
        }
        // Capitals for the hands that print, the lyric's own case for the hands that write.
        let texts = chunk.text.enumerated().map { row, text -> String in
            guard [.brush, .script].contains(hands[row]), moment.written.indices.contains(chunk.words.lowerBound + row) else { return text }
            return moment.written[chunk.words.lowerBound + row].lowercased()
        }
        let rows = texts.enumerated().map { Lettering.row([$1], first: chunk.words.lowerBound + $0, font: face(hands[$0])) }
        let gap = H * 0.05
        let budget = (H * 0.80 - gap * CGFloat(rows.count - 1)) / CGFloat(rows.count)
        // Measured by the ink itself: a hand's flourishes and a script's marks above the line count too.
        let boxes = rows.map { $0.words.first?.path.boundingRect ?? CGRect(x: 0, y: -70, width: $0.width, height: 82) }
        let scales = boxes.map { min(W * 0.72 / max(1, $0.width), budget / max(1, $0.height)) }
        let total = zip(boxes, scales).reduce(0) { $0 + $1.0.height * $1.1 } + gap * CGFloat(rows.count - 1)
        var y = (H - total) / 2
        for (index, row) in rows.enumerated() {
            let s = scales[index], box = boxes[index]
            let top = y
            y += box.height * s + gap
            guard let word = row.words.first else { continue }
            let since = time.since(word.index)
            guard since >= 0 else { continue }
            let written = still ? 1 : min(1, since / 0.34)
            let seed = key &* 11 &+ index
            var place = c
            let slack = max(0, W * 0.90 - box.width * s)
            place.translateBy(x: W / 2 + CGFloat(CollageLyric.hash(seed, 85) - 0.5) * min(W * 0.07, slack), y: top + box.height * s / 2)
            place.rotate(by: .radians((CollageLyric.hash(seed, 86) - 0.5) * 0.10))
            place.scaleBy(x: s, y: s)
            place.translateBy(x: -box.midX, y: -box.midY)
            let shading = GraphicsContext.Shading.color(ink)
            switch hands[index] {
            case .bubble:
                // Fat outlines, each letter knocked a little off its neighbour, gone over twice.
                for (place2, letter) in word.letters.enumerated() {
                    let box = letter.boundingRect
                    guard !box.isNull else { continue }
                    var one = place
                    one.translateBy(x: box.midX, y: box.midY)
                    one.rotate(by: .radians((CollageLyric.hash(seed &+ place2, 87) - 0.5) * 0.30))
                    one.translateBy(x: -box.midX, y: -box.midY)
                    let off = shake(seed &+ place2, 2.6)
                    one.stroke(letter.trimmedPath(from: 0, to: written), with: shading, style: StrokeStyle(lineWidth: 6.5, lineCap: .round, lineJoin: .round))
                    one.stroke(letter.offsetBy(dx: off.width, dy: off.height).trimmedPath(from: 0, to: written), with: .color(ink.opacity(0.7)),
                               style: StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))
                }
            case .brush:
                // A loaded brush: the stroke is laid down first and the paint fills in behind it.
                place.stroke(word.path.trimmedPath(from: 0, to: written), with: shading, style: StrokeStyle(lineWidth: 5.5, lineCap: .round, lineJoin: .round))
                place.fill(word.path, with: .color(ink.opacity(max(0, written * 1.6 - 0.6))))
            case .scratch:
                // A pen with no patience: the outline three times over, none of them agreeing.
                for pass in 0..<3 {
                    let off = shake(seed &* 5 &+ pass, 5.5)
                    place.stroke(word.path.offsetBy(dx: off.width, dy: off.height).trimmedPath(from: 0, to: written), with: .color(ink.opacity(pass == 0 ? 1 : 0.75)),
                                 style: StrokeStyle(lineWidth: pass == 0 ? 2.6 : 1.5, lineCap: .round, lineJoin: .round))
                }
            case .block:
                // Shading scribbled across the whole word, and the letters left as the paper showing through.
                let box = word.path.boundingRect.insetBy(dx: -16, dy: -14)
                var shade = Path()
                let strokes = Int(110 * written)
                for stroke in 0..<strokes {
                    let x = box.minX + box.width * CGFloat(CollageLyric.hash(seed &+ stroke, 88))
                    let top = box.minY + box.height * CGFloat(CollageLyric.hash(seed &+ stroke, 89)) * 0.5
                    let lean = CGFloat(CollageLyric.hash(seed &+ stroke, 90) - 0.5) * 26
                    shade.move(to: CGPoint(x: x, y: top))
                    shade.addLine(to: CGPoint(x: x + lean, y: min(box.maxY, top + box.height * (0.35 + 0.5 * CGFloat(CollageLyric.hash(boil &+ seed &+ stroke, 91))))))
                }
                place.stroke(shade, with: shading, style: StrokeStyle(lineWidth: 3.2, lineCap: .round))
                place.fill(word.path, with: .color(ground))
                place.stroke(word.path, with: shading, style: StrokeStyle(lineWidth: 3.4, lineJoin: .round))
            case .script:
                // A thin running hand, written once and gone over lightly.
                place.stroke(word.path.trimmedPath(from: 0, to: written), with: shading, style: StrokeStyle(lineWidth: 2.4, lineCap: .round, lineJoin: .round))
                let off = shake(seed, 2.4)
                place.stroke(word.path.offsetBy(dx: off.width, dy: off.height).trimmedPath(from: 0, to: written), with: .color(ink.opacity(0.6)),
                             style: StrokeStyle(lineWidth: 1.2, lineCap: .round, lineJoin: .round))
                place.fill(word.path, with: .color(ink.opacity(max(0, written * 1.5 - 0.7))))
            }
        }

        // Now and then the pen digs in beside the words: a knot of scribble.
        if CollageLyric.hash(key, 95) < 0.34, moment.sung(time) > 0 {
            let at = CGPoint(x: W * (CollageLyric.hash(key, 96) < 0.5 ? 0.12 : 0.88), y: H * CGFloat(0.2 + 0.6 * CollageLyric.hash(key, 97)))
            var knot = Path()
            let turns = Int(22 * (still ? 1 : min(1, moment.age / 0.5)))
            knot.move(to: at)
            for turn in 0..<turns {
                let angle = CollageLyric.hash(key &+ turn, 98) * 2 * .pi
                let reach = short * CGFloat(0.02 + 0.06 * CollageLyric.hash(boil / 2 &+ key &+ turn, 99))
                knot.addLine(to: CGPoint(x: at.x + CGFloat(cos(angle)) * reach, y: at.y + CGFloat(sin(angle)) * reach))
            }
            c.stroke(knot, with: .color(ink), style: StrokeStyle(lineWidth: short * 0.0032, lineCap: .round, lineJoin: .round))
        }
    }
}
