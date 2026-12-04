import SwiftUI
import AppKit

/// The single full-scene composition used by previews, Live View, and Screen Saver.
/// Keeping the backdrop, palette treatment, scene canvas, and track identity here
/// prevents the two full-screen modes from visually drifting apart.
struct LyricSceneRenderer: View {
    let style: SceneStyle
    let palette: StudioPalette
    let atmosphere: StudioAtmosphere
    let previous: String
    let current: String
    let next: String
    let activeWord: Int
    let wordPosition: Double
    let phase: TimeInterval
    let typography: StudioTypography
    let density: StudioDensity
    let typeScale: CGFloat
    let trackTitle: String
    let trackArtist: String
    let trackProgress: Double
    let trackIsPlaying: Bool
    let trackAlbum: String
    let trackArtworkURL: URL?
    let isLarge: Bool
    let backdropPulse: Double
    var visualFamily: VisualFamily = .liquid
    var playbackID: String = ""
    var visualTags: String = ""
    var isAmbient: Bool = false
    var nextLyricTimestamp: Double? = nil
    var trackPosition: Double? = nil
    var wordBoundaries: [Double]? = nil
    var frameDate: Date = Date()
    var settings: StudioSettings = StudioSettings()
    var afterglowLines: [AfterglowLine]? = nil
    var holdsFinalLyric: Bool = false
    var supportsWordTiming: Bool = true
    /// False where the surrounding window already names the song, so it is not printed twice.
    var showsTrackIdentity: Bool = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private var tuning: StudioSettings {
        var result = settings.normalized
        if style == .visual && !supportsWordTiming {
            result.composition = .reading
            result.wordHighlight = .none
        }
        return result
    }
    private var motionAmount: Double { tuning.motionAmount(for: atmosphere, reducedMotion: reduceMotion) }
    private var scenePhase: Double { motionAmount == 0 ? 0 : phase * motionAmount }

    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        ZStack {
            // A room paints every pixel itself, so nothing is drawn behind it. The cover, its blur, the
            // lighting and the vignette used to be composed sixty times a second and then covered completely.
            if style.ownsItsRoom {
                Color.black
            } else if style == .visual || style == .sleeve {
                // These styles live in the album's own colours: the cover, softened and slowly turning.
                // The room turns slowly behind a heavy blur; twenty steps a second are indistinguishable
                // from sixty there, and the blur is the most expensive thing these styles draw.
                LivingArtwork(url: trackArtworkURL, phase: (scenePhase * 20).rounded() / 20,
                              saturation: tuning.artworkSaturation(for: palette, atmosphere: atmosphere))
                    .opacity(tuning.artworkOpacity(for: palette))
                    .background(palette.shadow)
            } else {
            SceneArtworkBackdrop(
                url: trackArtworkURL,
                colors: style.colors,
                pulse: motionAmount == 0 ? 0 : backdropPulse * motionAmount,
                blur: atmosphere.backdropBlur,
                saturation: tuning.artworkSaturation(for: palette, atmosphere: atmosphere)
            )
            // The artwork component already softens Visual mode. A second
            // full-screen blur was redrawing an expensive surface each tick.
            .contrast(atmosphere.contrast)
            .opacity(tuning.artworkOpacity(for: palette))
            .background(palette.shadow)
            }

            if !style.ownsItsRoom, palette != .album || tuning.background == .wash {
                LinearGradient(
                    colors: palette == .album ? style.colors : palette.colors,
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .opacity(tuning.colourOverlayOpacity(for: palette))
            }

            if !style.ownsItsRoom {
            StudioAtmosphereLighting(atmosphere: atmosphere, palette: palette, strength: tuning.atmosphereStrength, phase: scenePhase)

            LinearGradient(
                colors: style == .visual
                    ? [Color.black.opacity(0.14), Color.black.opacity(0.24 + atmosphere.vignetteOpacity * tuning.atmosphereStrength * 0.40)]
                    : [Color.black.opacity(0.24), Color.black.opacity(atmosphere.vignetteOpacity * (0.5 + tuning.atmosphereStrength * 0.5))],
                startPoint: .top,
                endPoint: .bottom
            )
            }

            if style == .sleeve {
                // The record is the light in the room; everything else falls back.
                Color.black.opacity(contrast == .increased ? 0.80 : 0.34)
                RadialGradient(colors: [.clear, .black.opacity(0.36)], center: .center, startRadius: 240, endRadius: 900)
            }

            if style == .visual {
                // A uniform reading field protects the entire lyric, including
                // upcoming words, over unpredictable album artwork.
                Color.black.opacity(contrast == .increased ? 0.82 : 0.12)
                // Edges fall away so the eye rests on the lyric, whatever the cover.
                RadialGradient(colors: [.clear, .black.opacity(0.24)], center: .center, startRadius: 200, endRadius: 900)
            }

            if holdsFinalLyric, style != .visual, style != .sleeve, !style.ownsItsRoom, let finalWord = current.split(whereSeparator: \.isWhitespace).last {
                GeometryReader { geometry in
                    Text(tuning.letterCase.apply(String(finalWord)))
                        .font(typography.font(size: min(geometry.size.width * 0.15, geometry.size.height * 0.28) * tuning.textScale))
                        .foregroundStyle(palette.lyricInk)
                        .multilineTextAlignment(.center)
                        .lineLimit(3).minimumScaleFactor(0.25)
                        .padding(48)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            } else if isAmbient, style.usesLegacyStates {
                VStack(spacing: 12) {
                    Text(trackTitle)
                        .font(.system(size: isLarge ? 48 : 26, weight: .semibold))
                        .multilineTextAlignment(.center)
                        .lineLimit(4)
                        .minimumScaleFactor(0.5)
                    Text("Listening without timed lyrics")
                        .font(.system(size: isLarge ? 16 : 11))
                        .foregroundStyle(.white.opacity(0.65))
                }
                .foregroundStyle(.white.opacity(0.94))
                .padding(48)
            } else if style.usesLegacyStates, current.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                // Legacy styles only: the opening countdown. Every other style is always handed something to
                // perform, and is drawn even if it somehow is not, so a room or a record can never vanish.
                if let secondsUntilLyrics {
                ListeningInterlude(
                    secondsUntilLyrics: secondsUntilLyrics,
                    artworkURL: trackArtworkURL,
                    colors: palette == .album ? style.colors : palette.colors,
                    isPlaying: trackIsPlaying, frameDate: frameDate,
                    palette: palette, motionEnabled: motionAmount > 0
                )
                }
            } else {
                LyricEffectCanvas(
                mode: style,
                previous: previous,
                current: current,
                next: next,
                activeWord: style == .visual && !supportsWordTiming ? -1 : activeWord,
                wordPosition: style == .visual && !supportsWordTiming ? -1 : wordPosition,
                phase: scenePhase,
                typography: typography,
                density: density,
                typeScale: typeScale * tuning.textScale,
                trackTitle: trackTitle,
                trackArtist: trackArtist,
                trackProgress: trackProgress,
                trackIsPlaying: trackIsPlaying,
                trackAlbum: trackAlbum,
                trackArtworkURL: trackArtworkURL,
                isLarge: isLarge,
                presentationKey: playbackID,
                visualFamily: visualFamily,
                visualTags: visualTags,
                wordBoundaries: wordBoundaries,
                playbackTime: trackPosition,
                secondsUntilLyrics: current.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? secondsUntilLyrics : nil,
                isInterlude: current.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                frameDate: frameDate,
                palette: palette, settings: tuning, motionAmount: motionAmount,
                afterglowLines: afterglowLines
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.horizontal, horizontalSceneInset)
            .padding(.vertical, verticalSceneInset)
            }

            if showsTrackIdentity, !trackTitle.isEmpty, !style.printsTrackIdentity { trackIdentity }

            SceneTextureOverlay()
                .opacity(atmosphere.grainOpacity * tuning.atmosphereStrength)
                .allowsHitTesting(false)
        }
        .clipped()
    }

    private var horizontalSceneInset: CGFloat {
        if style == .visual || style == .sleeve || style.ownsItsRoom { return 0 }
        guard isLarge else { return style == .mercury ? 0 : 32 }
        return style == .mercury ? 0 : 56
    }

    private var secondsUntilLyrics: Double? {
        guard let nextLyricTimestamp, let trackPosition,
              nextLyricTimestamp.isFinite, trackPosition.isFinite,
              trackPosition < nextLyricTimestamp else { return nil }
        return nextLyricTimestamp - trackPosition
    }

    private var verticalSceneInset: CGFloat {
        if style == .visual || style == .sleeve || style.ownsItsRoom { return 0 }
        guard isLarge else { return style == .mercury ? 0 : 30 }
        return style == .mercury ? 0 : 44
    }

    private var trackIdentity: some View {
        HStack(spacing: isLarge ? 12 : 7) {
            SceneAlbumArtwork(
                url: trackArtworkURL,
                colors: style.colors,
                size: isLarge ? 36 : 20
            )
            VStack(alignment: .leading, spacing: 2) {
                Text(trackTitle)
                    .font(.system(size: isLarge ? 13 : (style == .visual || style == .mercury ? 11 : 8), weight: .semibold))
                    .lineLimit(1)
                Text(trackArtist)
                    .font(.system(size: isLarge ? 12 : (style == .visual || style == .mercury ? 10 : 7), weight: .regular))
                    .foregroundStyle(.white.opacity(style == .visual || style == .mercury ? 0.85 : 0.58))
                    .lineLimit(1)
            }
        }
        .foregroundStyle(.white.opacity(0.94))
        .padding(isLarge ? 42 : 18)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

/// An opening countdown before the first sung lyric, not a placeholder
/// lyric or a simulated audio-reactive visualizer.
private struct ListeningInterlude: View {
    let secondsUntilLyrics: Double?
    let artworkURL: URL?
    let colors: [Color]
    let isPlaying: Bool
    let frameDate: Date
    var palette: StudioPalette = .album
    var motionEnabled: Bool = true
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    private var reduceMotion: Bool { systemReduceMotion || !motionEnabled }

    var body: some View {
        GeometryReader { geometry in
            let scale = min(geometry.size.width / 1200, geometry.size.height / 675)
            let pulse = reduceMotion || !isPlaying ? 1.0
                : 0.76 + 0.24 * (sin(frameDate.timeIntervalSinceReferenceDate * 2.1) + 1) / 2
            HStack(alignment: .center, spacing: 120) {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 12) {
                        Circle()
                            .fill(isPlaying ? palette.accent : .gray)
                            .frame(width: 9, height: 9)
                            .opacity(pulse)
                        Text(isPlaying ? "MUSIC IS PLAYING" : "PLAYBACK PAUSED")
                            .font(.system(size: 15, weight: .semibold))
                            .tracking(2.3)
                            .foregroundStyle(palette.paper)
                    }
                    .padding(.bottom, 12)

                    if let secondsUntilLyrics, secondsUntilLyrics > 0 {
                        Text("Lyrics in")
                            .font(.system(size: 52, weight: .medium))
                            .foregroundStyle(.white.opacity(0.88))
                        Text(LyricInterludeClock.string(secondsUntilLyrics))
                            .font(.system(size: 116, weight: .light, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(Color(red: 0.96, green: 0.94, blue: 0.94))
                            .contentTransition(.numericText(countsDown: true))
                    } else {
                        Text("Waiting for lyrics")
                            .font(.system(size: 65, weight: .medium))
                            .foregroundStyle(Color(red: 0.96, green: 0.94, blue: 0.94))
                    }
                }
                .frame(width: 620, alignment: .leading)

                SceneAlbumArtwork(url: artworkURL, colors: colors, size: 210)
                    .shadow(color: .black.opacity(0.34), radius: 28, y: 18)
                    .accessibilityHidden(true)
            }
            .frame(width: 1200, height: 675)
            .scaleEffect(scale)
            .position(x: geometry.size.width / 2, y: geometry.size.height / 2)
        }
        .clipped()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityDescription)
    }

    private var accessibilityDescription: String {
        let playback = isPlaying ? "Music is playing" : "Playback paused"
        guard let secondsUntilLyrics, secondsUntilLyrics > 0 else { return "\(playback). No lyric is due yet." }
        return "\(playback). Lyrics in \(Int(ceil(secondsUntilLyrics))) seconds."
    }

}

enum LyricInterludeClock {
    static func string(_ seconds: Double) -> String {
        guard seconds.isFinite else { return "0:00" }
        let total = max(0, Int(ceil(seconds)))
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}

struct StudioAtmosphereLighting: View {
    let atmosphere: StudioAtmosphere
    let palette: StudioPalette
    let strength: Double
    let phase: Double

    var body: some View {
        GeometryReader { g in
            let shift = sin(phase * 0.12) * 0.08
            switch atmosphere {
            case .still:
                Color.clear
            case .soft:
                RadialGradient(colors: [palette.paper.opacity(0.20 * strength), .clear],
                               center: UnitPoint(x: 0.7 + shift, y: 0.3), startRadius: 0, endRadius: g.size.width * 0.65)
            case .cinematic:
                LinearGradient(colors: [palette.shadow.opacity(0.8 * strength), .clear, palette.accent.opacity(0.28 * strength)],
                               startPoint: .bottomLeading, endPoint: .topTrailing)
            case .film:
                Color(red: 0.70, green: 0.48, blue: 0.27).opacity(0.12 * strength)
            case .halo:
                RadialGradient(colors: [palette.paper.opacity(0.56 * strength), palette.accent.opacity(0.20 * strength), .clear],
                               center: UnitPoint(x: 0.78 + shift * 0.4, y: 0.4), startRadius: 0, endRadius: g.size.width * 0.55)
            case .afterDark:
                Color.black.opacity(0.42 * strength)
                RadialGradient(colors: [palette.accent.opacity(0.13 * strength), .clear],
                               center: .bottomTrailing, startRadius: 0, endRadius: g.size.width * 0.5)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

struct SceneTextureOverlay: View {
    var body: some View {
        Canvas(rendersAsynchronously: true) { context, size in
            for index in 0..<1400 {
                let x = CGFloat((index * 83) % 997) / 997 * size.width
                let y = CGFloat((index * 47) % 991) / 991 * size.height
                let diameter = CGFloat(1 + (index % 3)) * 0.55
                context.fill(
                    Path(ellipseIn: CGRect(x: x, y: y, width: diameter, height: diameter)),
                    with: .color(index.isMultiple(of: 3) ? .black.opacity(0.48) : .white.opacity(0.34))
                )
            }
        }
        .blendMode(.overlay)
        .drawingGroup(opaque: false, colorMode: .linear)
    }
}

private struct SceneArtworkBackdrop: View {
    let url: URL?
    let colors: [Color]
    let pulse: Double
    let blur: CGFloat
    let saturation: Double

    var body: some View {
        GeometryReader { proxy in
            Group {
                if let url {
                    AsyncImage(url: url) { image in
                        image.resizable().scaledToFill()
                    } placeholder: {
                        fallback
                    }
                } else {
                    fallback
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
            .blur(radius: blur)
            .saturation(saturation)
            .overlay(Color.black.opacity(0.10))
            .drawingGroup(opaque: true, colorMode: .linear)
            .scaleEffect(1.12 + pulse * 0.025)
            .clipped()
        }
    }

    private var fallback: some View {
        LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}

private struct SceneAlbumArtwork: View {
    let url: URL?
    let colors: [Color]
    let size: CGFloat

    var body: some View {
        Group {
            if let url {
                AsyncImage(url: url) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    fallback
                }
            } else {
                fallback
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: size * 0.22, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: size * 0.22, style: .continuous)
                .stroke(.white.opacity(0.16))
        }
    }

    private var fallback: some View {
        LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}

/// Three drifting fields of palette light. Gradients only: no blur pass, so the
/// full-screen surface stays cheap on every display.
struct VisualAura: View {
    let palette: StudioPalette
    let phase: Double
    let strength: Double

    private func shifted(_ degrees: Double, brightness: Double = 1) -> Color {
        let base = NSColor(palette.accent).usingColorSpace(.deviceRGB) ?? .systemPink
        var hue: CGFloat = 0, saturation: CGFloat = 0, value: CGFloat = 0, alpha: CGFloat = 0
        base.getHue(&hue, saturation: &saturation, brightness: &value, alpha: &alpha)
        let turned = (hue + degrees / 360).truncatingRemainder(dividingBy: 1)
        return Color(hue: turned < 0 ? turned + 1 : turned, saturation: min(1, saturation * 1.05), brightness: min(1, value * brightness))
    }

    var body: some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height, reach = max(w, h)
            let a = sin(phase * 0.11), b = cos(phase * 0.09)
            ZStack {
                RadialGradient(colors: [shifted(0).opacity(0.46 * strength), shifted(0).opacity(0.14 * strength), .clear],
                               center: UnitPoint(x: 0.50 + 0.05 * a, y: 0.26 + 0.04 * b), startRadius: 0, endRadius: reach * 0.50)
                RadialGradient(colors: [shifted(-48, brightness: 0.9).opacity(0.38 * strength), .clear],
                               center: UnitPoint(x: 0.06 - 0.04 * b, y: 1.02), startRadius: 0, endRadius: reach * 0.52)
                RadialGradient(colors: [shifted(38, brightness: 0.95).opacity(0.30 * strength), .clear],
                               center: UnitPoint(x: 1.0 + 0.03 * a, y: 0.10 + 0.05 * b), startRadius: 0, endRadius: reach * 0.46)
                // A floor of shadow keeps the lyric band calm over any palette.
                LinearGradient(stops: [.init(color: .clear, location: 0.52), .init(color: .black.opacity(0.42), location: 0.80),
                                       .init(color: .black.opacity(0.52), location: 1)], startPoint: .top, endPoint: .bottom)
            }
            .frame(width: w, height: h)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
