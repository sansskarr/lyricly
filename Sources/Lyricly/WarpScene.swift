import SwiftUI
import AppKit

/// A type poster in two inks that will not stay flat. One phrase at a time, in a heavy condensed face:
/// tiled into a hall of rows that swells toward you, set so large it has to slide past, stacked into a
/// turning coil of its own outlines, or thrown down letter by letter as blocks that right themselves.
/// The two inks trade places from phrase to phrase.
struct WarpScene: View {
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

    private enum Layout: Int, CaseIterable { case hall, passing, coil, blocks }

    private func layout(_ moment: PhraseMoment) -> Layout {
        let all = Layout.allCases
        return all[ReviewAid.layout.map { $0 % all.count } ?? moment.turn(all.count, salt: 71)]
    }

    var body: some View {
        GeometryReader { geometry in
            let size = geometry.size
            let moment = PhraseMoment(line: current, identity: identity, clock: clock)
            let layout = layout(moment)
            let sheet = Canvas { context, size in
                guard size.width > 40, size.height > 40 else { return }
                draw(context, size: size, moment: moment, layout: layout)
            }
            if layout == .hall, Trip.carries("typeHall"), !offscreen {
                // The hall swells toward you, a little more as each word lands.
                let pulse = Trip.pulse(clock, word: activeWord, still: still)
                sheet.distortionEffect(Trip.library.typeHall(.float2(size), .float2(size.width / 2, size.height / 2), .float(0.78 + 0.22 * pulse)),
                                       maxSampleOffset: CGSize(width: size.width * 0.3, height: size.height * 0.3))
            } else {
                sheet
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(current)
    }

    private func draw(_ c: GraphicsContext, size: CGSize, moment: PhraseMoment, layout: Layout) {
        let time = clock
        let W = size.width, H = size.height, short = min(W, H)
        let key = moment.key
        let black = Color(red: 0.045, green: 0.04, blue: 0.045)
        let blush = palette == .album ? Color(red: 0.965, green: 0.765, blue: 0.69) : StyleKit.mix(palette.accent, .white, 0.50)
        let swapped = moment.turn(2, salt: 72) == 1
        let ground = swapped ? black : blush, ink = swapped ? blush : black
        c.fill(Path(CGRect(origin: .zero, size: size)), with: .color(ground))
        guard let chunk = moment.chunk else { return }
        let sung = moment.sung(time)
        guard sung > 0 else { return }
        let font = Lettering.face(["HelveticaNeue-CondensedBlack", "Impact"])
        let cap = font.capHeight
        let t = still ? 0 : time.ambient
        let said = Array(chunk.text.prefix(sung))
        let newest = said[said.count - 1]
        let newestIndex = chunk.words.lowerBound + sung - 1
        let age = max(0, time.since(newestIndex))

        switch layout {
        case .hall:
            // Rows of the phrase from edge to edge, small along the middle and growing toward the top and
            // bottom, every other row struck out of a bar of ink. The rows travel outward without end.
            let row = Lettering.row([said.joined(separator: " ")], font: font, tracking: 8)
            let depth = 7
            let travel = (t * 0.22).truncatingRemainder(dividingBy: 1)
            for side in [-1.0, 1.0] {
                for step in 0..<depth {
                    let near = (Double(step) + travel) / Double(depth), far = (Double(step) + 1 + travel) / Double(depth)
                    let y0 = H / 2 + CGFloat(side) * H * 0.5 * CGFloat(pow(near, 1.9)), y1 = H / 2 + CGFloat(side) * H * 0.5 * CGFloat(pow(far, 1.9))
                    let band = CGRect(x: 0, y: min(y0, y1), width: W, height: abs(y1 - y0))
                    guard band.height > 2 else { continue }
                    let s = band.height * 0.80 / cap
                    let struck = (step + (side > 0 ? 1 : 0)) % 2 == 0
                    if struck { c.fill(Path(band.insetBy(dx: 0, dy: band.height * 0.04)), with: .color(ink)) }
                    let pitch = (row.width + 46) * s
                    var x = W / 2 - pitch * 0.5 * CGFloat(Int(W / pitch) + 3) + CGFloat(step % 2) * pitch * 0.4
                    while x < W {
                        var place = c
                        place.translateBy(x: x, y: band.midY + cap * s / 2)
                        place.scaleBy(x: s, y: s)
                        place.fill(row.words[0].path, with: .color(struck ? ground : ink))
                        x += pitch
                    }
                }
            }
            // The hall is the setting; the phrase itself is said once, flat and large, on a bar across the middle.
            let plain = Lettering.row([said.joined(separator: " ")], font: font, tracking: 4)
            let size = min(W * 0.60 / plain.width, H * 0.13 / cap)
            let bar = CGRect(x: 0, y: H / 2 - cap * size * 0.95, width: W, height: cap * size * 1.9)
            c.fill(Path(bar), with: .color(ink))
            var middle = c
            middle.translateBy(x: (W - plain.width * size) / 2, y: H / 2 + cap * size / 2)
            middle.scaleBy(x: size, y: size)
            middle.fill(plain.words[0].path, with: .color(ground))
        case .passing:
            // As large as the sheet will hold with every letter of it in view. It comes in from the right and stops.
            let row = Lettering.row([newest], font: font, tracking: 2)
            let box = row.words[0].path.boundingRect
            let s = min(W * 0.92 / max(1, box.width), H * 0.72 / max(1, box.height))
            let arrive = still ? 1 : StyleKit.ease(age / 0.30)
            var place = c
            place.translateBy(x: W / 2 + W * 0.9 * CGFloat(1 - arrive), y: H * 0.55)
            place.scaleBy(x: s, y: s)
            place.translateBy(x: -box.midX, y: -box.midY)
            place.fill(row.words[0].path, with: .color(ink))
            if sung > 1 {
                // What was sung before it runs small along the top, struck out of a bar.
                let before = Lettering.row([said.dropLast().joined(separator: " ")], font: font, tracking: 6)
                let small = H * 0.055 / cap
                c.fill(Path(CGRect(x: 0, y: H * 0.035, width: W, height: H * 0.085)), with: .color(ground))
                var x: CGFloat = W * 0.03
                while x < W {
                    var label = c
                    label.translateBy(x: x, y: H * 0.105)
                    label.scaleBy(x: small, y: small)
                    label.fill(before.words[0].path, with: .color(ink))
                    x += (before.width + 60) * small
                }
            }
        case .coil:
            // The newest word on a stack of its own outlines, each a little larger and turned a little further.
            let row = Lettering.row([newest], font: font, tracking: 2)
            let s = min(W * 0.52 / row.width, H * 0.30 / cap)
            let unwound = still ? 0 : 1 - StyleKit.ease(age / 0.7)
            let twist = 0.050 + 0.030 * sin(t * 0.42) + 0.16 * unwound
            let plates = 20
            for plate in stride(from: plates, through: 0, by: -1) {
                let k = Double(plate)
                var place = c
                place.translateBy(x: W / 2 + CGFloat(cos(k * 0.33 + t * 0.35)) * CGFloat(k) * short * 0.010,
                                  y: H / 2 + CGFloat(sin(k * 0.33 + t * 0.35)) * CGFloat(k) * short * 0.010)
                place.rotate(by: .radians(k * twist))
                let scale = s * CGFloat(1 + 0.062 * k)
                place.scaleBy(x: scale, y: scale)
                place.translateBy(x: -row.width / 2, y: cap / 2)
                place.fill(row.words[0].path, with: .color(plate == 0 ? ink : ground))
                place.stroke(row.words[0].path, with: .color(ink), style: StrokeStyle(lineWidth: plate == 0 ? 0 : 1.6 / (1 + 0.062 * k), lineJoin: .round))
            }
        case .blocks:
            // Thrown down letter by letter. Each is a block of ink with its letter struck out, and each
            // rights itself into the line a beat after it lands.
            let row = Lettering.row(chunk.text, first: chunk.words.lowerBound, font: font, gap: 70)
            let tall = max(cap, row.words.map { $0.path.boundingRect.height }.max() ?? cap)
            let s = min(W * 0.84 / (row.width + 60), H * 0.26 / tall)
            let left = (W - row.width * s) / 2
            for word in row.words {
                let since = time.since(word.index)
                guard since >= 0 else { continue }
                for (place, letter) in word.letters.enumerated() {
                    let box = letter.boundingRect
                    guard !box.isNull, !box.isEmpty else { continue }
                    let landed = still ? 1 : StyleKit.ease((since - Double(place) * 0.04) / 0.42)
                    guard still || since >= Double(place) * 0.04 else { continue }
                    let seed = key &* 13 &+ word.index &* 37 &+ place
                    let home = CGPoint(x: left + (word.x + box.midX) * s, y: H / 2 + cap * s / 2 + (box.midY) * s)
                    let thrown = CGPoint(x: W * CGFloat(0.1 + 0.8 * CollageLyric.hash(seed, 73)), y: H * CGFloat(0.12 + 0.76 * CollageLyric.hash(seed, 74)))
                    var chip = c
                    chip.translateBy(x: thrown.x + (home.x - thrown.x) * CGFloat(landed), y: thrown.y + (home.y - thrown.y) * CGFloat(landed))
                    chip.rotate(by: .radians((CollageLyric.hash(seed, 75) - 0.5) * 2.6 * (1 - landed)))
                    chip.scaleBy(x: s, y: s)
                    chip.translateBy(x: -box.midX, y: -box.midY)
                    let block = box.union(CGRect(x: box.minX, y: -cap, width: box.width, height: cap)).insetBy(dx: -7, dy: -9)
                    chip.fill(Path(block), with: .color(ink))
                    chip.fill(letter, with: .color(ground))
                }
            }
        }
    }
}
