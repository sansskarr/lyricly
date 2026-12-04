import SwiftUI
import AppKit

/// Where the bouncing ball is: it lands on each word exactly as that word begins.
enum KaraokeBall {
    /// Height of the hop above the word tops, 0 at each landing.
    static func hop(progress: Double) -> Double {
        guard progress.isFinite else { return 0 }
        return sin(.pi * min(1, max(0, progress)))
    }
}

/// A late-night karaoke tape: a synth sunset behind, outlined lyrics that fill as they are sung,
/// and a ball that bounces from word to word on the beat of the lyric.
struct KaraokeScene: View {
    let current: String
    let next: String
    let activeWord: Int
    let wordPosition: Double
    var wordBoundaries: [Double]? = nil
    var playbackTime: Double? = nil
    var trackTitle: String = ""
    var trackArtist: String = ""
    var isPlaying: Bool = true
    var palette: StudioPalette = .album
    var typography: StudioTypography = .modern
    var settings: StudioSettings = StudioSettings()
    var motionAmount: Double = 1
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    private var still: Bool { systemReduceMotion || motionAmount == 0 }
    private var clock: SongClock { SongClock(playbackTime: playbackTime, boundaries: wordBoundaries, wordPosition: wordPosition, activeWord: activeWord) }

    /// The sun takes the theme's colour. The sky is its darker neighbour, never a hue from across the wheel,
    /// so a blue theme is a blue tape and not a green one.
    private var hot: Color { StyleKit.turned(palette.accent, by: 0, saturation: 1.1) }
    private var cool: Color {
        let turn: Double = switch palette {
        case .album, .roseNoir: -70
        case .electric: 28
        case .monochrome: 0
        case .amber: -28
        case .ultraviolet: -28
        case .deepSea: 30
        case .moss: 35
        }
        return StyleKit.turned(palette.accent, by: turn, saturation: 1.1)
    }
    /// The colour a word fills with as it is sung. It has to part clearly from the white of the unsung
    /// words on every theme, so each theme names its own: karaoke gold on the cool tapes, pink on violet.
    private var fillInk: Color {
        switch palette {
        case .album, .roseNoir: StyleKit.mix(StyleKit.turned(palette.accent, by: 60, saturation: 1.0), .white, 0.25)
        case .electric: Color(hue: 0.13, saturation: 0.82, brightness: 1)
        case .monochrome: Color(hue: 0.12, saturation: 0.50, brightness: 1)
        case .amber: Color(hue: 0.155, saturation: 0.62, brightness: 1)
        case .ultraviolet: Color(hue: 0.90, saturation: 0.62, brightness: 1)
        case .deepSea: Color(hue: 0.10, saturation: 0.74, brightness: 1)
        case .moss: Color(hue: 0.14, saturation: 0.66, brightness: 1)
        }
    }

    var body: some View {
        GeometryReader { geometry in
            let scale = min(geometry.size.width / 1200, geometry.size.height / 675)
            Canvas { context, size in
                tape(context, size: size, scale: scale)
                var stage = context
                stage.translateBy(x: size.width / 2 - 600 * scale, y: size.height / 2 - 337.5 * scale)
                stage.scaleBy(x: scale, y: scale)
                lyrics(stage)
                display(stage)
                tube(context, size: size, scale: scale)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(current)
    }

    // MARK: The video behind the words

    private func tape(_ c: GraphicsContext, size: CGSize, scale: CGFloat) {
        let full = Path(CGRect(origin: .zero, size: size))
        let horizon = size.height * 0.56
        c.fill(full, with: .linearGradient(Gradient(stops: [
            .init(color: StyleKit.mix(cool, .black, 0.78), location: 0),
            .init(color: StyleKit.mix(cool, .black, 0.45), location: 0.30),
            .init(color: StyleKit.mix(hot, .black, 0.30), location: 0.56),
            .init(color: StyleKit.mix(cool, .black, 0.86), location: 0.57),
            .init(color: .black, location: 1)
        ]), startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
        // The striped sun.
        let radius = 150 * scale
        let centre = CGPoint(x: size.width / 2, y: horizon - 34 * scale)
        var sky = c
        sky.clip(to: Path(CGRect(x: 0, y: 0, width: size.width, height: horizon)))
        sky.drawLayer { layer in
            layer.addFilter(.blur(radius: 46 * scale)); layer.opacity = 0.6
            layer.fill(Path(ellipseIn: CGRect(x: centre.x - radius, y: centre.y - radius, width: radius * 2, height: radius * 2)), with: .color(hot))
        }
        sky.drawLayer { layer in
            layer.fill(Path(ellipseIn: CGRect(x: centre.x - radius, y: centre.y - radius, width: radius * 2, height: radius * 2)),
                       with: .linearGradient(Gradient(colors: [StyleKit.mix(fillInk, .white, 0.2), hot, StyleKit.mix(hot, cool, 0.5)]),
                                             startPoint: CGPoint(x: 0, y: centre.y - radius), endPoint: CGPoint(x: 0, y: centre.y + radius)))
            layer.blendMode = .destinationOut
            for band in 0..<6 {
                let y = centre.y - radius * 0.05 + CGFloat(band) * radius * 0.17
                layer.fill(Path(CGRect(x: centre.x - radius, y: y, width: radius * 2, height: (3 + CGFloat(band) * 2.2) * scale)), with: .color(.black))
            }
        }
        // The grid floor, rolling toward the viewer.
        var floor = c
        floor.clip(to: Path(CGRect(x: 0, y: horizon, width: size.width, height: size.height - horizon)))
        let roll = still ? 0.3 : (clock.ambient * 0.35).truncatingRemainder(dividingBy: 1)
        for line in 0..<12 {
            let depth = (Double(line) + roll) / 12
            let y = horizon + pow(depth, 2.2) * (size.height - horizon)
            floor.stroke(Path { $0.move(to: CGPoint(x: 0, y: y)); $0.addLine(to: CGPoint(x: size.width, y: y)) },
                         with: .color(hot.opacity(0.14 + depth * 0.42)), lineWidth: (1 + depth * 1.6) * scale)
        }
        for ray in -14...14 {
            let x = size.width / 2 + CGFloat(ray) * size.width * 0.105
            floor.stroke(Path { $0.move(to: CGPoint(x: size.width / 2 + CGFloat(ray) * 9 * scale, y: horizon)); $0.addLine(to: CGPoint(x: x * 1.0 + CGFloat(ray) * size.width * 0.07, y: size.height)) },
                         with: .color(hot.opacity(0.30)), lineWidth: 1.2 * scale)
        }
        // The lyric band needs a calm field.
        c.fill(full, with: .linearGradient(Gradient(stops: [.init(color: .clear, location: 0.38), .init(color: .black.opacity(0.50), location: 0.72),
                                                           .init(color: .black.opacity(0.62), location: 1)]),
                                           startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
    }

    // MARK: Lyrics and ball

    private func face(_ size: CGFloat) -> NSFont {
        StyleKit.roomFace(typography, size: size, weight: .heavy, natural: .rounded)
    }

    private func lyrics(_ c: GraphicsContext) {
        let words = current.split(whereSeparator: \.isWhitespace).map { settings.letterCase.apply(String($0)) }
        guard !words.isEmpty else { return }
        let upcoming = next.split(whereSeparator: \.isWhitespace).map { settings.letterCase.apply(String($0)) }
        let layout = StyleKit.rows(words, font: face, size: 92 * settings.normalized.textScale, maxWidth: 1040,
                                   maxHeight: 218, maxRows: 2, centre: CGPoint(x: 600, y: 452))
        let outline = StyleKit.mix(cool, .black, 0.72)
        let time = clock
        // Next line waits underneath, as on a real tape.
        if !upcoming.isEmpty, layout.box.maxY < 520 {
            let preview = StyleKit.rows(upcoming, font: face, size: min(54, layout.size * 0.62), maxWidth: 1000, maxHeight: 70,
                                        maxRows: 1, centre: CGPoint(x: 600, y: 586))
            var quiet = c; quiet.opacity = 0.55
            for word in preview.words {
                quiet.stroke(word.path, with: .color(outline), style: StrokeStyle(lineWidth: preview.size * 0.13, lineJoin: .round))
                quiet.fill(word.path, with: .color(.white))
            }
        }
        for word in layout.words {
            let progress = time.progress(word.index)
            // Chroma bleed: the tape never quite registers its colours.
            var bleed = c; bleed.blendMode = .plusLighter; bleed.opacity = 0.55
            bleed.stroke(word.path.offsetBy(dx: -3, dy: 0), with: .color(Color(red: 1, green: 0.1, blue: 0.2)), lineWidth: 3)
            bleed.stroke(word.path.offsetBy(dx: 3, dy: 0), with: .color(Color(red: 0.1, green: 0.8, blue: 1)), lineWidth: 3)
            // Heavy outline, with a hard drop for the cheap-titler look.
            c.stroke(word.path.offsetBy(dx: 4, dy: 5), with: .color(.black.opacity(0.75)),
                     style: StrokeStyle(lineWidth: layout.size * 0.15, lineJoin: .round))
            c.stroke(word.path, with: .color(outline), style: StrokeStyle(lineWidth: layout.size * 0.15, lineJoin: .round))
            c.fill(word.path, with: .color(.white))
            guard progress > 0 else { continue }
            // The fill wipes across the word exactly as far as it has been sung.
            var wipe = c
            wipe.clip(to: Path(CGRect(x: word.frame.minX - 10, y: word.frame.minY - 60,
                                      width: (word.frame.width + 20) * progress, height: word.frame.height + 120)))
            wipe.fill(word.path, with: .linearGradient(Gradient(colors: [StyleKit.mix(fillInk, .white, 0.35), fillInk, StyleKit.mix(fillInk, hot, 0.45)]),
                                                       startPoint: CGPoint(x: 0, y: word.frame.minY), endPoint: CGPoint(x: 0, y: word.frame.maxY)))
        }
        ball(c, layout.words, size: layout.size)
    }

    private func ball(_ c: GraphicsContext, _ words: [StyleKit.PlacedWord], size: CGFloat) {
        guard !words.isEmpty else { return }
        let time = clock
        let index = min(max(0, activeWord), words.count - 1)
        let from = words[index].frame
        let to = words[min(words.count - 1, index + 1)].frame
        let begun = time.since(0) >= 0
        let progress = begun ? time.progress(index) : 0
        // The ball travels during the hop and arrives exactly on the next word's first beat.
        let glide = still ? 0 : progress * progress * (3 - 2 * progress)
        let lift = still ? 0 : KaraokeBall.hop(progress: progress)
        let x = from.midX + (to.midX - from.midX) * (index + 1 < words.count ? glide : 0)
        let rest = from.minY + (to.minY - from.minY) * (index + 1 < words.count ? glide : 0) - size * 0.31
        let y = rest - lift * size * 0.62
        let radius = size * 0.155
        // A squash on landing sells the weight.
        let squash = still ? 0 : max(0, 1 - progress / 0.12) * (begun ? 0.22 : 0)
        var shadow = c
        shadow.opacity = 0.35 * (1 - lift * 0.7)
        shadow.fill(Path(ellipseIn: CGRect(x: x - radius * (1.1 - lift * 0.4), y: rest + radius * 0.75, width: radius * (2.2 - lift * 0.8), height: radius * 0.5)),
                    with: .color(.black))
        let rect = CGRect(x: x - radius * (1 + squash), y: y - radius * (1 - squash) + radius * squash,
                          width: radius * 2 * (1 + squash), height: radius * 2 * (1 - squash))
        c.drawLayer { layer in
            layer.blendMode = .plusLighter
            layer.addFilter(.blur(radius: radius * 0.9)); layer.opacity = 0.7
            layer.fill(Path(ellipseIn: rect), with: .color(fillInk))
        }
        c.fill(Path(ellipseIn: rect), with: .radialGradient(Gradient(colors: [.white, fillInk, StyleKit.mix(fillInk, hot, 0.6)]),
                                                            center: CGPoint(x: rect.minX + rect.width * 0.36, y: rect.minY + rect.height * 0.30),
                                                            startRadius: 0, endRadius: radius * 1.5))
    }

    // MARK: On-screen display and the tube itself

    private func display(_ c: GraphicsContext) {
        func osd(_ string: String, at point: CGPoint, anchor: UnitPoint, size: CGFloat = 30) {
            let face = Font.system(size: size, weight: .bold, design: .monospaced)
            var bleed = c; bleed.blendMode = .plusLighter; bleed.opacity = 0.5
            bleed.draw(StyleKit.text(string, font: face, color: Color(red: 1, green: 0.1, blue: 0.2), in: bleed), at: CGPoint(x: point.x - 2.5, y: point.y), anchor: anchor)
            bleed.draw(StyleKit.text(string, font: face, color: Color(red: 0.1, green: 0.8, blue: 1), in: bleed), at: CGPoint(x: point.x + 2.5, y: point.y), anchor: anchor)
            c.draw(StyleKit.text(string, font: face, color: .white.opacity(0.92), in: c), at: point, anchor: anchor)
        }
        // The deck says what it is doing, the way a real one does.
        osd(isPlaying ? "PLAY \u{25B6}" : "PAUSE \u{2759}\u{2759}", at: CGPoint(x: 70, y: 66), anchor: .leading)
        let seconds = max(0, Int(playbackTime ?? 0))
        osd(String(format: "SP  %d:%02d:%02d", seconds / 3600, seconds / 60 % 60, seconds % 60), at: CGPoint(x: 1130, y: 66), anchor: .trailing)
        let title = [trackTitle, trackArtist].filter { !$0.isEmpty }.joined(separator: " / ").uppercased()
        if !title.isEmpty { osd("\u{266A} " + String(title.prefix(46)), at: CGPoint(x: 70, y: 112), anchor: .leading, size: 19) }
    }

    private func tube(_ c: GraphicsContext, size: CGSize, scale: CGFloat) {
        // Scanlines.
        var lines = Path()
        let pitch = max(3, 3.4 * scale)
        var y: CGFloat = 0
        while y < size.height { lines.addRect(CGRect(x: 0, y: y, width: size.width, height: pitch * 0.42)); y += pitch }
        c.fill(lines, with: .color(.black.opacity(0.26)))
        // A tracking band drifts up the picture.
        if !still {
            let travel = 1 - (clock.ambient * 0.11).truncatingRemainder(dividingBy: 1)
            let bandY = travel * (size.height + 120 * scale) - 60 * scale
            c.fill(Path(CGRect(x: 0, y: bandY, width: size.width, height: 26 * scale)), with: .linearGradient(
                Gradient(colors: [.clear, .white.opacity(0.09), .clear]), startPoint: CGPoint(x: 0, y: bandY), endPoint: CGPoint(x: 0, y: bandY + 26 * scale)))
        }
        // Curved glass: bright centre, dark corners, a soft top reflection.
        c.fill(Path(CGRect(origin: .zero, size: size)), with: .radialGradient(
            Gradient(colors: [.clear, .black.opacity(0.70)]), center: CGPoint(x: size.width / 2, y: size.height / 2),
            startRadius: min(size.width, size.height) * 0.48, endRadius: max(size.width, size.height) * 0.70))
        var corners = Path(CGRect(origin: .zero, size: size))
        corners.addRoundedRect(in: CGRect(origin: .zero, size: size).insetBy(dx: 6 * scale, dy: 6 * scale),
                               cornerSize: CGSize(width: 44 * scale, height: 44 * scale))
        c.fill(corners, with: .color(.black), style: FillStyle(eoFill: true))
        c.fill(Path(ellipseIn: CGRect(x: size.width * 0.12, y: -size.height * 0.30, width: size.width * 0.76, height: size.height * 0.46)),
               with: .linearGradient(Gradient(colors: [.white.opacity(0.03), .clear]), startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height * 0.16)))
    }
}
