import SwiftUI
import AppKit

private final class LyricShaderBundleToken: NSObject {}
private let lyricAssetBundle = Bundle(for: LyricShaderBundleToken.self)
private let lyricShaderLibrary = ShaderLibrary.bundle(lyricAssetBundle)

struct LyricEffectCanvas: View {
    let mode: SceneStyle
    let previous: String
    let current: String
    let next: String
    let activeWord: Int
    let wordPosition: Double
    let phase: TimeInterval
    var typography: StudioTypography = .modern
    var density: StudioDensity = .balanced
    var typeScale: CGFloat = 1
    var trackTitle: String = "Lyricly Demo"
    var trackArtist: String = "Local Session"
    var trackProgress: Double = 0
    var trackIsPlaying: Bool = true
    var trackAlbum: String = "Lyricly"
    var trackArtworkURL: URL?
    var isLarge: Bool = false
    var presentationKey: String = ""
    var visualFamily: VisualFamily = .liquid
    var visualTags: String = ""
    var wordBoundaries: [Double]? = nil
    var playbackTime: Double? = nil
    var secondsUntilLyrics: Double? = nil
    var isInterlude: Bool = false
    var frameDate: Date = Date()
    var palette: StudioPalette = .album
    var settings: StudioSettings = StudioSettings()
    var motionAmount: Double = 1
    var afterglowLines: [AfterglowLine]? = nil

    @ViewBuilder
    var body: some View {
        if mode == .fisheye {
            FisheyeTypography(
                previous: previous,
                current: current,
                next: next,
                activeWord: activeWord,
                showsSymbols: false,
                phase: phase,
                typography: typography,
                typeScale: typeScale
            )
        } else if mode == .mercury {
            MarqueeScene(current: current, activeWord: activeWord, wordPosition: wordPosition,
                         wordBoundaries: wordBoundaries, playbackTime: playbackTime, trackTitle: trackTitle,
                         trackArtist: trackArtist, palette: palette, settings: settings, motionAmount: motionAmount)
        } else if mode == .neon {
            NeonScene(current: current, activeWord: activeWord, wordPosition: wordPosition,
                      wordBoundaries: wordBoundaries, playbackTime: playbackTime, palette: palette,
                      typography: typography, settings: settings, motionAmount: motionAmount)
        } else if mode == .flap {
            FlapBoardScene(current: current, activeWord: activeWord, wordPosition: wordPosition,
                           wordBoundaries: wordBoundaries, playbackTime: playbackTime, trackTitle: trackTitle,
                           trackArtist: trackArtist, palette: palette, settings: settings, motionAmount: motionAmount)
        } else if mode == .karaoke {
            KaraokeScene(current: current, next: next, activeWord: activeWord, wordPosition: wordPosition,
                         wordBoundaries: wordBoundaries, playbackTime: playbackTime, trackTitle: trackTitle,
                         trackArtist: trackArtist, isPlaying: trackIsPlaying, palette: palette, typography: typography,
                         settings: settings, motionAmount: motionAmount)
        } else if mode == .stage {
            SpotlightScene(current: current, activeWord: activeWord, wordPosition: wordPosition,
                           wordBoundaries: wordBoundaries, playbackTime: playbackTime, trackTitle: trackTitle,
                           trackArtist: trackArtist, palette: palette,
                           typography: typography, settings: settings, motionAmount: motionAmount)
        } else if mode == .paper {
            TypewriterScene(previous: previous, current: current, activeWord: activeWord, wordPosition: wordPosition,
                            wordBoundaries: wordBoundaries, playbackTime: playbackTime, trackTitle: trackTitle,
                            trackArtist: trackArtist, palette: palette, settings: settings, motionAmount: motionAmount)
        } else if mode == .sleeve {
            SleeveScene(previous: previous, current: current, next: next, activeWord: activeWord, wordPosition: wordPosition,
                        wordBoundaries: wordBoundaries, playbackTime: playbackTime, artworkURL: trackArtworkURL,
                        trackTitle: trackTitle, trackArtist: trackArtist, semanticTags: visualTags,
                        interprets: StyleKit.isLyricIdentity(presentationKey), palette: palette,
                        typography: typography, density: density, settings: settings, motionAmount: motionAmount)
        } else if mode == .code {
            CodeScene(previous: previous, current: current, activeWord: activeWord, wordPosition: wordPosition,
                      wordBoundaries: wordBoundaries, playbackTime: playbackTime, trackTitle: trackTitle, trackArtist: trackArtist,
                      identity: presentationKey, palette: palette, settings: settings, motionAmount: motionAmount)
        } else if mode == .collage {
            CollageScene(current: current, activeWord: activeWord, wordPosition: wordPosition, wordBoundaries: wordBoundaries,
                         playbackTime: playbackTime, artworkURL: trackArtworkURL, identity: presentationKey, palette: palette,
                         settings: settings, motionAmount: motionAmount)
        } else if mode == .poster {
            PosterScene(current: current, activeWord: activeWord, wordPosition: wordPosition, wordBoundaries: wordBoundaries,
                        playbackTime: playbackTime, identity: presentationKey, palette: palette, settings: settings, motionAmount: motionAmount)
        } else if mode == .refrain {
            RefrainScene(current: current, activeWord: activeWord, wordPosition: wordPosition, wordBoundaries: wordBoundaries,
                         playbackTime: playbackTime, identity: presentationKey, palette: palette, settings: settings, motionAmount: motionAmount)
        } else if mode == .interface {
            InterfaceScene(current: current, activeWord: activeWord, wordPosition: wordPosition, wordBoundaries: wordBoundaries,
                           playbackTime: playbackTime, artworkURL: trackArtworkURL, trackTitle: trackTitle, trackArtist: trackArtist,
                           identity: presentationKey, palette: palette, settings: settings, motionAmount: motionAmount)
        } else if mode == .groove {
            GrooveScene(current: current, activeWord: activeWord, wordPosition: wordPosition, wordBoundaries: wordBoundaries,
                        playbackTime: playbackTime, identity: presentationKey, palette: palette, settings: settings, motionAmount: motionAmount)
        } else if mode == .gather {
            GatherScene(current: current, activeWord: activeWord, wordPosition: wordPosition, wordBoundaries: wordBoundaries,
                        playbackTime: playbackTime, identity: presentationKey, palette: palette, settings: settings, motionAmount: motionAmount)
        } else if mode == .scrawl {
            ScrawlScene(current: current, activeWord: activeWord, wordPosition: wordPosition, wordBoundaries: wordBoundaries,
                        playbackTime: playbackTime, identity: presentationKey, palette: palette, settings: settings, motionAmount: motionAmount)
        } else if mode == .warp {
            WarpScene(current: current, activeWord: activeWord, wordPosition: wordPosition, wordBoundaries: wordBoundaries,
                      playbackTime: playbackTime, identity: presentationKey, palette: palette, settings: settings, motionAmount: motionAmount)
        } else if mode == .focus {
            FocusScene(previous: previous, current: current, next: next, activeWord: activeWord, wordPosition: wordPosition,
                       wordBoundaries: wordBoundaries, playbackTime: playbackTime, artworkURL: trackArtworkURL, identity: presentationKey,
                       palette: palette, typography: typography, settings: settings, motionAmount: motionAmount)
        } else if mode == .kaleido {
            KaleidoscopeScene(current: current, activeWord: activeWord, wordPosition: wordPosition, wordBoundaries: wordBoundaries,
                              playbackTime: playbackTime, artworkURL: trackArtworkURL, palette: palette, typography: typography,
                              settings: settings, motionAmount: motionAmount)
        } else if mode == .liquid {
            LiquidScene(current: current, activeWord: activeWord, wordPosition: wordPosition, wordBoundaries: wordBoundaries,
                        playbackTime: playbackTime, palette: palette, typography: typography, settings: settings, motionAmount: motionAmount)
        } else if mode == .tunnel {
            TunnelScene(current: current, activeWord: activeWord, wordPosition: wordPosition, wordBoundaries: wordBoundaries,
                        playbackTime: playbackTime, palette: palette, typography: typography, settings: settings, motionAmount: motionAmount)
        } else if mode == .bloom {
            BloomScene(current: current, activeWord: activeWord, wordPosition: wordPosition, wordBoundaries: wordBoundaries,
                       playbackTime: playbackTime, palette: palette, typography: typography, settings: settings, motionAmount: motionAmount)
        } else if mode == .visual {
            VisualLyricScene(previous: previous, current: current, next: next, activeWord: activeWord,
                             wordPosition: wordPosition, wordBoundaries: wordBoundaries, playbackTime: playbackTime,
                             semanticTags: visualTags, interprets: StyleKit.isLyricIdentity(presentationKey),
                             palette: palette, typography: typography, density: density,
                             settings: settings, motionAmount: motionAmount)
        } else {
            Canvas(rendersAsynchronously: true) { context, size in
                guard size.width > 80, size.height > 80 else { return }
var renderer = LyricCanvasRenderer(context: context, size: size, phase: phase, typography: typography, density: density, typeScale: typeScale, palette: palette, settings: settings)
                switch mode {
                case .ship:
                    let (wall, time) = ShipWall.resolve(lines: afterglowLines, previous: previous, current: current, next: next,
                                                        boundaries: wordBoundaries, wordPosition: wordPosition, time: playbackTime)
                    renderer.drawShip(wall: wall, time: time)
                case .visual, .fisheye, .mercury, .neon, .flap, .karaoke, .stage, .paper, .sleeve, .code, .collage, .poster, .refrain, .interface, .groove, .gather, .scrawl, .warp, .focus, .kaleido, .liquid, .tunnel, .bloom:
                    break
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(current)
        }
    }
}

/// Ship's column as one timeline: every word, and the moment in the song it begins.
///
/// The column follows the song the way a camera follows a walker. Each word that begins asks it to move
/// one place on; it answers with a glide that starts gently, settles on the word and rests there. Glides
/// add up, so fast words become one steady flow and a slow word is arrived at and held. Moving in step
/// with each word's own length, as it did before, meant a different speed for every word and a change of
/// speed at every word boundary, which is what made it lurch.
struct ShipWall: Equatable {
    var words: [String] = []
    var starts: [Double] = []

    /// The column begins to move a moment before the word is sung, so it is nearly there on the beat.
    static let lead = 0.12
    static let glide = 14.0
    static let hop = 45.0
    static let lensLead = 0.04

    init(words: [String] = [], starts: [Double] = []) {
        self.words = words
        self.starts = starts
    }

    init(lines: [AfterglowLine]) {
        for line in lines {
            let spoken = line.words
            guard line.boundaries.count == spoken.count + 1 else { continue }
            words += spoken
            starts += line.boundaries.dropLast()
        }
    }

    /// From nothing to one place on: gentle off the mark, settling without overshoot.
    static func arrive(_ seconds: Double, rate: Double) -> Double {
        guard seconds > 0 else { return 0 }
        let u = rate * seconds
        return u > 40 ? 1 : 1 - (1 + u + u * u / 2) * exp(-u)
    }

    /// Which word sits at the centre, as a place in `words`; between two words while the column glides.
    func focus(at time: Double) -> Double {
        starts.reduce(-1) { $0 + Self.arrive(time + Self.lead - $1, rate: Self.glide) }
    }

    /// Where the plane sits, as a place in `words`. It goes to each word as the word is sung, in about a
    /// tenth of a second, and rests on it: quick enough to be on the beat, eased so it never jumps. The
    /// column is already on its way by then, so the plane drops a short way to meet the word and the two
    /// ride back to the centre together.
    func lens(at time: Double) -> Double {
        starts.reduce(-1) { $0 + Self.arrive(time + Self.lensLead - $1, rate: Self.hop) }
    }

    /// The song's wider timeline when the player has sent it and it holds the line on screen; otherwise
    /// the three lines of this frame alone.
    static func resolve(lines: [AfterglowLine]?, previous: String, current: String, next: String,
                        boundaries: [Double]?, wordPosition: Double, time: Double?) -> (wall: ShipWall, time: Double) {
        if let lines, let time, time.isFinite, lines.contains(where: { $0.text == current }) {
            let wall = ShipWall(lines: lines)
            if !wall.words.isEmpty { return (wall, time) }
        }
        let before = Array(previous.words.suffix(3))
        let line = current.words
        let after = Array(next.words.prefix(3))
        let settled = -1_000_000.0, unsung = 1_000_000.0
        guard !line.isEmpty else {
            // Nothing is being sung: the last word that was stays at the centre.
            return (ShipWall(words: before + after, starts: before.map { _ in settled } + after.map { _ in unsung }), 0)
        }
        if let boundaries, let time, time.isFinite, boundaries.count == line.count + 1 {
            return (ShipWall(words: before + line + after,
                             starts: before.map { _ in settled } + Array(boundaries.dropLast()) + after.map { _ in unsung }), time)
        }
        // No clock at all: the place in the line stands in for one, and its first word is already there.
        let pace = 0.4
        let place = wordPosition.isFinite ? max(0, wordPosition) : 0
        let paced = line.indices.map { $0 == 0 ? settled : Double($0) * pace }
        return (ShipWall(words: before + line + after, starts: before.map { _ in settled } + paced + after.map { _ in unsung }),
                place * pace + 0.25)
    }
}

private struct FisheyeTypography: View {
    let previous: String
    let current: String
    let next: String
    let activeWord: Int
    let showsSymbols: Bool
    let phase: TimeInterval
    let typography: StudioTypography
    let typeScale: CGFloat

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let height = proxy.size.height

            ZStack {
                FisheyeSourceTypography(
                    previous: previous,
                    current: current,
                    next: next,
                    activeWord: activeWord,
                    size: proxy.size,
                    typography: typography,
                    typeScale: typeScale
                )
                .drawingGroup(opaque: false, colorMode: .linear)
                .distortionEffect(
                    lyricShaderLibrary.convexTypographySphere(
                        .float2(width, height),
                        .float(0.48)
                    ),
                    maxSampleOffset: CGSize(width: width * 0.16, height: height * 0.16)
                )
                // Light falls off toward the rim, so the lens reads as a sphere.
                // Luminance only: layout, distortion and the white focus are untouched.
                .mask(EllipticalGradient(stops: [
                    .init(color: .white, location: 0), .init(color: .white, location: 0.52),
                    .init(color: .white.opacity(0.42), location: 1)
                ], center: .center, startRadiusFraction: 0, endRadiusFraction: 0.5))

                if showsSymbols {
                    let word = activeText
                    HStack {
                        Image(systemName: symbol(for: word))
                        Spacer()
                        Image(systemName: symbol(for: word))
                    }
                    .font(.system(size: min(width, height) * 0.065, weight: .semibold))
                    .foregroundStyle(Color(red: 0.98, green: 0.27, blue: 0.43).opacity(0.62))
                    .padding(.horizontal, width * 0.055)
                    .offset(y: CGFloat(sin(phase * 0.55)) * height * 0.008)
                }
            }
            .frame(width: width, height: height)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(current)
    }

    private var activeText: String {
        let words = current.split(whereSeparator: { $0.isWhitespace }).map(String.init)
        guard !words.isEmpty else { return "" }
        return words[min(max(0, activeWord), words.count - 1)]
    }

    private func symbol(for word: String) -> String {
        let normalized = word.lowercased().trimmingCharacters(in: .punctuationCharacters)
        if normalized.contains("love") || normalized.contains("heart") { return "heart.fill" }
        if normalized.contains("night") || normalized.contains("moon") { return "moon.fill" }
        if normalized.contains("light") || normalized.contains("sun") { return "sun.max.fill" }
        if normalized.contains("rain") { return "cloud.rain.fill" }
        if normalized.contains("home") { return "house.fill" }
        if normalized.contains("car") || normalized.contains("drive") { return "car.fill" }
        if normalized.contains("fire") { return "flame.fill" }
        return "sparkles"
    }
}

private struct FisheyeSourceTypography: View {
    let previous: String
    let current: String
    let next: String
    let activeWord: Int
    let size: CGSize
    let typography: StudioTypography
    let typeScale: CGFloat

    var body: some View {
        let safeScale = min(max(typeScale, 0.86), 1.10)
        let baseSize = min(size.width * 0.086, size.height * 0.18) * safeScale
        let words = current.split(whereSeparator: { $0.isWhitespace }).map(String.init)
        let currentSize = FisheyeLayoutMetrics.sourceFontSize(
            size: size, typeScale: typeScale, text: current
        )

        VStack(spacing: size.height * 0.025) {
            // Density changes the supplied type scale, but every fisheye
            // composition keeps the surrounding lyrics visible.
            contextLine(previous, fontSize: baseSize)

            ActiveWordCenteredLayout(
                activeIndex: min(max(0, activeWord), max(0, words.count - 1)),
                spacing: currentSize * 0.18
            ) {
                ForEach(Array(words.enumerated()), id: \.offset) { index, word in
                    Text(word.uppercased())
                        .foregroundStyle(.white.opacity(index == activeWord ? 0.98 : 0.58))
                }
            }
            .font(typography.font(size: currentSize, weight: .black))
            .fontWidth(typography == .mono ? .standard : .condensed)
            .frame(width: size.width * 0.82, height: size.height * 0.20)

            contextLine(next, fontSize: baseSize)
        }
        .frame(width: size.width, height: size.height * 0.72)
        .frame(maxHeight: .infinity)
    }

    private func contextLine(_ text: String, fontSize: CGFloat) -> some View {
        Text(text.uppercased())
            .font(typography.font(size: fontSize, weight: .black))
            .fontWidth(typography == .mono ? .standard : .condensed)
            .tracking(KineticPhrase.needsNativeShaping(text) ? fontSize * 0.02 : -fontSize * 0.035)
            .foregroundStyle(.white.opacity(0.42))
            .lineLimit(1)
            .minimumScaleFactor(0.32)
            .frame(width: size.width * 0.72, height: size.height * 0.20)
    }
}

/// A fixed source scale keeps the lens equally pronounced for short and long
/// lyrics. Full sentences travel through the lens; they must not be shrunk to
/// fit the viewport, which made long lines lose their centre magnification.
enum FisheyeLayoutMetrics {
    static func sourceFontSize(size: CGSize, typeScale: CGFloat, text: String) -> CGFloat {
        let safeScale = min(max(typeScale, 0.86), 1.10)
        return min(size.width * 0.086, size.height * 0.18) * safeScale
    }

    static func rowStart(bounds: CGRect, widths: [CGFloat], activeIndex: Int, spacing: CGFloat) -> CGFloat {
        guard !widths.isEmpty else { return bounds.midX }
        let totalWidth = widths.reduce(0, +) + spacing * CGFloat(max(0, widths.count - 1))
        let focus = min(max(0, activeIndex), widths.count - 1)
        let precedingWidth = widths.prefix(focus).reduce(0, +) + spacing * CGFloat(focus)
        let desiredStart = bounds.midX - (precedingWidth + widths[focus] / 2)
        return totalWidth <= bounds.width
            ? min(bounds.maxX - totalWidth, max(bounds.minX, desiredStart))
            : desiredStart
    }
}

private struct ActiveWordCenteredLayout: Layout {
    let activeIndex: Int
    let spacing: CGFloat

    func sizeThatFits(
        proposal: ProposedViewSize,
        subviews: Subviews,
        cache: inout ()
    ) -> CGSize {
        proposal.replacingUnspecifiedDimensions(by: CGSize(width: 600, height: 100))
    }

    func placeSubviews(
        in bounds: CGRect,
        proposal: ProposedViewSize,
        subviews: Subviews,
        cache: inout ()
    ) {
        guard !subviews.isEmpty else { return }
        let dimensions = subviews.map { $0.dimensions(in: .unspecified) }
        let start = FisheyeLayoutMetrics.rowStart(bounds: bounds,
            widths: dimensions.map(\.width), activeIndex: activeIndex, spacing: spacing)

        var cursor = start
        for index in subviews.indices {
            subviews[index].place(
                at: CGPoint(x: cursor, y: bounds.midY),
                anchor: .leading,
                proposal: ProposedViewSize(width: dimensions[index].width, height: dimensions[index].height)
            )
            cursor += dimensions[index].width + spacing
        }
    }
}

private struct LyricCanvasRenderer {
    var context: GraphicsContext
    let size: CGSize
    let phase: TimeInterval
    let typography: StudioTypography
    let density: StudioDensity
    let typeScale: CGFloat
    let palette: StudioPalette
    let settings: StudioSettings

    private var center: CGPoint { CGPoint(x: size.width / 2, y: size.height / 2) }
    private var accent: Color { palette.accent }
    private var canvasWhite: Color { Color(red: 0.97, green: 0.965, blue: 0.98) }

    /// Ship: one column of words gliding past the centre, where a plane inks whichever word is passing.
    ///
    /// Everything here is a continuous function of the song clock: where the column sits, where the plane
    /// sits and how wide it is, how far out a word fades. Nothing is switched on or off between two frames.
    mutating func drawShip(wall: ShipWall, time: Double) {
        guard !wall.words.isEmpty else { return }
        let focus = CGFloat(wall.focus(at: time))
        let reach = CGFloat(density.contextRadius) + 1
        let lower = max(0, Int(ceil(focus - reach)))
        let upper = min(wall.words.count - 1, Int(floor(focus + reach)))
        guard lower <= upper else { return }
        let safeScale = min(max(typeScale, 0.67), 1.40)
        // One size for the whole song. It used to be fitted to the longest word in view, so the column
        // changed size whenever a long word came into or went out of view; now a long word alone is set smaller.
        let base = max(18, min(size.width * 0.105, size.height * 0.145) * safeScale)
        let spacing = min(size.height * 0.145, base * 1.18)
        let centre = center, width = size.width, phase = phase

        /// Where a word a given number of rows from the centre sits, how large, and how turned.
        func seat(_ distance: CGFloat, _ text: String) -> (point: CGPoint, fontSize: CGFloat, rotation: Angle) {
            let magnitude = abs(distance)
            let depthScale = max(0.46, 1.02 - magnitude * 0.125 + max(0, 1 - magnitude) * 0.10)
            let drift = sin(phase * 0.44 + Double(distance) * 0.82)
            // Room around the centre for the larger word there.
            let clearance = base * 0.34 * min(1, max(-1, distance))
            let fit = min(1, width * 0.60 / (CGFloat(max(1, text.count)) * base * 0.60))
            return (CGPoint(x: centre.x + distance * width * 0.044 + CGFloat(drift) * width * 0.014,
                            y: centre.y + distance * spacing + clearance),
                    max(18, base * fit) * depthScale, .degrees(Double(distance) * -1.35 + drift * 0.85))
        }

        // The column, in its own ink.
        for index in lower...upper {
            let distance = CGFloat(index) - focus
            let magnitude = abs(distance)
            let text = wall.words[index]
            let place = seat(distance, text)
            // Words fade out toward the end of the column and toward the track header and the frame's foot,
            // where they used to be cut off between one frame and the next.
            let band = max(1, size.height * 0.045)
            let headroom = (place.point.y - place.fontSize * 0.62 - size.height * 0.10) / band + 0.5
            let footroom = (size.height * 0.93 - place.point.y - place.fontSize * 0.62) / band + 0.5
            let edge = Double(min(1, max(0, max(min(headroom, footroom), 1 - magnitude))))
            let far = Double(min(1, max(0, reach - magnitude)))
            let opacity = max(0.07, 0.76 - Double(magnitude) * 0.155) * edge * far * far * (3 - 2 * far)
            guard opacity > 0.004 else { continue }
            drawText(text, at: place.point, fontSize: place.fontSize, weight: .bold, color: palette.paper.opacity(opacity),
                     rotation: place.rotation, blur: max(0, magnitude - 1.4) * base * 0.022)
        }

        // The plane. It slides from the word that was sung to the word being sung, taking the new word's
        // width as it goes, and never jumps from one to the other.
        let lens = wall.lens(at: time)
        let showing = min(1, max(0, lens + 1))
        guard showing > 0.01 else { return }
        let held = min(Double(wall.words.count - 1), max(0, lens))
        let first = Int(held.rounded(.down))
        let second = min(wall.words.count - 1, first + 1)
        let share = CGFloat(held - Double(first))
        func frame(_ index: Int) -> (rect: CGRect, fontSize: CGFloat) {
            let place = seat(CGFloat(index) - focus, wall.words[index])
            let measured = measure(wall.words[index], fontSize: place.fontSize, weight: .heavy)
            return (CGRect(x: place.point.x - measured.width / 2, y: place.point.y - measured.height / 2,
                           width: measured.width, height: measured.height), place.fontSize)
        }
        let from = frame(first), to = frame(second)
        func mix(_ a: CGFloat, _ b: CGFloat) -> CGFloat { a + (b - a) * share }
        let box = CGRect(x: mix(from.rect.minX, to.rect.minX), y: mix(from.rect.minY, to.rect.minY),
                         width: mix(from.rect.width, to.rect.width), height: mix(from.rect.height, to.rect.height))
        let fontSize = mix(from.fontSize, to.fontSize)
        let padX = max(14, fontSize * 0.30)
        let padY = max(7, fontSize * 0.14)
        var plane = Path()
        plane.move(to: CGPoint(x: box.minX - padX, y: box.minY - padY))
        plane.addLine(to: CGPoint(x: box.maxX + padX * 0.86, y: box.minY - padY * 0.72))
        plane.addLine(to: CGPoint(x: box.maxX + padX, y: box.maxY + padY))
        plane.addLine(to: CGPoint(x: box.minX - padX * 0.82, y: box.maxY + padY * 0.74))
        plane.closeSubpath()
        let shadowPlane = plane.applying(CGAffineTransform(translationX: fontSize * 0.10, y: fontSize * 0.13))
        let accent = accent
        context.drawLayer { layer in
            layer.opacity = showing
            layer.fill(shadowPlane, with: .color(.black.opacity(0.32)))
            // A soft bloom lifts the plane off the wall without tinting the lyric.
            layer.drawLayer { bloom in
                bloom.addFilter(.blur(radius: fontSize * 0.42))
                bloom.opacity = 0.42
                bloom.fill(plane, with: .color(accent))
            }
            layer.fill(plane, with: .linearGradient(
                Gradient(colors: [accent.opacity(0.98), accent.opacity(0.92)]),
                startPoint: CGPoint(x: box.minX, y: box.minY), endPoint: CGPoint(x: box.maxX, y: box.maxY)))
            layer.stroke(plane, with: .color(.white.opacity(0.16)), lineWidth: max(0.8, fontSize * 0.016))
        }
        // A word is inked exactly where the plane covers it, so it darkens as it slides in and clears as it leaves.
        for index in Set([first, second]).sorted() {
            let text = wall.words[index]
            let place = seat(CGFloat(index) - focus, text)
            let resolved = context.resolve(Text(settings.letterCase.apply(text)).font(typography.font(size: place.fontSize))
                .tracking(place.fontSize * settings.letterSpacing.em).foregroundStyle(palette.focusInk))
            context.drawLayer { layer in
                layer.opacity = showing
                layer.clip(to: plane)
                layer.translateBy(x: place.point.x, y: place.point.y)
                layer.rotate(by: place.rotation)
                layer.draw(resolved, at: .zero, anchor: .center)
            }
        }
    }

    private func fittedFont(preferred: CGFloat, longestCharacters: Int, widthFraction: CGFloat) -> CGFloat {
        let estimate = CGFloat(max(1, longestCharacters)) * preferred * 0.60
        return max(18, estimate > size.width * widthFraction ? preferred * (size.width * widthFraction / estimate) : preferred)
    }

    private func measure(_ string: String, fontSize: CGFloat, weight: Font.Weight) -> CGSize {
        let resolved = context.resolve(Text(settings.letterCase.apply(string)).font(typography.font(size: fontSize)).tracking(fontSize * settings.letterSpacing.em))
        return resolved.measure(in: CGSize(width: size.width, height: size.height))
    }

    private mutating func drawText(_ string: String, at point: CGPoint, fontSize: CGFloat, weight: Font.Weight, color: Color, rotation: Angle = .zero, blur: CGFloat = 0) {
        guard !string.isEmpty else { return }
        let resolved = context.resolve(Text(settings.letterCase.apply(string)).font(typography.font(size: fontSize)).tracking(fontSize * settings.letterSpacing.em).foregroundStyle(color))
        context.drawLayer { layer in
            // Far words fall out of focus, giving the wall real depth.
            if blur > 0.3 { layer.addFilter(.blur(radius: blur)) }
            layer.translateBy(x: point.x, y: point.y)
            layer.rotate(by: rotation)
            layer.draw(resolved, at: .zero, anchor: .center)
        }
    }

    private mutating func drawSymbol(_ name: String, at point: CGPoint, size symbolSize: CGFloat, opacity: Double, color: Color = .white) {
        var image = context.resolve(Image(systemName: name))
        image.shading = .color(color)
        let intrinsic = image.size
        let longestSide = max(intrinsic.width, intrinsic.height, 1)
        let scale = symbolSize / longestSide
        let fittedSize = CGSize(width: intrinsic.width * scale, height: intrinsic.height * scale)
        context.drawLayer { layer in
            layer.opacity = opacity
            layer.draw(image, in: CGRect(x: point.x - fittedSize.width / 2, y: point.y - fittedSize.height / 2, width: fittedSize.width, height: fittedSize.height))
        }
    }


    private func symbol(for word: String) -> String {
        semanticSymbol(for: word) ?? "sparkles"
    }

    private func semanticSymbol(for word: String) -> String? {
        let normalized = word.lowercased().trimmingCharacters(in: .punctuationCharacters)
        if normalized.contains("love") || normalized.contains("heart") { return "heart.fill" }
        if normalized.contains("night") || normalized.contains("moon") { return "moon.fill" }
        if normalized.contains("light") || normalized.contains("sun") { return "sun.max.fill" }
        if normalized.contains("rain") { return "cloud.rain.fill" }
        if normalized.contains("home") { return "house.fill" }
        if normalized.contains("car") || normalized.contains("drive") { return "car.fill" }
        if normalized.contains("fire") { return "flame.fill" }
        if normalized.contains("star") || normalized.contains("sky") { return "star.fill" }
        if normalized.contains("world") || normalized.contains("earth") { return "globe.americas.fill" }
        if normalized.contains("time") || normalized.contains("late") { return "clock.fill" }
        if normalized.contains("eye") || normalized.contains("look") || normalized.contains("see") { return "eye.fill" }
        if normalized.contains("music") || normalized.contains("song") || normalized.contains("sing") { return "music.note" }
        if normalized.contains("dance") || normalized.contains("move") { return "figure.dance" }
        if normalized.contains("run") { return "figure.run" }
        if normalized.contains("fly") || normalized.contains("high") { return "bird.fill" }
        if normalized.contains("phone") || normalized.contains("call") { return "phone.fill" }
        if normalized.contains("money") || normalized.contains("cash") || normalized.contains("rich") { return "dollarsign" }
        if normalized.contains("cold") || normalized.contains("ice") { return "snowflake" }
        if normalized.contains("hot") { return "thermometer.high" }
        if normalized.contains("drink") || normalized.contains("wine") { return "wineglass.fill" }
        if normalized.contains("smile") || normalized.contains("happy") { return "face.smiling.fill" }
        if normalized.contains("cry") || normalized.contains("sad") { return "drop.fill" }
        if normalized.contains("kiss") { return "mouth.fill" }
        if normalized.contains("hand") || normalized.contains("touch") || normalized.contains("hold") { return "hand.raised.fill" }
        if normalized.contains("stop") || normalized.contains("wait") { return "pause.fill" }
        if normalized.contains("go") || normalized.contains("start") { return "arrow.right" }
        if normalized == "up" || normalized.contains("above") { return "arrow.up" }
        if normalized == "down" || normalized.contains("below") { return "arrow.down" }
        if normalized == "in" || normalized.contains("inside") { return "arrow.down.right.and.arrow.up.left" }
        if normalized == "out" || normalized.contains("outside") { return "arrow.up.left.and.arrow.down.right" }
        if normalized.contains("work") { return "hammer.fill" }
        if normalized.contains("life") || normalized.contains("alive") { return "waveform.path.ecg" }
        if normalized.contains("like") { return "hand.thumbsup.fill" }
        if normalized.contains("break") || normalized.contains("broken") { return "bolt.fill" }
        if normalized.contains("danger") || normalized.contains("fuck") { return "exclamationmark.triangle.fill" }
        return nil
    }

    private func flow(words: [String], fontSize: CGFloat, maxWidth: CGFloat, gap: CGFloat) -> [WordPlacement] {
        var rows: [[(Int, String, CGFloat)]] = [[]]
        var rowWidth: CGFloat = 0
        for (index, word) in words.enumerated() {
            let width = measure(word, fontSize: fontSize, weight: .semibold).width
            let proposed = rows[rows.count - 1].isEmpty ? width : rowWidth + gap + width
            if proposed > maxWidth, !rows[rows.count - 1].isEmpty {
                rows.append([])
                rowWidth = 0
            }
            rows[rows.count - 1].append((index, word, width))
            rowWidth += (rows[rows.count - 1].count > 1 ? gap : 0) + width
        }

        var result: [WordPlacement] = []
        for (rowIndex, row) in rows.enumerated() {
            let total = row.reduce(CGFloat.zero) { $0 + $1.2 } + gap * CGFloat(max(0, row.count - 1))
            var cursor = -total / 2
            for item in row {
                result.append(WordPlacement(index: item.0, word: item.1, row: rowIndex, x: cursor + item.2 / 2, width: item.2))
                cursor += item.2 + gap
            }
        }
        return result
    }
}

private struct WordPlacement {
    let index: Int
    let word: String
    let row: Int
    let x: CGFloat
    let width: CGFloat
}

private extension String {
    var words: [String] { split(whereSeparator: { $0.isWhitespace }).map(String.init) }
}
