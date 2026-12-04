import SwiftUI
import AppKit

/// Poster lettering cut from the grooves of a record. The whole line is set as large as the sheet
/// allows and stays there while it is sung: each word appears on its beat, as a solid letter with rings
/// drawn across it. Every sung word sends a wave out through the rings. The wave colours the rings it
/// crosses and throws dashes off the letters' edges, but it never breaks a letter: the lyric is read
/// first and decorated second.
struct GrooveScene: View {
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

    private func sheet(_ choice: Int) -> (ground: Color, ink: Color) {
        if palette == .album {
            switch choice {
            case 0: return (Color(red: 0.02, green: 0.02, blue: 0.025), Color(red: 0.90, green: 0.90, blue: 0.89))
            case 1: return (Color(red: 0.985, green: 0.985, blue: 0.98), Color(red: 0.07, green: 0.07, blue: 0.08))
            default: return (Color(red: 1.0, green: 0.20, blue: 0.30), Color(red: 0.06, green: 0.03, blue: 0.04))
            }
        }
        let accent = palette.accent
        switch choice {
        case 0: return (StyleKit.mix(accent, .black, 0.84), StyleKit.mix(accent, .white, 0.80))
        case 1: return (StyleKit.mix(accent, .white, 0.80), StyleKit.mix(accent, .black, 0.86))
        default: return (accent, Color(red: 0.05, green: 0.04, blue: 0.05))
        }
    }

    /// The colours the wave turns the rings, chosen to show on the sheet they cross.
    private func sparks(on choice: Int) -> [Color] {
        if palette != .album {
            return [palette.accent, StyleKit.turned(palette.accent, by: 45, saturation: 0.9, brightness: 1.2), StyleKit.turned(palette.accent, by: -45, saturation: 0.9, brightness: 1.15),
                    choice == 1 ? palette.accent : .white]
        }
        let blue = Color(red: 0.16, green: 0.50, blue: 1.0), red = Color(red: 0.95, green: 0.24, blue: 0.22)
        let yellow = Color(red: 1.0, green: 0.78, blue: 0.12), green = Color(red: 0.12, green: 0.68, blue: 0.36)
        return choice == 2 ? [.white, yellow, Color(red: 0.10, green: 0.16, blue: 0.55), .white] : [blue, red, yellow, green]
    }

    private static let faces = ["HelveticaNeue-CondensedBlack", "Rockwell-Bold", "Impact", "Futura-Bold"]

    /// The line set for the sheet: every word's outline in place, in rows balanced to fill it.
    private func setting(in size: CGSize, seed: Int) -> (words: [StyleKit.PlacedWord], box: CGRect) {
        let words = current.split(whereSeparator: \.isWhitespace).map { CollageLyric.word(String($0)) }
        let name = Self.faces[seed % Self.faces.count]
        let set = StyleKit.rows(words, font: { NSFont(name: name, size: $0) ?? NSFont.systemFont(ofSize: $0, weight: .black) }, size: size.height * 0.46,
                                maxWidth: size.width * 0.86, maxHeight: size.height * 0.84, maxRows: 4,
                                centre: CGPoint(x: size.width / 2, y: size.height / 2), gapEm: 0.26, leadingEm: 0.94, balanced: true)
        return (set.words, set.box)
    }

    var body: some View {
        GeometryReader { geometry in
            let size = geometry.size
            let time = clock
            let seed = CodeLyric.lineNumber(identity)
            // One sheet for the whole line; the next line turns to the next.
            let choice = seed % 3
            let tone = sheet(choice)
            let set = setting(in: size, seed: seed)
            ZStack {
                Rectangle().fill(tone.ground)
                if Trip.carries("ringType"), !offscreen {
                    let short = min(size.width, size.height)
                    // The rings are centred a little off the middle of the lettering, a different way each line.
                    let centre = CGPoint(x: size.width * (0.5 + (CollageLyric.hash(seed, 92) - 0.5) * 0.30), y: size.height * (0.5 + (CollageLyric.hash(seed, 93) - 0.5) * 0.30))
                    let newest = max(0, min(set.words.count - 1, activeWord))
                    let age = max(0, time.since(newest))
                    let hit = still || time.since(0) < 0 ? 0 : exp(-age * 2.4)
                    let colours = sparks(on: choice)
                    Canvas { context, size in
                        guard size.width > 40, size.height > 40 else { return }
                        letters(context, words: set.words, box: set.box, size: size, colour: .white)
                    }
                    .layerEffect(Trip.library.ringType(.float2(size), .float2(centre), .float(max(3.5, short * 0.014)), .color(tone.ink),
                                                       .float(short * 0.02 + age * short * 1.7), .float(short * 0.20), .float(hit), .float(time.ambient),
                                                       .color(colours[0]), .color(colours[1]), .color(colours[2]), .color(colours[3])),
                                 maxSampleOffset: size)
                } else {
                    Canvas { context, size in
                        guard size.width > 40, size.height > 40 else { return }
                        letters(context, words: set.words, box: set.box, size: size, colour: tone.ink)
                    }
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(current)
    }

    /// Every word already sung, where the line puts it. A word comes up over a tenth of a second, not at a cut.
    private func letters(_ c: GraphicsContext, words: [StyleKit.PlacedWord], box: CGRect, size: CGSize, colour: Color) {
        let time = clock
        // A line too long, or a word too wide, to fit even at the smallest setting is brought down to the sheet.
        var c = c
        if !box.isNull, box.width > 0, box.height > 0 {
            let fit = min(1, size.width * 0.90 / box.width, size.height * 0.88 / box.height)
            c.translateBy(x: size.width / 2, y: size.height / 2)
            c.scaleBy(x: fit, y: fit)
            c.translateBy(x: -box.midX, y: -box.midY)
        }
        for word in words {
            let since = time.since(word.index)
            guard since >= 0 else { continue }
            c.fill(word.path, with: .color(colour.opacity(still ? 1 : min(1, 0.25 + since / 0.10))))
        }
    }
}
