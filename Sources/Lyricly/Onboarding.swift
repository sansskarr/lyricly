import SwiftUI
import AppKit

/// The first-run tour, made as a short film rather than a form.
///
/// It opens on a montage: Lyricly's own styles performing the pitch, cut like a trailer. Then five scenes
/// that fill the window. The listener's own song lands when Spotify connects; the styles are surfed live,
/// full size; colours wash the whole picture as they are tried; the screen saver and lock screen are cards
/// that tilt under the pointer; and the last scene lifts like a curtain onto the app itself. Every control
/// is a real one, acting on the real picture.
enum TourStep: Int, CaseIterable, Identifiable {
    case welcome, music, styles, customise, views, corner, beyond, ready

    var id: Int { rawValue }
    /// The scenes after the opening montage.
    static let guided: [TourStep] = [.music, .styles, .customise, .views, .corner, .beyond, .ready]

    /// `--section tour-<slug>` opens the window on that step, for review.
    var slug: String {
        switch self {
        case .welcome: "welcome"
        case .music: "music"
        case .styles: "styles"
        case .customise: "customise"
        case .views: "views"
        case .corner: "corner"
        case .beyond: "beyond"
        case .ready: "ready"
        }
    }

    var title: String {
        switch self {
        case .welcome: "Lyrics that perform your music"
        case .music: "Start with your music"
        case .styles: "Choose how it performs"
        case .customise: "Make it yours"
        case .views: "Two ways to watch"
        case .corner: "In full screen"
        case .beyond: "Beyond the window"
        case .ready: "You\u{2019}re set"
        }
    }

    var next: TourStep? { TourStep(rawValue: rawValue + 1) }
    var previous: TourStep? { rawValue > TourStep.music.rawValue ? TourStep(rawValue: rawValue - 1) : nil }
}

// MARK: - The film

struct OnboardingFilm: View {
    @EnvironmentObject private var player: LyricPlayer
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let step: TourStep
    @ObservedObject var thumbnails: StyleThumbnails
    let go: (TourStep) -> Void
    let finish: () -> Void

    var body: some View {
        GeometryReader { geometry in
            let compact = geometry.size.height < 700 || geometry.size.width < 1080
            ZStack {
                Group {
                    switch step {
                    case .welcome: FilmOpening(begin: { go(.music) }, skip: finish)
                    case .music: FilmMusic(compact: compact, next: { go(.styles) })
                    case .styles: FilmStyles(thumbnails: thumbnails, compact: compact, back: { go(.music) }, next: { go(.customise) })
                    case .customise: FilmLook(compact: compact, back: { go(.styles) }, next: { go(.views) })
                    case .views: FilmViews(inFullScreen: false, compact: compact, back: { go(.customise) }, next: { go(.corner) })
                    case .corner: FilmViews(inFullScreen: true, compact: compact, back: { go(.views) }, next: { go(.beyond) })
                    case .beyond: FilmBeyond(thumbnails: thumbnails, compact: compact, back: { go(.corner) }, next: { go(.ready) })
                    case .ready: FilmFinale(compact: compact, back: { go(.beyond) }, finish: finish)
                    }
                }
                .id(step)
                .transition(reduceMotion ? .opacity : .asymmetric(
                    insertion: .opacity.combined(with: .offset(y: 22)).combined(with: .scale(scale: 0.985)),
                    removal: .opacity.combined(with: .scale(scale: 1.015))))
                if step != .welcome { chrome }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .animation(reduceMotion ? nil : .spring(response: 0.55, dampingFraction: 0.88), value: step)
        }
        .foregroundStyle(Chrome.text)
        .task(id: step) {
            // Review aid: `--tour-pace <seconds>` walks through the film by itself, the opening played once through.
            guard let pace = LaunchOptions.tourPace else { return }
            try? await Task.sleep(for: .seconds(step == .welcome ? MontageShot.length * Double(MontageShot.reel.count) : pace))
            guard !Task.isCancelled else { return }
            if let next = step.next { go(next) }
        }
    }

    /// Where the listener is, and the way out. Quiet enough to forget.
    private var chrome: some View {
        VStack {
            HStack(spacing: 14) {
                HStack(spacing: 5) {
                    ForEach(TourStep.guided) { marker in
                        Capsule()
                            .fill(Color.white.opacity(marker.rawValue <= step.rawValue ? 0.95 : 0.24))
                            .frame(width: marker == step ? 30 : 14, height: 4)
                    }
                }
                .accessibilityElement()
                .accessibilityLabel("Step \((TourStep.guided.firstIndex(of: step) ?? 0) + 1) of \(TourStep.guided.count)")
                Spacer()
                if step != .ready {
                    Button("Skip", action: finish)
                        .buttonStyle(.plain)
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(Color.white.opacity(0.7))
                        .padding(.horizontal, 12).frame(height: 28)
                        .background(Color.black.opacity(0.28), in: Capsule())
                        .help("Leave the tour. It is in the Help menu whenever you want it.")
                }
            }
            .frame(height: 28)
            .padding(.horizontal, 26).padding(.top, 38)
            Spacer()
        }
    }
}

// MARK: Shared parts

/// A headline that arrives the way a lyric does: one word at a time.
struct KineticLine: View {
    let text: String
    var size: CGFloat = 46
    var alignment: HorizontalAlignment = .center
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let words = text.split(separator: " ").map(String.init)
        FlowLayout(spacing: size * 0.27, lineSpacing: size * 0.06, alignment: alignment) {
            ForEach(Array(words.enumerated()), id: \.offset) { index, word in
                Text(word)
                    .font(.system(size: size, weight: .bold)).tracking(-size * 0.022)
                    .opacity(shown ? 1 : 0)
                    .offset(y: shown ? 0 : size * 0.38)
                    .blur(radius: shown ? 0 : 7)
                    .animation(reduceMotion ? nil : .spring(response: 0.55, dampingFraction: 0.8).delay(0.12 + Double(index) * 0.075), value: shown)
            }
        }
        .onAppear { shown = true }
        .accessibilityElement()
        .accessibilityLabel(text)
        .accessibilityAddTraits(.isHeader)
    }
}

/// Words set in rows, wrapping when a row is full.
struct FlowLayout: Layout {
    var spacing: CGFloat
    var lineSpacing: CGFloat
    var alignment: HorizontalAlignment = .center

    private func rows(_ subviews: Subviews, width: CGFloat) -> [(items: [(Int, CGSize)], width: CGFloat, height: CGFloat)] {
        var rows: [(items: [(Int, CGSize)], width: CGFloat, height: CGFloat)] = [([], 0, 0)]
        for (index, view) in subviews.enumerated() {
            let size = view.sizeThatFits(.unspecified)
            let needed = rows[rows.count - 1].items.isEmpty ? size.width : rows[rows.count - 1].width + spacing + size.width
            if needed > width, !rows[rows.count - 1].items.isEmpty {
                rows.append(([(index, size)], size.width, size.height))
            } else {
                rows[rows.count - 1].items.append((index, size))
                rows[rows.count - 1].width = needed
                rows[rows.count - 1].height = max(rows[rows.count - 1].height, size.height)
            }
        }
        return rows
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let laid = rows(subviews, width: proposal.width ?? .infinity)
        return CGSize(width: laid.map(\.width).max() ?? 0,
                      height: laid.map(\.height).reduce(0, +) + lineSpacing * CGFloat(max(0, laid.count - 1)))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in rows(subviews, width: bounds.width) {
            var x = alignment == .leading ? bounds.minX : bounds.minX + (bounds.width - row.width) / 2
            for (index, size) in row.items {
                subviews[index].place(at: CGPoint(x: x, y: y + (row.height - size.height) / 2), proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
            y += row.height + lineSpacing
        }
    }
}

/// The one button a scene is about.
private struct FilmButton: View {
    let title: String
    var key: String? = "\u{21A9}"
    var prominent = true
    let action: () -> Void
    @State private var hovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 9) {
                Text(title).font(.system(size: 14.5, weight: .semibold))
                if let key, prominent {
                    Text(key).font(.system(size: 11, weight: .bold))
                        .frame(width: 20, height: 20)
                        .background(Color.black.opacity(0.10), in: RoundedRectangle(cornerRadius: 5, style: .continuous))
                }
            }
            .foregroundStyle(prominent ? Color.black : Chrome.text)
            .padding(.horizontal, prominent ? 22 : 18).frame(height: 44)
            .background(prominent ? Color.white : Color.white.opacity(hovered ? 0.18 : 0.11), in: Capsule())
            .overlay(Capsule().stroke(Color.white.opacity(prominent ? 0 : 0.14), lineWidth: 1))
            .shadow(color: prominent ? Color.white.opacity(hovered ? 0.34 : 0.16) : .clear, radius: hovered ? 22 : 14)
            .scaleEffect(hovered ? 1.035 : 1)
            .contentShape(Capsule())
        }
        .buttonStyle(PressableStyle())
        .onHover { hovered = $0 }
        .animation(.spring(response: 0.3, dampingFraction: 0.7), value: hovered)
    }
}

/// Dark glass that floats on the picture.
private struct FilmGlass: ViewModifier {
    var radius: CGFloat = 26
    func body(content: Content) -> some View {
        content
            .background(Color.black.opacity(0.50), in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).stroke(Color.white.opacity(0.13), lineWidth: 1))
            .shadow(color: .black.opacity(0.45), radius: 36, y: 16)
    }
}

/// The small label over a scene's headline.
private struct Kicker: View {
    let text: String
    var body: some View {
        Text(text.uppercased())
            .font(.system(size: 11, weight: .bold)).tracking(2.2)
            .foregroundStyle(Color.white.opacity(0.55))
    }
}

// MARK: Opening

/// One shot of the opening: a style, and the line it performs.
struct MontageShot: Equatable {
    let style: SceneStyle
    var previous = ""
    let line: String
    var next = ""

    /// The pitch, told by the product. Each line is short enough to be read in the time its shot has.
    static let reel: [MontageShot] = [
        MontageShot(style: .visual, line: "this is Lyricly"),
        MontageShot(style: .neon, line: "lyrics that perform"),
        MontageShot(style: .paper, line: "every word you hear"),
        MontageShot(style: .stage, line: "the moment it is sung"),
        MontageShot(style: .poster, line: "in any style"),
        MontageShot(style: .ship, previous: "in any style", line: "you choose", next: "welcome")
    ]
    static let length = 2.4

    /// When each word of the line begins within the shot, and when the line ends.
    var boundaries: [Double] {
        let count = max(1, line.split(separator: " ").count)
        return (0...count).map { $0 == count ? Self.length + 4 : 0.22 + Double($0) * 0.30 }
    }
}

/// The opening montage: real styles, real renderers, cut on the beat, with the way in beneath them.
private struct FilmOpening: View {
    let begin: () -> Void
    let skip: () -> Void
    @State private var started = Date()
    @State private var lockupShown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            Color.black
            TimelineView(.animation(minimumInterval: 1.0 / 60.0)) { timeline in
                shot(at: max(0, timeline.date.timeIntervalSince(started)), date: timeline.date)
            }
            .allowsHitTesting(false)
            LinearGradient(stops: [.init(color: .clear, location: 0.46), .init(color: .black.opacity(0.9), location: 0.74), .init(color: .black.opacity(0.97), location: 1)],
                           startPoint: .top, endPoint: .bottom)
                .allowsHitTesting(false)
            VStack(spacing: 0) {
                Spacer()
                HStack(spacing: 12) {
                    LyriclyBrandMark(size: 40)
                    Text("Lyricly").font(.system(size: 36, weight: .bold)).tracking(-0.8)
                }
                Text("Lyrics that perform your music.")
                    .font(.system(size: 16, weight: .medium)).foregroundStyle(Color.white.opacity(0.72))
                    .padding(.top, 10)
                HStack(spacing: 10) {
                    FilmButton(title: "Get Started", action: begin).keyboardShortcut(.defaultAction)
                    FilmButton(title: "Skip the Tour", prominent: false, action: skip).keyboardShortcut(.cancelAction)
                }
                .padding(.top, 22)
            }
            .padding(.bottom, 46)
            .opacity(lockupShown ? 1 : 0)
            .offset(y: lockupShown ? 0 : 14)
        }
        .onAppear {
            started = Date()
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.7).delay(0.5)) { lockupShown = true }
        }
    }

    @ViewBuilder private func shot(at time: Double, date: Date) -> some View {
        let reel = MontageShot.reel
        let index = Int(time / MontageShot.length) % reel.count
        let within = time - Double(Int(time / MontageShot.length)) * MontageShot.length
        let now = reel[index]
        let look = StyleLook().fitted(to: now.style)
        // Each shot has its own stretch of clock, so no style mistakes one line for the last.
        let base = Double(Int(time / MontageShot.length)) * 100
        let bounds = now.boundaries.map { base + $0 }
        let position = PlaybackPresentation.wordPosition(boundaries: bounds, time: base + within)
        // A dip to black on every cut, and a slow push in between: the grammar of a trailer.
        let edge = min(within, MontageShot.length - within)
        let dip = reduceMotion ? 0 : max(0, 1 - edge / 0.13)
        LyricSceneRenderer(style: now.style, palette: look.palette, atmosphere: look.atmosphere,
            previous: now.previous, current: now.line, next: now.next,
            activeWord: Int(position), wordPosition: position, phase: reduceMotion ? 0 : time,
            typography: look.typography, density: .balanced, typeScale: 1,
            trackTitle: "Lyricly", trackArtist: "", trackProgress: 0.3, trackIsPlaying: true,
            trackAlbum: "", trackArtworkURL: nil, isLarge: true, backdropPulse: 0.5,
            playbackID: "tour|\(Int(time / MontageShot.length))|line-\(index)", trackPosition: base + within,
            wordBoundaries: bounds, frameDate: date, settings: look.settings, showsTrackIdentity: false)
            .scaleEffect(1.16 + (reduceMotion ? 0 : 0.045 * within / MontageShot.length))
            .visualEffect { content, proxy in content.offset(y: -proxy.size.height * 0.08) }
            .id(Int(time / MontageShot.length))
            .overlay(Color.black.opacity(dip))
    }
}

// MARK: Music

/// Connecting the music. The cover waits in rings of light; the listener's own song lands in its place.
private struct FilmMusic: View {
    @EnvironmentObject private var player: LyricPlayer
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let compact: Bool
    let next: () -> Void
    @State private var pulse = false

    private var connected: Bool { player.sourceState == .live || player.sourceState == .waiting }
    private var playing: Bool { player.sourceState == .live && player.spotifyIsConnected }

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)
            Kicker(text: playing ? "Now following \(player.service.name)" : "Your music")
            KineticLine(text: playing ? "There it is." : "Play something.", size: compact ? 40 : 54)
                .id(playing)
                .padding(.top, 10)
            cover.padding(.top, compact ? 22 : 34)
            VStack(spacing: 4) {
                Text(playing ? player.trackTitle : "Closer Than Yesterday")
                    .font(.system(size: 17, weight: .semibold)).lineLimit(1)
                HStack(spacing: 7) {
                    Circle().fill(SourceCopy.colour(player)).frame(width: 7, height: 7)
                    Text(playing ? "\(player.artist) \u{00B7} \(SourceCopy.status(player))" : SourceCopy.status(player))
                        .font(.system(size: 13)).foregroundStyle(Color.white.opacity(0.66)).lineLimit(1)
                }
            }
            .padding(.top, compact ? 16 : 22)
            .frame(maxWidth: 460)
            actions.padding(.top, compact ? 18 : 26)
            Text(note)
                .font(.system(size: 11.5)).foregroundStyle(Color.white.opacity(0.46))
                .multilineTextAlignment(.center).lineSpacing(2.5)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: 560)
                .padding(.top, 16)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 30).padding(.top, 40).padding(.bottom, 24)
        .onAppear { pulse = true }
        .animation(reduceMotion ? nil : .spring(response: 0.6, dampingFraction: 0.78), value: playing)
    }

    private var cover: some View {
        let side: CGFloat = compact ? 132 : 176
        return ZStack {
            // Rings going out from the cover: something is being listened for.
            ForEach(0..<3, id: \.self) { ring in
                RoundedRectangle(cornerRadius: side * 0.2, style: .continuous)
                    .stroke(Color.white.opacity(playing ? 0.0 : 0.22), lineWidth: 1.2)
                    .frame(width: side, height: side)
                    .scaleEffect(pulse && !reduceMotion ? 1.75 : 1)
                    .opacity(pulse && !reduceMotion ? 0 : 1)
                    .animation(reduceMotion ? nil : .easeOut(duration: 2.6).repeatForever(autoreverses: false).delay(Double(ring) * 0.86), value: pulse)
            }
            Group {
                if playing, let url = player.artworkURL {
                    AsyncImage(url: url) { $0.resizable().scaledToFill() } placeholder: { DemoCover() }
                        .transition(.scale(scale: 0.6).combined(with: .opacity))
                } else {
                    DemoCover().transition(.scale(scale: 0.6).combined(with: .opacity))
                }
            }
            .frame(width: side, height: side)
            .clipShape(RoundedRectangle(cornerRadius: side * 0.16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: side * 0.16, style: .continuous).stroke(Color.white.opacity(0.18), lineWidth: 1))
            .shadow(color: .black.opacity(0.55), radius: 40, y: 22)
            .rotation3DEffect(.degrees(playing ? 0 : -7), axis: (x: 0.3, y: 1, z: 0), perspective: 0.6)
        }
        .frame(height: side * 1.06)
    }

    @ViewBuilder private var actions: some View {
        HStack(spacing: 10) {
            switch player.sourceState {
            case .demo:
                // Two ways in. The app that is open now is the white one; if neither or both are, Spotify is.
                let first = MusicService.likeliest
                FilmButton(title: "Connect \(first.name)") { connect(first) }
                    .keyboardShortcut(.defaultAction)
                FilmButton(title: "Connect \(first.other.name)", prominent: false) { connect(first.other) }
                FilmButton(title: "Demo Song", prominent: false, action: next)
            case .connecting:
                FilmButton(title: "Use the Demo Song", prominent: false, action: next)
            case .needsAttention:
                if player.spotifyProblem == .notPermitted {
                    FilmButton(title: "Open Privacy Settings", key: nil) { SourcePanel.openAutomationSettings() }
                }
                FilmButton(title: "Try \(player.service.other.name)", prominent: false) { connect(player.service.other) }
                FilmButton(title: "Demo Song", prominent: false) { player.disconnectSpotify(); next() }
            case .waiting, .live:
                FilmButton(title: "Continue", action: next).keyboardShortcut(.defaultAction)
            }
        }
    }

    private func connect(_ service: MusicService) {
        UserDefaults.standard.set(true, forKey: "spotifyDisclosureAccepted")
        player.connect(service)
    }

    private var note: String {
        switch player.sourceState {
        case .demo: MusicCopy.disclosure
        case .connecting: "Looking for the song that is playing. If macOS asks whether Lyricly may control \(player.service.name), choose Allow."
        case .needsAttention: player.problemDescription ?? player.spotifyStatus
        case .waiting:
            player.spotifyIsConnected
                ? "Connected. Play a song in \(player.service.name) and Lyricly carries on."
                : "Lyricly is now waiting for \(player.service.name). Play a song there and it is picked up by itself. The first time, macOS asks whether Lyricly may control \(player.service.name): choose Allow. Until then the demo song keeps the picture moving."
        case .live: "Whatever you play from now on, Lyricly finds its lyrics and performs them. Your own .lrc files work too: click the song\u{2019}s name in the app."
        }
    }
}

// MARK: Styles

/// Choosing a style by watching it: the picture is the whole window, and the strip beneath surfs it.
private struct FilmStyles: View {
    @EnvironmentObject private var player: LyricPlayer
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ObservedObject var thumbnails: StyleThumbnails
    let compact: Bool
    let back: () -> Void
    let next: () -> Void
    /// Until the listener touches the strip, the styles change by themselves, like a shop window.
    @State private var surfing = true
    @State private var arrivedOn: SceneStyle?
    @FocusState private var focused: Bool

    private let styles = SceneStyle.allCases

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .center, spacing: 18) {
                    VStack(alignment: .leading, spacing: 3) {
                        Kicker(text: surfing ? "\(styles.count) styles \u{00B7} now showing" : "\(styles.count) styles \u{00B7} your pick")
                        KineticLine(text: player.scene.name, size: compact ? 28 : 34, alignment: .leading)
                            .id(player.scene)
                    }
                    .fixedSize()
                    Text(player.scene.description)
                        .font(.system(size: 12.5)).foregroundStyle(Color.white.opacity(0.66))
                        .lineSpacing(2).lineLimit(3)
                        .frame(maxWidth: 420, alignment: .leading)
                    Spacer(minLength: 0)
                    HStack(spacing: 8) {
                        FilmButton(title: "Back", prominent: false, action: leave(back))
                        FilmButton(title: surfing ? "Continue" : "Choose \(player.scene.name)", action: leave(next))
                            .keyboardShortcut(.defaultAction)
                    }
                }
                strip
            }
            .padding(compact ? 16 : 20)
            .modifier(FilmGlass())
            .padding(.horizontal, compact ? 14 : 22).padding(.bottom, compact ? 14 : 22)
        }
        .focusable()
        .focusEffectDisabled()
        .focused($focused)
        .onKeyPress(.leftArrow) { step(-1); return .handled }
        .onKeyPress(.rightArrow) { step(1); return .handled }
        .onAppear {
            arrivedOn = player.scene
            focused = true
        }
        // Skip leaves this scene without Back or Continue; a listener who only watched has still chosen nothing.
        .onDisappear {
            if surfing, let arrivedOn, player.scene != arrivedOn { player.scene = arrivedOn }
        }
        .task {
            // The shop window: a new style every few seconds until the listener takes over.
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(3.2))
                guard !Task.isCancelled, surfing, !reduceMotion, LaunchOptions.tourPace == nil else { continue }
                advance(by: 1, saving: false)
            }
        }
    }

    private var strip: some View {
        ScrollViewReader { reader in
            ScrollView(.horizontal) {
                LazyHStack(spacing: 10) {
                    ForEach(styles) { style in
                        FilmTile(style: style, image: thumbnails.image(for: style, look: player.look(for: style)),
                                 selected: player.scene == style, width: compact ? 118 : 146) {
                            surfing = false
                            player.scene = style
                        }
                        .id(style)
                    }
                }
                .padding(.horizontal, 4).padding(.vertical, 6)
            }
            .scrollIndicators(.never)
            .onChange(of: player.scene) { _, style in
                withAnimation(reduceMotion ? nil : .spring(response: 0.5, dampingFraction: 0.9)) { reader.scrollTo(style, anchor: .center) }
            }
            .onAppear { reader.scrollTo(player.scene, anchor: .center) }
        }
        .frame(height: (compact ? 118 : 146) * 9 / 16 + 34)
        .mask(LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.035),
                                     .init(color: .black, location: 0.965), .init(color: .clear, location: 1)],
                             startPoint: .leading, endPoint: .trailing))
    }

    private func advance(by offset: Int, saving: Bool = true) {
        guard let index = styles.firstIndex(of: player.scene) else { return }
        let style = styles[(index + offset + styles.count) % styles.count]
        if saving { player.scene = style } else { player.preview(style) }
    }

    private func step(_ offset: Int) {
        surfing = false
        advance(by: offset)
    }

    /// A listener who only watched has not chosen anything: they leave with the style they came with.
    private func leave(_ then: @escaping () -> Void) -> () -> Void {
        {
            if surfing, let arrivedOn, player.scene != arrivedOn { player.scene = arrivedOn }
            then()
        }
    }
}

private struct FilmTile: View {
    let style: SceneStyle
    let image: NSImage?
    let selected: Bool
    let width: CGFloat
    let action: () -> Void
    @State private var hovered = false

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                ZStack {
                    LinearGradient(colors: style.colors, startPoint: .topLeading, endPoint: .bottomTrailing)
                    if let image { Image(nsImage: image).resizable().scaledToFill() }
                }
                .frame(width: width, height: width * 9 / 16)
                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .stroke(Color.white.opacity(selected ? 1 : (hovered ? 0.5 : 0.12)), lineWidth: selected ? 2.5 : 1))
                .shadow(color: .black.opacity(selected ? 0.5 : 0), radius: 12, y: 6)
                .scaleEffect(selected ? 1.06 : (hovered ? 1.03 : 1))
                Text(style.name)
                    .font(.system(size: 11.5, weight: selected ? .bold : .medium))
                    .foregroundStyle(Color.white.opacity(selected ? 1 : 0.6))
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
        .onHover { hovered = $0 }
        .animation(.spring(response: 0.32, dampingFraction: 0.72), value: selected)
        .animation(.spring(response: 0.32, dampingFraction: 0.72), value: hovered)
        .accessibilityLabel("\(style.name). \(style.description)")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

// MARK: Look

/// Colour and lettering, tried on the whole picture at once.
private struct FilmLook: View {
    @EnvironmentObject private var player: LyricPlayer
    let compact: Bool
    let back: () -> Void
    let next: () -> Void

    private var offer: StyleOptions { player.scene.options }

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)
            VStack(alignment: .leading, spacing: compact ? 14 : 18) {
                HStack(alignment: .bottom, spacing: 18) {
                    VStack(alignment: .leading, spacing: 6) {
                        Kicker(text: "\(player.scene.name) \u{00B7} your look")
                        KineticLine(text: "Make it yours.", size: compact ? 30 : 38, alignment: .leading)
                        Text("Try a colour. Try a letter. Every style keeps its own look, and there is more under Customise.")
                            .font(.system(size: 12.5)).foregroundStyle(Color.white.opacity(0.66))
                            .lineSpacing(2).fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: 520, alignment: .leading)
                    }
                    Spacer(minLength: 0)
                    HStack(spacing: 8) {
                        FilmButton(title: "Back", prominent: false, action: back)
                        FilmButton(title: "Continue", action: next).keyboardShortcut(.defaultAction)
                    }
                }
                HStack(alignment: .top, spacing: compact ? 22 : 34) {
                    group("Colour", detail: name(of: player.palette)) {
                        HStack(spacing: 9) {
                            ForEach(offer.palettes) { palette in
                                Swatch(palette: palette, cover: player.scene.usesArtwork && palette == .album,
                                       selected: player.palette == palette) { player.setPalette(palette) }
                            }
                        }
                    }
                    if !offer.fonts.isEmpty {
                        group("Lettering", detail: player.typography.name) {
                            HStack(spacing: 7) {
                                ForEach(offer.fonts) { face in
                                    LetterChip(face: face, selected: player.typography == face) { player.setTypography(face) }
                                }
                            }
                        }
                    } else if !offer.letteringNote.isEmpty {
                        group("Lettering", detail: "Its own") {
                            Text(offer.letteringNote)
                                .font(.system(size: 12)).foregroundStyle(Color.white.opacity(0.6))
                                .lineSpacing(2).fixedSize(horizontal: false, vertical: true)
                                .frame(maxWidth: 300, alignment: .leading)
                        }
                    }
                    Spacer(minLength: 0)
                }
            }
            .padding(compact ? 16 : 20)
            .modifier(FilmGlass())
            .padding(.horizontal, compact ? 14 : 22).padding(.bottom, compact ? 14 : 22)
        }
    }

    private func name(of palette: StudioPalette) -> String {
        palette == .album ? (player.scene.usesArtwork ? "Album colours" : "Original") : palette.name
    }

    private func group<Content: View>(_ title: String, detail: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 7) {
                Text(title.uppercased()).font(.system(size: 10.5, weight: .bold)).tracking(1.4).foregroundStyle(Color.white.opacity(0.5))
                Text(detail).font(.system(size: 11.5, weight: .semibold)).foregroundStyle(Color.white.opacity(0.9))
            }
            content()
        }
    }
}

private struct Swatch: View {
    let palette: StudioPalette
    let cover: Bool
    let selected: Bool
    let action: () -> Void
    @State private var hovered = false

    var body: some View {
        Button(action: action) {
            ZStack {
                if cover {
                    DemoCover()
                } else {
                    palette.shadow
                    LinearGradient(stops: [.init(color: palette.accent, location: 0), .init(color: palette.accent, location: 0.5), .init(color: .clear, location: 0.5)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing)
                }
            }
            .frame(width: 38, height: 38)
            .clipShape(Circle())
            .overlay(Circle().stroke(Color.white.opacity(0.16), lineWidth: 1))
            .padding(4)
            .overlay(Circle().stroke(Color.white.opacity(selected ? 1 : 0), lineWidth: 2))
            .scaleEffect(hovered ? 1.1 : 1)
            .contentShape(Circle())
        }
        .buttonStyle(PressableStyle())
        .onHover { hovered = $0 }
        .animation(.spring(response: 0.28, dampingFraction: 0.65), value: hovered)
        .help(palette == .album ? "Original colours" : palette.name)
        .accessibilityLabel(palette == .album ? "Original colours" : palette.name)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

private struct LetterChip: View {
    let face: StudioTypography
    let selected: Bool
    let action: () -> Void
    @State private var hovered = false

    var body: some View {
        Button(action: action) {
            Text("Aa")
                .font(face.font(size: 19))
                .frame(width: 46, height: 46)
                .background(Color.white.opacity(selected ? 0.22 : (hovered ? 0.14 : 0.08)), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Color.white.opacity(selected ? 1 : 0), lineWidth: 2))
                .scaleEffect(hovered ? 1.08 : 1)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
        .onHover { hovered = $0 }
        .animation(.spring(response: 0.28, dampingFraction: 0.65), value: hovered)
        .help(face.name)
        .accessibilityLabel(face.name)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

// MARK: Views

/// A ring going out from something: this is the thing to click.
struct PulseRing<Outline: Shape>: View {
    let shape: Outline
    var reach: CGFloat = 1.5
    @State private var pulse = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        shape
            .stroke(Color.white.opacity(0.9), lineWidth: 2)
            .scaleEffect(pulse && !reduceMotion ? reach : 1)
            .opacity(pulse && !reduceMotion ? 0 : 1)
            .animation(reduceMotion ? nil : .easeOut(duration: 1.6).repeatForever(autoreverses: false), value: pulse)
            .onAppear { pulse = true }
            .allowsHitTesting(false)
    }
}

/// The two ways to watch, taught on the real controls, where they really are. It takes two scenes,
/// because the control is in two places. In the window, the way to Now Playing is the cover in the bar
/// at the foot of the picture. In full screen and on the lock screen there is no bar: it is a small round
/// cover in the bottom right corner. Each scene shows its own, in its place, ringed and named; on the
/// Now Playing card, the way back is the album. What the listener leaves it on is what they keep.
private struct FilmViews: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage("stageMinimised") private var showingCard = false
    /// The second of the two scenes: the picture as it is in full screen and on the lock screen.
    let inFullScreen: Bool
    let compact: Bool
    let back: () -> Void
    let next: () -> Void
    @State private var nudge = false

    private var pointer: String? {
        switch (inFullScreen, showingCard) {
        case (false, false): "Click this cover for Now Playing"
        case (false, true): "This cover brings the visuals back too"
        case (true, false): "In full screen, click this round cover"
        case (true, true): nil
        }
    }

    private var kicker: String {
        let place = inFullScreen ? "Full screen \u{00B7} Lock screen" : "Two ways to watch"
        return "\(place) \u{00B7} \(showingCard ? "Now Playing" : "the visuals")"
    }

    private var headline: String {
        if showingCard { return "The album takes you back." }
        return inFullScreen ? "Here it is a small round cover." : "Now Playing is one click away."
    }

    private var explanation: String {
        switch (inFullScreen, showingCard) {
        case (false, false): "The small cover at the bottom left of the picture puts the visuals away and shows what is playing. Try it."
        case (false, true): "This is Now Playing: the song, its lyric in lines, and play, pause and skip. Click the album for the visuals."
        case (true, false): "There is no bar in full screen or on the lock screen. The round cover in the bottom right corner does the same job: click it for Now Playing."
        case (true, true): "The same card, and the same way back: click the album for the visuals."
        }
    }

    private var footnote: String {
        inFullScreen
            ? "The round cover names itself for a few seconds each time the visuals come up, and whenever the pointer is on it. Whichever view you leave on is remembered everywhere."
            : "Next: full screen and the lock screen, where the same cover looks different."
    }

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                // The arrow over the real control: the bar's cover bottom left, or the round one bottom right.
                if let pointer {
                    VStack(alignment: inFullScreen ? .trailing : .leading, spacing: 6) {
                        Text(pointer)
                            .font(.system(size: 13, weight: .semibold))
                            .padding(.horizontal, 14).frame(height: 34)
                            .background(Color.black.opacity(0.74), in: Capsule())
                            .overlay(Capsule().stroke(Color.white.opacity(0.28), lineWidth: 1))
                        Image(systemName: "arrow.down")
                            .font(.system(size: 17, weight: .heavy))
                            .padding(inFullScreen ? .trailing : .leading, inFullScreen ? 18 : 17)
                            .offset(y: nudge && !reduceMotion ? 5 : 0)
                            .animation(reduceMotion ? nil : .easeInOut(duration: 0.7).repeatForever(autoreverses: true), value: nudge)
                    }
                    .shadow(color: .black.opacity(0.5), radius: 10, y: 4)
                    .padding(inFullScreen ? .trailing : .leading, 24).padding(.bottom, inFullScreen ? 88 : 80)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: inFullScreen ? .bottomTrailing : .bottomLeading)
                    .allowsHitTesting(false)
                }

                // The narration, in the corner the control is not in.
                VStack(alignment: .leading, spacing: 6) {
                    Kicker(text: kicker)
                    KineticLine(text: headline, size: compact ? 24 : 29, alignment: .leading)
                        .id(showingCard)
                    Text(explanation)
                        .font(.system(size: 12.5)).foregroundStyle(Color.white.opacity(0.72))
                        .lineSpacing(2).fixedSize(horizontal: false, vertical: true)
                    Text(footnote)
                        .font(.system(size: 11.5)).foregroundStyle(Color.white.opacity(0.48))
                        .lineSpacing(2).fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 2)
                    HStack(spacing: 8) {
                        Spacer(minLength: 0)
                        FilmButton(title: "Back", prominent: false, action: back)
                        FilmButton(title: "Continue", action: next).keyboardShortcut(.defaultAction)
                    }
                    .padding(.top, 10)
                }
                .padding(compact ? 16 : 20)
                .frame(width: max(360, min(520, geometry.size.width - 420)), alignment: .leading)
                .modifier(FilmGlass())
                .padding(.horizontal, compact ? 14 : 22).padding(.bottom, compact ? 14 : 22)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: inFullScreen ? .bottomLeading : .bottomTrailing)
            }
        }
        .onAppear { nudge = true }
        .animation(reduceMotion ? nil : .spring(response: 0.5, dampingFraction: 0.85), value: showingCard)
    }
}

// MARK: Beyond

/// Full screen, the screen saver and the lock screen, as three screens the listener can pick up.
private struct FilmBeyond: View {
    @EnvironmentObject private var player: LyricPlayer
    @ObservedObject var thumbnails: StyleThumbnails
    let compact: Bool
    let back: () -> Void
    let next: () -> Void
    @StateObject private var saver = ScreenSaverSetup()
    @AppStorage(LockScreenController.settingKey) private var onLockScreen = false

    private var picture: NSImage? { thumbnails.image(for: player.scene, look: player.look(for: player.scene)) }

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)
            Kicker(text: "Beyond the window")
            KineticLine(text: "Take it everywhere.", size: compact ? 36 : 48).padding(.top, 10)
            HStack(alignment: .top, spacing: compact ? 12 : 18) {
                ScreenCard(picture: picture, style: player.scene, kind: .full, compact: compact, delay: 0.10,
                           title: "Full screen", detail: "The song fills a screen, with nothing else on it: your second display if you have one. Escape brings you back.") {
                    FilmButton(title: "Try It", key: nil, prominent: false) { CreatorStageController.shared.open(player: player) }
                    KeyCaps(keys: ["\u{21E7}", "\u{2318}", "F"])
                }
                ScreenCard(picture: picture, style: player.scene, kind: .saver, compact: compact, delay: 0.20,
                           title: "Screen saver", detail: saver.problem ?? saver.detail) {
                    if let install = saver.installTitle {
                        FilmButton(title: install, key: nil, prominent: false) { saver.install() }
                    }
                    FilmButton(title: saver.installTitle == nil ? "Open Settings" : "Settings", key: nil, prominent: false) { ScreenSaverSettingsController.open() }
                }
                ScreenCard(picture: picture, style: player.scene, kind: .lock, compact: compact, delay: 0.30,
                           title: "Lock screen", detail: "Lock your Mac with a song on and Lyricly appears over the lock screen. Any key brings back the password field.") {
                    Toggle("", isOn: $onLockScreen).labelsHidden().toggleStyle(.switch).controlSize(.small)
                        .accessibilityLabel("Show Lyricly on the lock screen")
                    FilmButton(title: "Preview", key: nil, prominent: false) { LockScreenController.shared.preview() }
                }
            }
            .padding(.top, compact ? 20 : 34)
            HStack(spacing: 8) {
                FilmButton(title: "Back", prominent: false, action: back)
                FilmButton(title: "Continue", action: next).keyboardShortcut(.defaultAction)
            }
            .padding(.top, compact ? 18 : 30)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, compact ? 18 : 34).padding(.top, 44).padding(.bottom, 20)
        .onAppear { saver.refresh() }
    }
}

/// One screen showing the listener's own style, tilting under the pointer, with what it does beneath it.
private struct ScreenCard<Actions: View>: View {
    enum Kind { case full, saver, lock }
    let picture: NSImage?
    let style: SceneStyle
    let kind: Kind
    let compact: Bool
    let delay: Double
    let title: String
    let detail: String
    @ViewBuilder let actions: () -> Actions
    @State private var tilt = CGSize.zero
    @State private var hovered = false
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            screen
            Text(title).font(.system(size: 15.5, weight: .bold)).padding(.top, 14)
            Text(detail)
                .font(.system(size: 12)).foregroundStyle(Color.white.opacity(0.64))
                .lineSpacing(2.2).lineLimit(compact ? 3 : 4)
                .frame(maxWidth: .infinity, minHeight: compact ? 48 : 64, alignment: .topLeading)
                .padding(.top, 5)
            HStack(spacing: 8) { actions() }.padding(.top, 12)
        }
        .padding(14)
        .frame(maxWidth: 340, alignment: .leading)
        .modifier(FilmGlass(radius: 22))
        .rotation3DEffect(.degrees(Double(tilt.width) * 7), axis: (x: 0, y: 1, z: 0), perspective: 0.55)
        .rotation3DEffect(.degrees(Double(-tilt.height) * 7), axis: (x: 1, y: 0, z: 0), perspective: 0.55)
        .scaleEffect(hovered ? 1.025 : 1)
        .background(GeometryReader { geometry in
            Color.clear.onContinuousHover { phase in
                switch phase {
                case .active(let point):
                    hovered = true
                    if !reduceMotion {
                        tilt = CGSize(width: point.x / max(1, geometry.size.width) * 2 - 1, height: point.y / max(1, geometry.size.height) * 2 - 1)
                    }
                case .ended:
                    hovered = false
                    tilt = .zero
                }
            }
        })
        .animation(.spring(response: 0.4, dampingFraction: 0.7), value: tilt)
        .animation(.spring(response: 0.4, dampingFraction: 0.7), value: hovered)
        .opacity(shown ? 1 : 0)
        .offset(y: shown ? 0 : 30)
        .onAppear { withAnimation(reduceMotion ? nil : .spring(response: 0.6, dampingFraction: 0.8).delay(delay)) { shown = true } }
    }

    /// The screen itself: the style on screen now, dressed as what this card is about.
    private var screen: some View {
        Color.clear.aspectRatio(16.0 / 10.0, contentMode: .fit).overlay { ZStack {
            LinearGradient(colors: style.colors, startPoint: .topLeading, endPoint: .bottomTrailing)
            if let picture {
                GeometryReader { geometry in
                    Image(nsImage: picture).resizable().scaledToFill()
                        .frame(width: geometry.size.width, height: geometry.size.height).clipped()
                }
            }
            switch kind {
            case .full:
                EmptyView()
            case .saver:
                // Asleep: the room is dark and only the screen is lit.
                LinearGradient(colors: [.black.opacity(0.0), .black.opacity(0.35)], startPoint: .top, endPoint: .bottom)
                Image(systemName: "moon.zzz.fill").font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.85))
                    .padding(7).background(Color.black.opacity(0.45), in: Circle())
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing).padding(8)
            case .lock:
                Color.black.opacity(0.46)
                VStack(spacing: 0) {
                    Text(Date(), format: Date.FormatStyle(locale: .autoupdatingCurrent).weekday(.abbreviated).day().month(.abbreviated))
                        .font(.system(size: 9, weight: .semibold)).opacity(0.85)
                    Text(Date(), format: Date.FormatStyle(locale: .autoupdatingCurrent).hour(.defaultDigits(amPM: .omitted)).minute())
                        .font(.system(size: 23, weight: .bold)).tracking(-0.5)
                }
                .shadow(color: .black.opacity(0.5), radius: 6, y: 2)
                .frame(maxHeight: .infinity, alignment: .top).padding(.top, 7)
                Image(systemName: "lock.fill").font(.system(size: 10, weight: .bold))
                    .padding(6).background(Color.black.opacity(0.45), in: Circle())
                    .frame(maxHeight: .infinity, alignment: .bottom).padding(.bottom, 8)
            }
        } }
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Color.white.opacity(0.2), lineWidth: 1))
        .shadow(color: .black.opacity(0.5), radius: 16, y: 8)
    }
}

// MARK: Finale

/// The last scene: what to remember, then the curtain.
private struct FilmFinale: View {
    let compact: Bool
    let back: () -> Void
    let finish: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)
            Kicker(text: "That\u{2019}s the tour")
            KineticLine(text: "Enjoy the show.", size: compact ? 44 : 64).padding(.top, 10)
            Text("Four things worth keeping in your hands.")
                .font(.system(size: 14.5)).foregroundStyle(Color.white.opacity(0.68))
                .padding(.top, 12)
            HStack(alignment: .top, spacing: compact ? 10 : 14) {
                Hint(delay: 0.15, title: "Next style", detail: "Or the one before.") {
                    KeyCaps(keys: ["\u{2318}", "]"]); KeyCaps(keys: ["\u{2318}", "["])
                }
                Hint(delay: 0.23, title: "Only the song", detail: "Hides the sidebar.") { KeyCaps(keys: ["\u{2303}", "\u{2318}", "S"]) }
                Hint(delay: 0.31, title: "Now Playing", detail: "Click the cover, bottom left, for the card with play and skip.") {
                    Image(systemName: "play.square.fill").font(.system(size: 19)).foregroundStyle(Color.white.opacity(0.85))
                }
                Hint(delay: 0.39, title: "Lyrics and timing", detail: "Click the song\u{2019}s name if words run early or late.") {
                    Image(systemName: "text.quote").font(.system(size: 18, weight: .semibold)).foregroundStyle(Color.white.opacity(0.85))
                }
            }
            .padding(.top, compact ? 22 : 36)
            HStack(spacing: 8) {
                FilmButton(title: "Back", prominent: false, action: back)
                FilmButton(title: "Start Listening", action: finish).keyboardShortcut(.defaultAction)
            }
            .padding(.top, compact ? 22 : 36)
            Text("See this again any time: Help \u{25B8} Welcome Tour.")
                .font(.system(size: 11.5)).foregroundStyle(Color.white.opacity(0.42))
                .padding(.top, 16)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, compact ? 18 : 34).padding(.top, 44).padding(.bottom, 20)
    }
}

private struct Hint<Mark: View>: View {
    let delay: Double
    let title: String
    let detail: String
    @ViewBuilder let mark: () -> Mark
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) { mark() }.frame(height: 24, alignment: .leading)
            Text(title).font(.system(size: 13.5, weight: .bold)).padding(.top, 12)
            Text(detail)
                .font(.system(size: 11.5)).foregroundStyle(Color.white.opacity(0.62))
                .lineSpacing(2).fixedSize(horizontal: false, vertical: true)
                .padding(.top, 3)
        }
        .padding(14)
        .frame(maxWidth: 210, minHeight: 118, alignment: .topLeading)
        .modifier(FilmGlass(radius: 18))
        .opacity(shown ? 1 : 0)
        .offset(y: shown ? 0 : 24)
        .onAppear { withAnimation(reduceMotion ? nil : .spring(response: 0.6, dampingFraction: 0.8).delay(delay)) { shown = true } }
    }
}

/// A keyboard shortcut, drawn as its keys.
struct KeyCaps: View {
    let keys: [String]
    var body: some View {
        HStack(spacing: 3) {
            ForEach(Array(keys.enumerated()), id: \.offset) { _, key in
                Text(key)
                    .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                    .foregroundStyle(Chrome.secondary)
                    .frame(minWidth: 22, minHeight: 22)
                    .background(Chrome.fill, in: RoundedRectangle(cornerRadius: 5.5, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 5.5, style: .continuous).stroke(Chrome.hairline, lineWidth: 1))
            }
        }
        .accessibilityElement()
        .accessibilityLabel(keys.joined(separator: " "))
    }
}

// MARK: - Screen saver

/// The screen saver travels inside the app. Installing it copies it to the listener's own Screen Savers
/// folder, where macOS looks for it; nothing is installed until the listener asks.
enum ScreenSaverInstaller {
    enum State: Equatable { case unavailable, missing, outdated, current }

    static let fileName = "Lyricly Screen Saver.saver"

    static var bundled: URL? { Bundle.main.url(forResource: "Lyricly Screen Saver", withExtension: "saver") }

    static var installed: URL {
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Screen Savers/\(fileName)")
    }

    static func build(of bundle: URL) -> Int? {
        let info = NSDictionary(contentsOf: bundle.appendingPathComponent("Contents/Info.plist"))
        return (info?["CFBundleVersion"] as? String).flatMap(Int.init)
    }

    static func state(bundled: URL? = bundled, installed: URL = installed) -> State {
        let present = FileManager.default.fileExists(atPath: installed.appendingPathComponent("Contents/Info.plist").path)
        guard let bundled else { return present ? .current : .unavailable }
        guard present else { return .missing }
        guard let ours = build(of: bundled), let theirs = build(of: installed) else { return .outdated }
        return ours > theirs ? .outdated : .current
    }

    /// True when macOS has marked this bundle as downloaded and not yet cleared. A copy of an app that was
    /// downloaded carries the mark, and until Lyricly is notarised macOS may refuse to load a marked screen
    /// saver. Lyricly does not remove the mark: that is the protection working, and it says so instead.
    static func isQuarantined(_ bundle: URL = installed) -> Bool {
        getxattr(bundle.path, "com.apple.quarantine", nil, 0, 0, 0) >= 0
    }

    /// Copies the screen saver into place. The copy is finished beside its destination and then swapped in,
    /// so a failed copy never leaves half a screen saver behind.
    static func install(from bundled: URL? = bundled, to installed: URL = installed) throws {
        guard let bundled else { throw CocoaError(.fileNoSuchFile) }
        let manager = FileManager.default
        let folder = installed.deletingLastPathComponent()
        try manager.createDirectory(at: folder, withIntermediateDirectories: true)
        let staging = folder.appendingPathComponent(".\(fileName).installing")
        try? manager.removeItem(at: staging)
        try manager.copyItem(at: bundled, to: staging)
        if manager.fileExists(atPath: installed.path) {
            _ = try manager.replaceItemAt(installed, withItemAt: staging)
        } else {
            try manager.moveItem(at: staging, to: installed)
        }
    }
}

/// The screen saver's state, for the two places that set it up: the tour and the foot of the sidebar.
@MainActor final class ScreenSaverSetup: ObservableObject {
    @Published private(set) var state = ScreenSaverInstaller.state()
    @Published private(set) var problem: String?

    func refresh() { state = ScreenSaverInstaller.state() }

    /// Installed, but marked by macOS in a way that may stop it loading. Said plainly rather than hidden.
    var mayBeBlocked: Bool { state == .current && ScreenSaverInstaller.isQuarantined() }

    /// What the install button says, or nil when there is nothing to install.
    var installTitle: String? {
        switch state {
        case .missing: "Install"
        case .outdated: "Update"
        case .current, .unavailable: nil
        }
    }

    var detail: String {
        switch state {
        case .missing: "Install it, then choose Lyricly in System Settings. Keep Lyricly open: the screen saver performs whatever the app is playing."
        case .outdated: "A newer screen saver came with this version of Lyricly. Update it, then check Lyricly is still chosen in System Settings."
        case .current:
            mayBeBlocked
                ? "Installed, but macOS may refuse to load it: this test build has not been checked by Apple yet. If the screen saver stays blank after you choose it in System Settings, that is why."
                : "Installed. Choose Lyricly in System Settings, and keep Lyricly open: the screen saver performs whatever the app is playing."
        case .unavailable: "Choose Lyricly in System Settings. Keep Lyricly open: the screen saver performs whatever the app is playing."
        }
    }

    func install() {
        do {
            try ScreenSaverInstaller.install()
            problem = nil
        } catch {
            problem = "The screen saver could not be installed: \(error.localizedDescription)"
        }
        refresh()
    }
}
