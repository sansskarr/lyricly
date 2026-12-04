import SwiftUI
import AppKit

/// The Lyricly window. The picture is the product, so the picture gets the window: a live stage, and
/// beside it one quiet sidebar that holds every choice. Hide the sidebar and only the song is left.
///
/// The chrome is neutral on purpose. Ten styles each bring their own colour; a coloured interface
/// would argue with all of them.
enum Chrome {
    static let sidebar = Color(red: 0.071, green: 0.074, blue: 0.086)
    static let text = Color.white.opacity(0.94)
    static let secondary = Color.white.opacity(0.58)
    static let tertiary = Color.white.opacity(0.36)
    static let fill = Color.white.opacity(0.07)
    static let fillHover = Color.white.opacity(0.11)
    static let fillSelected = Color.white.opacity(0.19)
    static let hairline = Color.white.opacity(0.09)
    static let live = Color(red: 0.32, green: 0.86, blue: 0.50)
    static let caution = Color(red: 1.0, green: 0.74, blue: 0.30)
    static let sidebarWidth: CGFloat = 316
}

enum SidebarTab: String, CaseIterable, Identifiable {
    case styles, customise
    var id: String { rawValue }
    var title: String { self == .styles ? "Styles" : "Customise" }
}

/// Review aids: `--section styles|customise|hidden|welcome|tour-music|tour-styles|tour-customise|tour-beyond|tour-ready`
/// opens the window in a known state without touching what the listener has saved. Used with `--snapshot`.
enum LaunchOptions {
    static let section: String? = {
        let arguments = CommandLine.arguments
        guard let index = arguments.firstIndex(of: "--section"), index + 1 < arguments.count else { return nil }
        return arguments[index + 1].lowercased()
    }()
    static var isReview: Bool { CommandLine.arguments.contains("--snapshot") }
    /// `--tour-pace <seconds>`: the tour walks through its scenes by itself, for capturing them.
    static let tourPace: Double? = {
        let arguments = CommandLine.arguments
        guard let index = arguments.firstIndex(of: "--tour-pace"), index + 1 < arguments.count else { return nil }
        return Double(arguments[index + 1])
    }()
    /// `--bare yes`: the picture alone, with none of the window's controls, for capturing posters.
    static var isBare: Bool { CommandLine.arguments.contains("--bare") }
}

struct StudioWindow: View {
    @EnvironmentObject private var player: LyricPlayer
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage("sidebarVisible") private var savedSidebarVisible = true
    @AppStorage("sidebarTab") private var savedTab = SidebarTab.styles.rawValue
    @AppStorage("welcomeDone") private var welcomeDone = false
    /// Where the listener is in the first-run tour; -1 when they are not in it. The Help menu sets it to 0.
    @AppStorage("tourStep") private var tourStep = -1
    @StateObject private var thumbnails = StyleThumbnails()
    @State private var controlsShown = true
    @State private var pointerOnControls = false
    @State private var showingSource = false
    @State private var hideTask: Task<Void, Never>?

    private var sidebarVisible: Bool {
        switch LaunchOptions.section {
        case "hidden", "welcome": false
        case .some: true
        case nil: savedSidebarVisible
        }
    }

    private var tab: SidebarTab {
        if let section = LaunchOptions.section, let forced = SidebarTab(rawValue: section) { return forced }
        return SidebarTab(rawValue: savedTab) ?? .styles
    }

    /// The step of the tour on screen, if the listener is in it.
    private var tour: TourStep? {
        if let section = LaunchOptions.section {
            if let step = TourStep.allCases.first(where: { section == "tour-\($0.slug)" || section == $0.slug && $0 == .welcome }) { return step }
        }
        if LaunchOptions.isReview { return nil }
        if let step = TourStep(rawValue: tourStep) { return step }
        // A first launch. Anyone who connected under an earlier window has already found their way around.
        return !welcomeDone && !player.spotifyLinked && !UserDefaults.standard.bool(forKey: "spotifyDisclosureAccepted") ? .welcome : nil
    }

    private var showsWelcome: Bool { tour == .welcome }

    /// Something is open beside the picture: the sidebar, or the tour in its place.
    private var panelOpen: Bool { tour == nil && sidebarVisible }

    /// Scenes that are about the picture show it sharp; the others use it as scenery, soft and dark.
    private var stageIsScenery: Bool { tour == .music || tour == .beyond || tour == .ready }

    /// Scenes with a console along the foot of the window: the picture is lifted clear of it.
    private var stageIsLifted: Bool { tour == .styles || tour == .customise || tour == .views }

    private func finishTour() {
        // A first run ends with the sidebar open on the styles. A listener seeing the tour again keeps
        // their window the way they had it.
        let firstRun = !welcomeDone
        welcomeDone = true
        tourStep = -1
        if firstRun {
            savedSidebarVisible = true
            savedTab = SidebarTab.styles.rawValue
            // The tour asks a new listener to try the Now Playing card. Their first sight of the app
            // itself is still the style they chose; someone seeing the tour again keeps their own view.
            UserDefaults.standard.set(false, forKey: "stageMinimised")
        }
    }

    var body: some View {
        ZStack {
            HStack(spacing: 0) {
                stage
                if sidebarVisible, tour == nil {
                    Sidebar(tab: Binding(get: { tab }, set: { savedTab = $0.rawValue }), thumbnails: thumbnails)
                        .transition(.move(edge: .trailing))
                }
            }
            if let tour {
                // The tour takes the whole window; the picture underneath is its scenery.
                OnboardingFilm(step: tour, thumbnails: thumbnails, go: { tourStep = $0.rawValue }, finish: finishTour)
                    .transition(.opacity.combined(with: .scale(scale: 1.04)))
            }
        }
        .background(Color.black)
        .ignoresSafeArea()
        .foregroundStyle(Chrome.text)
        .tint(.white)
        .preferredColorScheme(.dark)
        .animation(reduceMotion ? nil : .spring(response: 0.36, dampingFraction: 0.9), value: panelOpen)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.6), value: tour)
        .onChange(of: panelOpen) { _, _ in pointerMoved() }
        .onChange(of: player.isPlaying) { _, _ in pointerMoved() }
        .onChange(of: showingSource) { _, _ in pointerMoved() }
    }

    // MARK: Stage

    private var stage: some View {
        ZStack {
            // With the sidebar open the chip below names the song; alone, the picture names it itself.
            // The opening montage covers the whole window, so the song underneath is not drawn at all.
            if tour == .welcome {
                Color.black
            } else {
                PerformanceStage(showsTrackIdentity: tour == nil && !panelOpen && !controlsShown && !LaunchOptions.isBare,
                                 // The tour's scene on full screen shows the picture as full screen does:
                                 // no bar, and the round cover in the corner.
                                 showsCornerButton: tour == .corner,
                                 // The tour shows the animation whatever was chosen, except in the scene that
                                 // teaches the choice itself.
                                 forcesAnimation: tour != nil && tour != .views && tour != .corner,
                                 teachesSwitch: tour == .views || tour == .corner)
                    .scaleEffect(stageIsScenery ? 1.12 : (stageIsLifted ? 1.2 : 1))
                    .visualEffect { [lifted = stageIsLifted] content, proxy in content.offset(y: lifted ? -proxy.size.height * 0.10 : 0) }
                    .blur(radius: stageIsScenery ? 46 : 0)
                    .overlay(Color.black.opacity(stageIsScenery ? 0.5 : 0))
            }
            stageControls
                // The tour hides the window's own controls, except in the scene that teaches one of them:
                // there the song's bar is shown where it really is, with its cover ringed.
                .opacity((controlsShown && tour == nil || tour == .views) && !LaunchOptions.isBare ? 1 : 0)
                .allowsHitTesting(tour == nil || tour == .views)
                .animation(.easeInOut(duration: reduceMotion ? 0 : 0.35), value: controlsShown)
                .task { LockScreenController.shared.start(player: player) }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipped()
        .contentShape(Rectangle())
        .onContinuousHover { _ in pointerMoved() }
    }

    /// With the sidebar open the listener is choosing, so the controls stay. With it closed they are
    /// watching, so the controls leave after a few seconds and come back when the pointer moves.
    private func pointerMoved() {
        if !controlsShown { controlsShown = true }
        hideTask?.cancel()
        guard !panelOpen, player.isPlaying, !LaunchOptions.isReview else { return }
        hideTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(3))
            guard !Task.isCancelled, !panelOpen, !pointerOnControls, !showingSource, !showsWelcome else { return }
            controlsShown = false
        }
    }

    /// Controls never slip away from under the pointer; the countdown starts again once it leaves them.
    private func pointerOverControl(_ inside: Bool) {
        pointerOnControls = inside
        pointerMoved()
    }

    private var stageControls: some View {
        ZStack {
            VStack(spacing: 0) {
                LinearGradient(colors: [.black.opacity(0.42), .clear], startPoint: .top, endPoint: .bottom).frame(height: 96)
                Spacer(minLength: 0)
                LinearGradient(colors: [.clear, .black.opacity(0.50)], startPoint: .top, endPoint: .bottom).frame(height: 120)
            }
            .allowsHitTesting(false)
            VStack(spacing: 0) {
                HStack(spacing: 8) {
                    Spacer()
                    if tour == nil {
                    GlassButton(symbol: "arrow.up.left.and.arrow.down.right", title: "Full Screen",
                                help: "Fill a screen with the song (Shift-Command-F): your second display if you have one. Press Escape to come back.") {
                        CreatorStageController.shared.open(player: player)
                    }
                    }
                    // During the tour the guide has the sidebar's place; there is nothing to show or hide.
                    if tour == nil {
                        GlassButton(symbol: "sidebar.right", title: nil,
                                    help: sidebarVisible ? "Hide the sidebar (Control-Command-S)" : "Show styles and options (Control-Command-S)") {
                            savedSidebarVisible.toggle()
                        }
                        .accessibilityLabel(sidebarVisible ? "Hide sidebar" : "Show sidebar")
                    }
                }
                .onHover(perform: pointerOverControl)
                Spacer(minLength: 0)
                HStack(alignment: .bottom, spacing: 12) {
                    NowPlayingChip(showingSource: $showingSource, offersConnect: tour == nil, spotlight: tour == .views)
                        .onHover(perform: pointerOverControl)
                    Spacer(minLength: 0)
                    if !panelOpen, tour == nil { StyleStepper().onHover(perform: pointerOverControl) }
                }
            }
            .padding(16)
        }
    }
}

// MARK: - Stage controls

/// A control that floats on the picture: dark glass, readable over any of the ten styles.
private struct GlassSurface: ViewModifier {
    var radius: CGFloat = 18
    func body(content: Content) -> some View {
        content
            .background(Color.black.opacity(0.46), in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).stroke(Color.white.opacity(0.14), lineWidth: 1))
    }
}

private struct GlassButton: View {
    let symbol: String
    let title: String?
    let help: String
    let action: () -> Void
    @State private var hovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 7) {
                Image(systemName: symbol).font(.system(size: 12.5, weight: .semibold))
                if let title { Text(title).font(.system(size: 12.5, weight: .semibold)) }
            }
            .padding(.horizontal, title == nil ? 11 : 14)
            .frame(height: 34)
            .background(Color.white.opacity(hovered ? 0.10 : 0), in: Capsule())
            .modifier(GlassSurface(radius: 17))
            .contentShape(Capsule())
        }
        .buttonStyle(PressableStyle())
        .onHover { hovered = $0 }
        .help(help)
    }
}

struct PressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.7 : 1)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

/// What is playing, where it comes from, and whether its lyrics were found. One click for the details.
private struct NowPlayingChip: View {
    @EnvironmentObject private var player: LyricPlayer
    @Binding var showingSource: Bool
    /// The tour has its own step for connecting; a second white button on the picture would compete with it.
    var offersConnect = true
    /// The tour's scene on switching views rings the cover: this is the thing to click.
    var spotlight = false
    @State private var hovered = false
    @AppStorage("stageMinimised") private var stageMinimised = false

    var body: some View {
        HStack(spacing: 10) {
            Button { stageMinimised.toggle() } label: {
                TrackArtwork(url: player.spotifyIsConnected ? player.artworkURL : nil)
                    .frame(width: 38, height: 38)
                    .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                    .background { if spotlight { PulseRing(shape: RoundedRectangle(cornerRadius: 9, style: .continuous), reach: 1.9) } }
                    .overlay(alignment: .bottomTrailing) {
                        Image(systemName: stageMinimised ? "arrow.up.left.and.arrow.down.right" : "arrow.down.right.and.arrow.up.left")
                            .font(.system(size: 7.5, weight: .bold)).foregroundStyle(.white)
                            .frame(width: 14, height: 14).background(Color.black.opacity(0.62), in: Circle())
                            .offset(x: 3, y: 3)
                    }
                    .contentShape(Rectangle())
            }
            .buttonStyle(PressableStyle())
            .help(stageMinimised ? "Bring the lyric animation back" : "Put the animation away and show what is playing")
            .accessibilityLabel(stageMinimised ? "Show the lyric animation" : "Show now playing")
            Button { showingSource.toggle() } label: {
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(title).font(.system(size: 13, weight: .semibold)).lineLimit(1)
                        HStack(spacing: 6) {
                            Circle().fill(SourceCopy.colour(player)).frame(width: 7, height: 7)
                            Text(subtitle).font(.system(size: 11.5)).foregroundStyle(Chrome.secondary).lineLimit(1)
                        }
                    }
                    .frame(maxWidth: 300, alignment: .leading)
                    .fixedSize(horizontal: true, vertical: false)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(PressableStyle())
            .help("Music source and lyric details")
            .accessibilityLabel("\(title). \(subtitle). Show source details.")
            .popover(isPresented: $showingSource, arrowEdge: .top) { SourcePanel().environmentObject(player) }

            if !player.spotifyIsConnected {
                Button { player.toggle() } label: {
                    Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 12, weight: .semibold))
                        .frame(width: 30, height: 30)
                        .background(Chrome.fillHover, in: Circle())
                        .contentShape(Circle())
                }
                .buttonStyle(PressableStyle())
                .help(player.isPlaying ? "Pause the demo song (Space)" : "Play the demo song (Space)")
                .accessibilityLabel(player.isPlaying ? "Pause demo song" : "Play demo song")
            }
            if player.sourceState == .demo, offersConnect {
                Button { showingSource = true } label: {
                    Text("Connect Music")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(.black)
                        .padding(.horizontal, 13).frame(height: 30)
                        .background(Color.white, in: Capsule())
                        .contentShape(Capsule())
                }
                .buttonStyle(PressableStyle())
            }
        }
        .padding(.leading, 7).padding(.trailing, 9).padding(.vertical, 7)
        .background(Color.white.opacity(hovered ? 0.05 : 0), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .modifier(GlassSurface(radius: 14))
        .onHover { hovered = $0 }
    }

    private var title: String {
        player.spotifyIsConnected ? player.trackTitle : "Closer Than Yesterday"
    }

    private var subtitle: String {
        let status = SourceCopy.status(player)
        return player.spotifyIsConnected ? "\(player.artist) · \(status)" : status
    }
}

/// What Lyricly does with a listener's music, said the same way wherever it is said.
enum MusicCopy {
    static let disclosure = "macOS will ask once whether Lyricly may read your music app. Lyricly reads what is playing, and only plays, pauses or skips when you press those buttons here. To find lyrics it sends the song\u{2019}s title, artist, album and length to LRCLIB, and it downloads the cover; for Apple Music the cover is looked up from Apple by artist and title."
}

/// One place for the words that describe the music source, so the chip and the panel never disagree.
@MainActor enum SourceCopy {
    static func status(_ player: LyricPlayer) -> String {
        switch player.sourceState {
        case .demo: return "Demo song"
        case .connecting: return "Connecting to \(player.service.name)…"
        case .needsAttention: return "\(player.service.name) needs a moment of your attention"
        case .waiting: return player.spotifyIsConnected ? "\(player.service.name) stopped" : "Demo song · waiting for \(player.service.name)"
        case .live:
            if !player.isPlaying { return "Paused" }
            switch player.lyricsState {
            case .finding, .demo: return "Finding lyrics…"
            case .word: return "Synced word by word"
            case .line: return "Synced line by line"
            case .own: return player.lyricsAreWordTimed ? "Your lyrics, word by word" : "Your lyrics, line by line"
            case .instrumental: return "Instrumental"
            case .untimed: return "Lyrics not timed yet"
            case .missing: return "No lyrics found"
            case .unreachable: return "Lyrics can't be reached"
            }
        }
    }

    static func colour(_ player: LyricPlayer) -> Color {
        switch player.sourceState {
        case .demo, .connecting: return Chrome.tertiary
        case .needsAttention, .waiting: return Chrome.caution
        case .live:
            if player.lyricsLookupInProgress || !player.isPlaying || player.lyricsState == .instrumental { return Chrome.secondary }
            return player.lyricsAvailable ? Chrome.live : Chrome.caution
        }
    }
}

private struct TrackArtwork: View {
    let url: URL?
    var body: some View {
        if let url {
            AsyncImage(url: url) { $0.resizable().scaledToFill() } placeholder: { Color.white.opacity(0.08) }
        } else {
            DemoCover()
        }
    }
}

/// The source panel: what Lyricly is following, what it does with it, and the one action that fits.
struct SourcePanel: View {
    @EnvironmentObject private var player: LyricPlayer

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Circle().fill(SourceCopy.colour(player)).frame(width: 8, height: 8)
                Text(heading).font(.system(size: 14, weight: .semibold))
            }
            Text(detail)
                .font(.system(size: 12.5)).foregroundStyle(Chrome.secondary)
                .lineSpacing(2).fixedSize(horizontal: false, vertical: true)
            if player.sourceState == .live {
                Divider().overlay(Chrome.hairline)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Lyrics").font(.system(size: 10.5, weight: .semibold)).tracking(0.8).foregroundStyle(Chrome.tertiary)
                    Text(player.lyricsStatus)
                        .font(.system(size: 12.5)).foregroundStyle(Chrome.text)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if !player.lyricsAvailable && !player.lyricsLookupInProgress && player.lyricsState != .instrumental {
                    Text("Have the lyrics as a .lrc file? Name it “\(player.lyricFileName)”, put it in the Lyrics folder, then look again.")
                        .font(.system(size: 11.5)).foregroundStyle(Chrome.tertiary)
                        .lineSpacing(2).fixedSize(horizontal: false, vertical: true)
                }
                if !player.lyricsLookupInProgress {
                    HStack(spacing: 8) {
                        Button("Look Again") { player.retryLyricsLookup() }
                        Button("Lyrics Folder") { player.openLyricsFolder() }
                    }
                    .controlSize(.small)
                }
                if player.lyricsAvailable {
                    Divider().overlay(Chrome.hairline)
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Timing").font(.system(size: 10.5, weight: .semibold)).tracking(0.8).foregroundStyle(Chrome.tertiary)
                        TimingRow(title: "This song", value: player.thisSongDelay) { player.nudgeLyrics(by: $0, everySong: false) }
                        TimingRow(title: "Every song", value: player.everySongDelay) { player.nudgeLyrics(by: $0, everySong: true) }
                        Text("Later if words appear before they are sung, as with wireless speakers. Earlier if they trail.")
                            .font(.system(size: 11.5)).foregroundStyle(Chrome.tertiary)
                            .lineSpacing(2).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            if player.sourceState == .demo {
                Text(MusicCopy.disclosure)
                    .font(.system(size: 11.5)).foregroundStyle(Chrome.tertiary)
                    .lineSpacing(2).fixedSize(horizontal: false, vertical: true)
            }
            HStack(spacing: 8) {
                switch player.sourceState {
                case .demo:
                    // The app that is open now is offered first.
                    let first = MusicService.likeliest
                    Button("Connect \(first.name)") { connect(first) }
                        .buttonStyle(.borderedProminent).tint(.white).foregroundStyle(.black)
                    Button(first.other.name) { connect(first.other) }
                        .help("Follow \(first.other.name) instead")
                case .needsAttention:
                    if player.spotifyProblem == .notPermitted {
                        Button("Open Privacy Settings") { SourcePanel.openAutomationSettings() }
                            .buttonStyle(.borderedProminent).tint(.white).foregroundStyle(.black)
                    }
                    Button("Use \(player.service.other.name)") { connect(player.service.other) }
                    Button("Demo Song") { player.disconnectSpotify() }
                case .connecting, .waiting, .live:
                    Button("Disconnect") { player.disconnectSpotify() }
                    Button("Use \(player.service.other.name)") { connect(player.service.other) }
                        .help("Follow \(player.service.other.name) instead of \(player.service.name)")
                }
            }
            .controlSize(.regular)
            .padding(.top, 2)
        }
        .padding(18)
        .frame(width: 308, alignment: .leading)
        .foregroundStyle(Chrome.text)
        .preferredColorScheme(.dark)
    }

    private func connect(_ service: MusicService) {
        UserDefaults.standard.set(true, forKey: "spotifyDisclosureAccepted")
        player.connect(service)
    }

    private var heading: String {
        let name = player.service.name
        return switch player.sourceState {
        case .demo: "Playing the demo song"
        case .connecting: "Connecting to \(name)"
        case .waiting: player.spotifyIsConnected ? "\(name) stopped" : "Waiting for \(name)"
        case .needsAttention: "\(name) can't be read yet"
        case .live: "Following \(name)"
        }
    }

    private var detail: String {
        switch player.sourceState {
        case .demo: "Connect Spotify or Apple Music and Lyricly performs whatever you play, in the style you choose."
        case .connecting: "Looking for the song that is playing."
        case .waiting:
            player.spotifyIsConnected ? "The last song is held where it stopped. Play something and Lyricly carries on."
                : "Play a song in \(player.service.name) and Lyricly picks it up by itself. Until then, the demo song keeps the picture moving."
        case .needsAttention: player.problemDescription ?? player.spotifyStatus
        case .live: "\(player.trackTitle)\n\(player.artist) · \(player.album)"
        }
    }

    static func openAutomationSettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation") else { return }
        NSWorkspace.shared.open(url)
    }
}

/// One line of the timing correction: how far the lyrics have been moved, and a step either way.
private struct TimingRow: View {
    let title: String
    let value: TimeInterval
    let nudge: (TimeInterval) -> Void

    var body: some View {
        HStack(spacing: 8) {
            Text(title).font(.system(size: 12.5, weight: .medium))
            Spacer(minLength: 4)
            Text(value == 0 ? "In time" : String(format: "%.2f s %@", abs(value), value > 0 ? "later" : "earlier"))
                .font(.system(size: 11.5)).monospacedDigit().foregroundStyle(value == 0 ? Chrome.tertiary : Chrome.text)
            step("minus", -0.05, "Show the words \(title.lowercased()) 0.05 seconds earlier")
            step("plus", 0.05, "Show the words \(title.lowercased()) 0.05 seconds later")
        }
    }

    private func step(_ symbol: String, _ amount: TimeInterval, _ help: String) -> some View {
        Button { nudge(amount) } label: {
            Image(systemName: symbol).font(.system(size: 10.5, weight: .bold))
                .frame(width: 24, height: 22)
                .background(Chrome.fillHover, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(help)
        .accessibilityLabel(help)
    }
}

/// With the sidebar away, a small way to move through the styles without bringing it back.
private struct StyleStepper: View {
    @EnvironmentObject private var player: LyricPlayer
    var body: some View {
        HStack(spacing: 2) {
            step("chevron.left", -1, "Previous style (Command-[)")
            Text(player.scene.name)
                .font(.system(size: 12.5, weight: .semibold))
                .frame(minWidth: 84)
            step("chevron.right", 1, "Next style (Command-])")
        }
        .padding(.horizontal, 4).frame(height: 34)
        .modifier(GlassSurface(radius: 17))
    }

    private func step(_ symbol: String, _ offset: Int, _ help: String) -> some View {
        Button { player.stepStyle(by: offset) } label: {
            Image(systemName: symbol).font(.system(size: 11.5, weight: .bold))
                .frame(width: 28, height: 28).contentShape(Circle())
        }
        .buttonStyle(PressableStyle())
        .help(help)
        .accessibilityLabel(offset < 0 ? "Previous style" : "Next style")
    }
}

// MARK: - Sidebar

private struct Sidebar: View {
    @EnvironmentObject private var player: LyricPlayer
    @Binding var tab: SidebarTab
    @ObservedObject var thumbnails: StyleThumbnails

    var body: some View {
        VStack(spacing: 0) {
            Segments(items: SidebarTab.allCases.map { ($0, $0.title) }, selection: $tab, label: "Sidebar section")
                .padding(.horizontal, 16).padding(.top, 14).padding(.bottom, 12)
            Divider().overlay(Chrome.hairline)
            ScrollView {
                Group {
                    switch tab {
                    case .styles: StyleGallery(thumbnails: thumbnails, showOptions: { tab = .customise })
                    case .customise: Customiser()
                    }
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollIndicators(.automatic)
            Divider().overlay(Chrome.hairline)
            ScreenSaverRow()
        }
        .frame(width: Chrome.sidebarWidth)
        .frame(maxHeight: .infinity)
        .background(Chrome.sidebar)
        .overlay(alignment: .leading) { Rectangle().fill(Chrome.hairline).frame(width: 1) }
    }
}

private struct ScreenSaverRow: View {
    @AppStorage(LockScreenController.settingKey) private var onLockScreen = false
    @StateObject private var saver = ScreenSaverSetup()

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Image(systemName: "lock.display").font(.system(size: 15)).foregroundStyle(Chrome.secondary).frame(width: 22)
                VStack(alignment: .leading, spacing: 1) {
                    Text("Lock screen").font(.system(size: 12.5, weight: .semibold))
                    Text("Shows what is playing when you lock your Mac.").font(.system(size: 11)).foregroundStyle(Chrome.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 4)
                Button("Preview") { LockScreenController.shared.preview() }
                    .controlSize(.small)
                    .help("See the lock screen view now, without locking your Mac.")
                Toggle("", isOn: $onLockScreen).labelsHidden().toggleStyle(.switch).controlSize(.small)
                    .help("Lock your Mac with a song on and Lyricly appears over the lock screen. Any key, or Unlock, brings back the password field.")
                    .accessibilityLabel("Show Lyricly on the lock screen")
            }
            .padding(.horizontal, 16).padding(.top, 12).padding(.bottom, 4)
            saverRow
        }
    }

    private var saverRow: some View {
        HStack(spacing: 10) {
            Image(systemName: "display").font(.system(size: 15)).foregroundStyle(Chrome.secondary).frame(width: 22)
            VStack(alignment: .leading, spacing: 1) {
                Text("Screen saver").font(.system(size: 12.5, weight: .semibold))
                Text(saver.mayBeBlocked ? "Installed, but macOS may block this test build." : "Runs when your Mac is idle.")
                    .font(.system(size: 11)).foregroundStyle(saver.mayBeBlocked ? Chrome.caution : Chrome.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 4)
            if let install = saver.installTitle {
                // Nothing is installed until the listener asks; then System Settings opens to choose it.
                Button(install) {
                    saver.install()
                    if saver.problem == nil { ScreenSaverSettingsController.open() }
                }
                .controlSize(.small)
                .help(saver.problem ?? "Puts the Lyricly screen saver in your Screen Savers folder, then opens System Settings so you can choose it.")
            } else {
                Button("Set Up…") { ScreenSaverSettingsController.open() }
                    .controlSize(.small)
                    .help("Opens System Settings, where you can choose Lyricly as the screen saver.")
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 12)
        .onAppear { saver.refresh() }
    }
}

/// Every style, shown as it really looks with the listener's own colours and lettering.
struct StyleGallery: View {
    @EnvironmentObject private var player: LyricPlayer
    @ObservedObject var thumbnails: StyleThumbnails
    let showOptions: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            shelf(SceneStyle.allCases.filter { !$0.isImmersive })
            // The immersive styles are a different kind of thing, and say so.
            VStack(alignment: .leading, spacing: 3) {
                Text("IMMERSIVE").font(.system(size: 10.5, weight: .semibold)).tracking(0.9).foregroundStyle(Chrome.tertiary)
                Text("Pictures to be inside. Best full screen, in the dark.")
                    .font(.system(size: 11.5)).foregroundStyle(Chrome.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.top, 6)
            shelf(SceneStyle.allCases.filter(\.isImmersive))
            VStack(alignment: .leading, spacing: 6) {
                Text(player.scene.name).font(.system(size: 15, weight: .semibold))
                Text(player.scene.description)
                    .font(.system(size: 12.5)).foregroundStyle(Chrome.secondary)
                    .lineSpacing(2).fixedSize(horizontal: false, vertical: true)
                Button(action: showOptions) {
                    HStack(spacing: 5) {
                        Text("Customise \(player.scene.name)")
                        Image(systemName: "chevron.right").font(.system(size: 10, weight: .bold))
                    }
                    .font(.system(size: 12.5, weight: .semibold))
                    .padding(.horizontal, 12).frame(height: 30)
                    .background(Chrome.fillHover, in: Capsule())
                    .contentShape(Capsule())
                }
                .buttonStyle(PressableStyle())
                .padding(.top, 6)
            }
        }
    }
}

private extension StyleGallery {
    func shelf(_ styles: [SceneStyle]) -> some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 14) {
            ForEach(styles) { style in
                StyleTile(style: style, image: thumbnails.image(for: style, look: player.look(for: style)),
                          selected: player.scene == style) { player.scene = style }
            }
        }
    }
}

private struct StyleTile: View {
    let style: SceneStyle
    let image: NSImage?
    let selected: Bool
    let action: () -> Void
    @State private var hovered = false

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 7) {
                ZStack {
                    LinearGradient(colors: style.colors, startPoint: .topLeading, endPoint: .bottomTrailing)
                    if let image { Image(nsImage: image).resizable().scaledToFill() }
                }
                .aspectRatio(16.0 / 9.0, contentMode: .fit)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(Color.white.opacity(0.10), lineWidth: 1))
                .padding(3)
                .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .stroke(Color.white.opacity(selected ? 1 : (hovered ? 0.32 : 0)), lineWidth: 2))
                Text(style.name)
                    .font(.system(size: 12.5, weight: selected ? .semibold : .medium))
                    .foregroundStyle(selected ? Chrome.text : Chrome.secondary)
                    .padding(.leading, 4)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
        .onHover { hovered = $0 }
        .accessibilityLabel("\(style.name). \(style.description)")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// The options for the style on screen, and only the ones that style really has.
struct Customiser: View {
    @EnvironmentObject private var player: LyricPlayer
    /// The tour gives this its own heading.
    var showsHeading = true

    private var style: SceneStyle { player.scene }
    private var offer: StyleOptions { player.scene.options }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if showsHeading {
                VStack(alignment: .leading, spacing: 5) {
                    Text(style.name).font(.system(size: 22, weight: .bold)).tracking(-0.2)
                    Text("Changes are saved for \(style.name) only. Every style keeps its own look.")
                        .font(.system(size: 12)).foregroundStyle(Chrome.secondary)
                        .lineSpacing(2).fixedSize(horizontal: false, vertical: true)
                }
                .padding(.bottom, 14)
            }

            OptionSection(title: "Colour") { colour }
            OptionSection(title: "Lettering") { lettering }
            if !offer.motion.isEmpty || !offer.lighting.isEmpty {
                OptionSection(title: offer.motion.isEmpty ? "Lighting" : "Motion") { motion }
            }

            Button { player.resetLook() } label: {
                Text("Reset \(style.name) to Its Original Look")
                    .font(.system(size: 12.5, weight: .medium))
                    .frame(maxWidth: .infinity).frame(height: 32)
                    .background(Chrome.fill, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                    .contentShape(Rectangle())
            }
            .buttonStyle(PressableStyle())
            .disabled(player.lookIsOriginal)
            .opacity(player.lookIsOriginal ? 0.4 : 1)
            .padding(.top, 20)
        }
    }

    // MARK: Colour

    @ViewBuilder private var colour: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 4), spacing: 10) {
            ForEach(offer.palettes) { palette in
                Button { player.setPalette(palette) } label: {
                    PaletteSwatch(palette: palette, coverColours: style.usesArtwork && palette == .album)
                        .frame(height: 38)
                        .padding(3)
                        .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous)
                            .stroke(Color.white.opacity(player.palette == palette ? 1 : 0), lineWidth: 2))
                        .contentShape(Rectangle())
                }
                .buttonStyle(PressableStyle())
                .help(name(of: palette))
                .accessibilityLabel(name(of: palette))
                .accessibilityAddTraits(player.palette == palette ? .isSelected : [])
            }
        }
        Caption(title: name(of: player.palette),
                detail: player.palette == .album ? style.originalPaletteDescription : player.palette.description)
        if offer.background {
            Segments(items: StudioBackground.allCases.map { ($0, $0.name) }, selection: setting(\.background), label: "Backdrop")
            if player.studioSettings.background == .artwork {
                LabelledSlider(title: player.palette == .album ? "Cover colour" : "Colour blend",
                               value: setting(\.colourStrength), range: 0...1)
            }
        }
    }

    private func name(of palette: StudioPalette) -> String {
        palette == .album ? style.originalPaletteName : palette.name
    }

    // MARK: Lettering

    @ViewBuilder private var lettering: some View {
        if offer.fonts.isEmpty {
            Text(offer.letteringNote)
                .font(.system(size: 12.5)).foregroundStyle(Chrome.secondary)
                .fixedSize(horizontal: false, vertical: true)
        } else {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 4), spacing: 10) {
                ForEach(offer.fonts) { face in
                    Button { player.setTypography(face) } label: {
                        Text(face == .condensed ? "AA" : "Aa")
                            .font(face.font(size: face == .script ? 23 : 20))
                            .frame(maxWidth: .infinity).frame(height: 38)
                            .background(player.typography == face ? Chrome.fillSelected : Chrome.fill,
                                        in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .padding(3)
                            .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous)
                                .stroke(Color.white.opacity(player.typography == face ? 1 : 0), lineWidth: 2))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(PressableStyle())
                    .help(face.name)
                    .accessibilityLabel(face.name)
                    .accessibilityAddTraits(player.typography == face ? .isSelected : [])
                }
            }
            Caption(title: player.typography.name, detail: player.typography.description)
        }
        if offer.size {
            LabelledSlider(title: "Size", value: setting(\.textScale), range: 0.8...1.2)
        }
        if offer.spacing {
            Segments(items: StudioLetterSpacing.allCases.map { ($0, $0.name) }, selection: setting(\.letterSpacing), label: "Letter spacing")
        }
        if offer.uppercase {
            Toggle(isOn: Binding(get: { player.studioSettings.letterCase == .uppercase },
                                 set: { player.tune(\.letterCase, $0 ? .uppercase : .original) })) {
                Text("All capitals").font(.system(size: 12.5, weight: .medium))
            }
            .toggleStyle(.switch).controlSize(.small)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        if offer.highlight {
            VStack(alignment: .leading, spacing: 8) {
                Text("The word being sung").font(.system(size: 12.5, weight: .medium))
                Segments(items: StudioWordHighlight.allCases.map { ($0, $0.shortName) }, selection: setting(\.wordHighlight), label: "Sung word")
                    .disabled(!player.presentationSupportsWordTiming)
                    .opacity(player.presentationSupportsWordTiming ? 1 : 0.45)
                if !player.presentationSupportsWordTiming {
                    Text("This song's lyrics are timed line by line, so single words are not picked out.")
                        .font(.system(size: 11.5)).foregroundStyle(Chrome.tertiary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    // MARK: Motion

    @ViewBuilder private var motion: some View {
        if !offer.motion.isEmpty {
            Segments(items: offer.motion.map { ($0, offer.motion.count == 2 && $0 == .full ? "Moving" : $0.name) },
                     selection: setting(\.motion), label: "Motion")
            Text("The lyrics stay in time with the song at every setting.")
                .font(.system(size: 11.5)).foregroundStyle(Chrome.tertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
        if !offer.lighting.isEmpty {
            HStack {
                Text("Lighting").font(.system(size: 12.5, weight: .medium))
                Spacer()
                Picker("Lighting", selection: Binding(get: { player.atmosphere }, set: { player.setAtmosphere($0) })) {
                    ForEach(offer.lighting) { mood in Text(mood.name).tag(mood) }
                }
                .labelsHidden().controlSize(.small).fixedSize()
            }
            Text(player.atmosphere.description)
                .font(.system(size: 11.5)).foregroundStyle(Chrome.tertiary)
                .fixedSize(horizontal: false, vertical: true)
            LabelledSlider(title: "Intensity", value: setting(\.atmosphereStrength), range: 0...1)
        }
    }

    private func setting<Value>(_ keyPath: WritableKeyPath<StudioSettings, Value>) -> Binding<Value> {
        Binding(get: { player.studioSettings[keyPath: keyPath] }, set: { player.tune(keyPath, $0) })
    }
}

private extension StudioWordHighlight {
    var shortName: String { self == .sweep ? "Sweep" : name }
}

// MARK: - Sidebar parts

private struct OptionSection<Content: View>: View {
    let title: String
    @ViewBuilder let content: () -> Content
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title.uppercased())
                .font(.system(size: 10.5, weight: .semibold)).tracking(0.9)
                .foregroundStyle(Chrome.tertiary)
            content()
        }
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .top) { Rectangle().fill(Chrome.hairline).frame(height: 1) }
    }
}

private struct Caption: View {
    let title: String
    let detail: String
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.system(size: 13, weight: .semibold))
            Text(detail).font(.system(size: 12)).foregroundStyle(Chrome.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct LabelledSlider: View {
    let title: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    var body: some View {
        VStack(spacing: 4) {
            HStack {
                Text(title).font(.system(size: 12.5, weight: .medium))
                Spacer()
                Text("\(Int((value * 100).rounded()))%")
                    .font(.system(size: 11.5, weight: .medium)).monospacedDigit()
                    .foregroundStyle(Chrome.secondary)
            }
            Slider(value: $value, in: range, step: 0.05)
                .controlSize(.small)
                .accessibilityLabel(title)
        }
    }
}

/// A segmented choice drawn to match the sidebar. One is always selected.
private struct Segments<Item: Hashable>: View {
    let items: [(Item, String)]
    @Binding var selection: Item
    let label: String

    var body: some View {
        HStack(spacing: 2) {
            ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                Button { selection = item.0 } label: {
                    Text(item.1)
                        .font(.system(size: 12.5, weight: selection == item.0 ? .semibold : .medium))
                        .foregroundStyle(selection == item.0 ? Chrome.text : Chrome.secondary)
                        .lineLimit(1).minimumScaleFactor(0.85)
                        .frame(maxWidth: .infinity).frame(height: 26)
                        .background(selection == item.0 ? Chrome.fillSelected : .clear, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(item.1), \(label)")
                .accessibilityAddTraits(selection == item.0 ? .isSelected : [])
            }
        }
        .padding(2)
        .background(Chrome.fill, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
    }
}

/// A colour theme at a glance: its accent over the room it sits in.
private struct PaletteSwatch: View {
    let palette: StudioPalette
    let coverColours: Bool
    var body: some View {
        ZStack {
            if coverColours {
                DemoCover()
            } else {
                palette.shadow
                LinearGradient(stops: [.init(color: palette.accent, location: 0), .init(color: palette.accent, location: 0.5),
                                       .init(color: .clear, location: 0.5)],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(Color.white.opacity(0.12), lineWidth: 1))
    }
}

// MARK: - Thumbnails

/// A real frame from each style's own renderer, drawn once per look and kept as a picture, so the
/// gallery costs nothing while the song plays.
@MainActor final class StyleThumbnails: ObservableObject {
    @Published private var images: [SceneStyle: NSImage] = [:]
    private var drawn: [SceneStyle: StyleLook] = [:]
    private var pending: [SceneStyle: Task<Void, Never>] = [:]
    /// The drawing before this one. Each thumbnail is a full render on the main thread; two dozen in a
    /// row stalled the window just as the gallery was arriving, so they queue and leave gaps.
    private var lastDrawing: Task<Void, Never>?

    func image(for style: SceneStyle, look: StyleLook) -> NSImage? {
        if drawn[style] != look, pending[style] == nil || drawn[style] == nil {
            schedule(style, look)
        } else if drawn[style] != look {
            schedule(style, look)
        }
        return images[style]
    }

    private func schedule(_ style: SceneStyle, _ look: StyleLook) {
        pending[style]?.cancel()
        let first = images[style] == nil
        let before = lastDrawing
        let drawing = Task { @MainActor [weak self] in
            await before?.value
            // A slider sends many looks in a row; draw the one it settles on. A first drawing only waits
            // long enough for the window to draw a frame or two of its own.
            try? await Task.sleep(for: .milliseconds(first ? 40 : 220))
            guard !Task.isCancelled, let self else { return }
            let image = Self.render(style, look)
            self.drawn[style] = look
            self.pending[style] = nil
            if let image { self.images[style] = image }
        }
        pending[style] = drawing
        lastDrawing = drawing
    }

    static func render(_ style: SceneStyle, _ look: StyleLook) -> NSImage? {
        let visual = style == .visual
        // The styles that show one phrase at a time are pictured with a phrase fully arrived, not just begun.
        let phrased = [.collage, .poster, .refrain, .interface, .groove, .gather, .scrawl, .warp].contains(style)
        let view = LyricSceneRenderer(style: style, palette: look.palette, atmosphere: look.atmosphere,
            previous: "the room is listening", current: visual ? "the moon is listening" : "keep your heart open",
            next: "we found each other", activeWord: visual ? 1 : 2, wordPosition: visual ? 1.45 : (phrased ? 2.92 : 2.2), phase: 2,
            typography: look.typography, density: .balanced, typeScale: 1,
            trackTitle: "", trackArtist: "", trackProgress: 0.4, trackIsPlaying: false,
            trackAlbum: "", trackArtworkURL: nil, isLarge: false, backdropPulse: 0.6,
            playbackID: "thumbnail-\(style.rawValue)", trackPosition: visual ? 1.45 : (phrased ? 2.92 : (style == .ship ? 2.7 : 3.2)),
            wordBoundaries: [0, 1, 2, 3, 4], frameDate: Date(timeIntervalSince1970: 100), settings: look.settings,
            afterglowLines: style == .mercury ? [
                AfterglowLine(ordinal: 0, text: "let it glow", boundaries: [0, 0.7, 1.4, 2.1]),
                AfterglowLine(ordinal: 1, text: "stay a little longer", boundaries: [2.1, 3.1, 4.1, 5.1, 6.1])
            ] : nil)
            .frame(width: 480, height: 270)
        let renderer = ImageRenderer(content: view)
        renderer.scale = 1
        return renderer.cgImage.map { NSImage(cgImage: $0, size: NSSize(width: 480, height: 270)) }
    }
}
