import SwiftUI
import AppKit

/// Small coloured letters adrift on black. Every word of the line has a row of its own, and its letters
/// wander along that row until the word is sung; then they slide together and the word stands, one
/// under another, until the whole line has gathered.
struct GatherScene: View {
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

    private var hues: [Color] {
        if palette == .album {
            return [Color(red: 0.47, green: 0.47, blue: 1.0), Color(red: 1.0, green: 0.27, blue: 0.14), Color(red: 1.0, green: 0.90, blue: 0.12),
                    Color(red: 1.0, green: 0.48, blue: 0.80), Color(red: 0.52, green: 0.58, blue: 0.16), Color(red: 0.96, green: 0.96, blue: 0.94)]
        }
        let accent = palette.accent
        return [accent, StyleKit.turned(accent, by: 38, saturation: 0.9, brightness: 1.2), StyleKit.turned(accent, by: -38, saturation: 0.9, brightness: 1.15),
                StyleKit.mix(accent, .white, 0.55), StyleKit.turned(accent, by: 140, saturation: 0.6, brightness: 0.9), Color(red: 0.96, green: 0.96, blue: 0.94)]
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
        let W = size.width, H = size.height
        c.fill(Path(CGRect(origin: .zero, size: size)), with: .color(palette == .album ? Color(red: 0.012, green: 0.012, blue: 0.016) : StyleKit.mix(palette.accent, .black, 0.93)))
        let moment = PhraseMoment(line: current, identity: identity, clock: time)
        let words = moment.written
        guard !words.isEmpty else { return }
        if CodeLyric.isWaiting(current) {
            // Music without words: three coloured marks drift in from the dark, one for each beat of the wait.
            let radius = H * 0.042
            for mark in 0..<3 {
                let since = time.since(mark)
                let gathered = still ? (since >= 0 ? 1.0 : 0) : StyleKit.ease((since + 0.28) / 0.42)
                guard gathered > 0 else { continue }
                let seed = moment.seed &* 53 &+ mark
                let home = W / 2 + CGFloat(mark - 1) * H * 0.16
                let adrift = W * CGFloat(0.08 + 0.84 * CollageLyric.hash(seed, 61))
                let x = adrift + (home - adrift) * CGFloat(gathered)
                c.fill(Path(ellipseIn: CGRect(x: x - radius, y: H / 2 - radius, width: radius * 2, height: radius * 2)),
                       with: .color(hues[(mark * 2 + moment.seed) % hues.count].opacity(0.3 + 0.7 * gathered)))
            }
            return
        }
        // A word to a row while the line is short. A long line shares its rows, two or three words to
        // each, so the letters never have to shrink past reading.
        let each = words.count <= 7 ? 1 : (words.count <= 14 ? 2 : 3)
        let rows = stride(from: 0, to: words.count, by: each).map { Array($0..<min(words.count, $0 + each)) }
        var em = min(H * 0.092, H * 0.82 / CGFloat(rows.count) / 1.16)
        func face(_ size: CGFloat) -> Font { Font(NSFont(name: "Georgia", size: size) ?? NSFont.systemFont(ofSize: size) as CTFont) }
        func width(of row: [Int], at size: CGFloat) -> CGFloat {
            row.reduce(0) { $0 + StyleKit.textWidth(words[$1], font: face(size), in: c) } + CGFloat(row.count - 1) * size * 0.34
        }
        let widest = rows.map { width(of: $0, at: em) }.max() ?? 1
        if widest > W * 0.86 { em = (em * W * 0.86 / widest).rounded(.down) }
        let font = face(em)
        let leading = em * 1.16
        let top = H / 2 - CGFloat(rows.count) * leading / 2
        let colours = hues
        let t = still ? 0 : time.ambient
        // The line's letters come up out of the dark as it begins.
        let lit = still ? 1 : min(1, max(0.0, (time.lineAge + 0.9) / 0.5))
        for (rowIndex, row) in rows.enumerated() {
            let y = top + (CGFloat(rowIndex) + 0.5) * leading
            var cursor = W / 2 - width(of: row, at: em) / 2
            for index in row {
                let word = words[index]
                let since = time.since(index)
                // A word starts to gather just before it is sung and is whole a moment after it begins.
                let gathered = still ? (since >= 0 ? 1 : 0) : StyleKit.ease((since + 0.28) / 0.42)
                var prefix = ""
                for (place, letter) in word.enumerated() {
                    let home = cursor + StyleKit.textWidth(prefix, font: font, in: c)
                    prefix.append(letter)
                    let seed = moment.seed &* 977 &+ index &* 31 &+ place
                    let adrift = W * CGFloat(0.04 + 0.92 * CollageLyric.hash(seed, 61)) + CGFloat(sin(t * (0.18 + 0.2 * CollageLyric.hash(seed, 63)) + CollageLyric.hash(seed, 64) * 6.28)) * W * 0.03
                    let x = adrift + (home - adrift) * CGFloat(gathered)
                    let colour = colours[Int(CollageLyric.hash(seed, 62) * Double(colours.count)) % colours.count]
                    c.draw(StyleKit.text(String(letter), font: font, color: colour.opacity(lit * (0.62 + 0.38 * gathered)), in: c), at: CGPoint(x: x, y: y), anchor: .leading)
                }
                cursor += StyleKit.textWidth(word, font: font, in: c) + em * 0.34
            }
        }
    }
}
