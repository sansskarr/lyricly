import SwiftUI
import AppKit

@main
struct LyriclyApp: App {
    @StateObject private var player = LyricPlayer()
    @AppStorage("sidebarVisible") private var sidebarVisible = true
    @AppStorage("sidebarTab") private var sidebarTab = SidebarTab.styles.rawValue
    @AppStorage("tourStep") private var tourStep = -1

    init() { AppSnapshot.scheduleIfRequested() }

    var body: some Scene {
        WindowGroup {
            StudioWindow()
                .environmentObject(player)
                .frame(minWidth: 900, minHeight: 580)
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1_320, height: 820)
        .commands {
            // One window, one player: a second window would only show the same thing.
            CommandGroup(replacing: .newItem) {}
            CommandGroup(before: .toolbar) {
                Button(sidebarVisible ? "Hide Sidebar" : "Show Sidebar") { sidebarVisible.toggle() }
                    .keyboardShortcut("s", modifiers: [.command, .control])
                Button("Styles") { sidebarVisible = true; sidebarTab = SidebarTab.styles.rawValue }
                    .keyboardShortcut("1", modifiers: .command)
                Button("Customise") { sidebarVisible = true; sidebarTab = SidebarTab.customise.rawValue }
                    .keyboardShortcut("2", modifiers: .command)
                Divider()
                Button("Next Style") { player.stepStyle(by: 1) }
                    .keyboardShortcut("]", modifiers: .command)
                Button("Previous Style") { player.stepStyle(by: -1) }
                    .keyboardShortcut("[", modifiers: .command)
                Divider()
                Button("Full Screen Live View") { CreatorStageController.shared.open(player: player) }
                    .keyboardShortcut("f", modifiers: [.command, .shift])
                Divider()
            }
            CommandGroup(replacing: .help) {
                Button("Welcome Tour") { tourStep = TourStep.welcome.rawValue }
            }
            CommandMenu("Playback") {
                Button(player.isPlaying ? "Pause Demo Song" : "Play Demo Song") { player.toggle() }
                    .keyboardShortcut(.space, modifiers: [])
                    .disabled(player.spotifyIsConnected)
                Divider()
                ForEach(MusicService.allCases) { service in
                    Button(player.spotifyLinked && player.service == service ? "Disconnect \(service.name)" : "Follow \(service.name)") { player.toggle(service) }
                }
                Button("Look for Lyrics Again") { player.retryLyricsLookup() }
                    .disabled(!player.spotifyIsConnected || player.lyricsLookupInProgress)
                Button("Open Lyrics Folder") { player.openLyricsFolder() }
                Divider()
                Button("Lyrics Later") { player.nudgeLyrics(by: 0.05, everySong: false) }
                    .keyboardShortcut(".", modifiers: [.command, .option])
                    .disabled(!player.spotifyIsConnected || !player.lyricsAvailable)
                Button("Lyrics Earlier") { player.nudgeLyrics(by: -0.05, everySong: false) }
                    .keyboardShortcut(",", modifiers: [.command, .option])
                    .disabled(!player.spotifyIsConnected || !player.lyricsAvailable)
            }
        }
    }
}


/// Borderless AppKit buttons normally consume the first click only to activate
/// an inactive app. Lyricly is commonly opened immediately after using Spotify,
/// so the primary actions must respond to that very first click.
private final class ImmediateActionButton: NSButton {
    var directAction: (() -> Void)?
    var restingBackground: NSColor?
    private var feedbackTracking: NSTrackingArea?

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let feedbackTracking { removeTrackingArea(feedbackTracking) }
        let tracking = NSTrackingArea(rect: bounds, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self)
        addTrackingArea(tracking)
        feedbackTracking = tracking
    }

    override func mouseEntered(with event: NSEvent) {
        guard isEnabled, let restingBackground else { return }
        layer?.backgroundColor = restingBackground.blended(withFraction: 0.10, of: NSColor.white)?.cgColor
    }

    override func mouseExited(with event: NSEvent) {
        if let restingBackground { layer?.backgroundColor = restingBackground.cgColor }
    }

    convenience init(title: String) {
        self.init(title: title, target: nil, action: nil)
        target = self
        action = #selector(invokeDirectAction)
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {
        guard let directAction else {
            super.mouseDown(with: event)
            return
        }
        directAction()
    }

    @objc private func invokeDirectAction() {
        directAction?()
    }
}

/// Development aid: `--snapshot <png>` writes the window's own drawing and quits. No screen capture is involved.
enum AppSnapshot {
    @MainActor static func scheduleIfRequested() {
        let arguments = CommandLine.arguments
        guard let index = arguments.firstIndex(of: "--snapshot"), index + 1 < arguments.count else { return }
        let path = arguments[index + 1]
        if let sizeIndex = arguments.firstIndex(of: "--size"), sizeIndex + 1 < arguments.count {
            let parts = arguments[sizeIndex + 1].split(separator: "x").compactMap { Double($0) }
            if parts.count == 2 {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                    NSApp.windows.first(where: { $0.isVisible })?.setContentSize(NSSize(width: parts[0], height: parts[1]))
                }
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.5) {
            guard let window = NSApp.windows.first(where: { $0.isVisible && $0.contentView != nil }),
                  let view = window.contentView, let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { exit(2) }
            view.cacheDisplay(in: view.bounds, to: bitmap)
            try? bitmap.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path))
            exit(0)
        }
    }
}

struct PlaybackPreview: View {
    @EnvironmentObject private var player: LyricPlayer
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let style: SceneStyle
    let isLarge: Bool
    var showsTrackIdentity = true
    /// False while the window is covered, minimised or on another Space: nobody can see the picture,
    /// so it is not drawn. The song clock and the screen saver hand-off carry on regardless.
    @State private var onScreen = true
    @State private var lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled

    /// Sixty frames a second, or thirty in Low Power Mode.
    ///
    /// Measured on the demo song (28 November 2026): a frozen picture costs 3% of a core; a moving one
    /// costs about 35% at sixty frames a second, 30% at thirty, 22% at fifteen and 17% at five. The cost
    /// barely follows the frame rate because each update keeps SwiftUI's drawing pipeline running for
    /// several display refreshes afterwards. So a lower rate buys little and costs smoothness, and it is
    /// used only where the system asks every app to do less.
    private var frameInterval: Double {
        // Measurement aid: `-frameRateOverride 10` on the command line.
        let forced = UserDefaults.standard.double(forKey: "frameRateOverride")
        if forced > 0 { return 1 / forced }
        return lowPower ? 1.0 / 30.0 : 1.0 / 60.0
    }

    var body: some View {
        // Measurement aid: `--draw-always yes` keeps drawing while covered, so two builds can be compared
        // on a Mac that is in use.
        let paused = !player.isPlaying || (!onScreen && !FrameMeter.drawsAlways)
        Group {
            if paused || frameInterval < 1.0 / 45.0 {
                // Full rate, in step with the display.
                TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: paused)) { timeline in frame(at: timeline.date) }
            } else {
                // The animation timeline keeps the drawing pipeline awake at the display's rate even when
                // asked for fewer frames; a plain clock does a little better.
                TimelineView(.periodic(from: .now, by: frameInterval)) { timeline in frame(at: timeline.date) }
            }
        }
        .clipped()
        .background(WindowVisibility(isVisible: $onScreen))
        .onReceive(NotificationCenter.default.publisher(for: .NSProcessInfoPowerStateDidChange)) { _ in
            lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
        }
    }

    @ViewBuilder private func frame(at date: Date) -> some View {
        let _ = FrameMeter.tick()
            let pulse = reduceMotion ? 0.7 : (sin(date.timeIntervalSinceReferenceDate * 2.1) + 1) / 2
            LyricSceneRenderer(
                style: style,
                palette: player.palette,
                atmosphere: player.atmosphere,
                previous: player.presentationPreviousLine,
                current: player.presentationCurrentLine,
                next: player.presentationNextLine,
                activeWord: player.presentationActiveWordIndex,
                wordPosition: player.presentationWordPosition,
                phase: reduceMotion ? 0 : date.timeIntervalSinceReferenceDate * player.atmosphere.motionRate,
                typography: player.typography,
                density: .balanced,
                typeScale: 1,
                trackTitle: player.trackTitle,
                trackArtist: player.artist,
                trackProgress: player.playbackProgress,
                trackIsPlaying: player.isPlaying,
                trackAlbum: player.album,
                trackArtworkURL: player.artworkURL,
                isLarge: isLarge,
                backdropPulse: pulse,
                visualFamily: player.visualFamily,
                playbackID: player.presentationID,
                visualTags: player.visualTags,
                isAmbient: player.presentationIsAmbient,
                nextLyricTimestamp: player.presentationNextLyricTime,
                trackPosition: player.presentationPlaybackPosition,
                wordBoundaries: player.presentationWordBoundaries,
                frameDate: date,
                settings: player.studioSettings,
                afterglowLines: player.presentationAfterglowLines,
                holdsFinalLyric: player.presentationHoldsFinalLyric,
                supportsWordTiming: player.presentationSupportsWordTiming,
                showsTrackIdentity: showsTrackIdentity
            )
            .clipShape(RoundedRectangle(cornerRadius: isLarge ? 0 : 12, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: isLarge ? 0 : 12).stroke(.white.opacity(isLarge ? 0 : 0.15)))
    }
}

/// Measurement aid: with `--frame-log <file>`, writes how many frames were drawn in each two seconds.
/// Costs one comparison per frame otherwise.
/// Review aid: `--clock-log <file>` records how far each reading of Spotify moved the song clock.
@MainActor enum ClockLog {
    private static let file: URL? = {
        let arguments = CommandLine.arguments
        guard let index = arguments.firstIndex(of: "--clock-log"), index + 1 < arguments.count else { return nil }
        return URL(fileURLWithPath: arguments[index + 1])
    }()

    static func note(_ correction: Double, steady: Bool) {
        guard let file else { return }
        let line = String(format: "%+.4f\t%@\n", correction, steady ? "steady" : "change")
        if let handle = try? FileHandle(forWritingTo: file) {
            handle.seekToEndOfFile(); handle.write(Data(line.utf8)); try? handle.close()
        } else { try? Data(line.utf8).write(to: file) }
    }
}

@MainActor enum FrameMeter {
    private static let file: URL? = {
        let arguments = CommandLine.arguments
        guard let index = arguments.firstIndex(of: "--frame-log"), index + 1 < arguments.count else { return nil }
        return URL(fileURLWithPath: arguments[index + 1])
    }()
    private static var frames = 0
    private static var since = Date()
    static let drawsAlways = CommandLine.arguments.contains("--draw-always")

    static func tick() {
        guard let file else { return }
        frames += 1
        let elapsed = Date().timeIntervalSince(since)
        guard elapsed >= 2 else { return }
        let line = String(format: "%.1f\n", Double(frames) / elapsed)
        if let handle = try? FileHandle(forWritingTo: file) {
            handle.seekToEndOfFile(); handle.write(Data(line.utf8)); try? handle.close()
        } else { try? Data(line.utf8).write(to: file) }
        frames = 0; since = Date()
    }
}

/// Reports whether the window holding a view can be seen at all.
private struct WindowVisibility: NSViewRepresentable {
    @Binding var isVisible: Bool

    func makeNSView(context: Context) -> Probe {
        let probe = Probe()
        probe.report = { visible in
            if isVisible != visible { isVisible = visible }
        }
        return probe
    }

    func updateNSView(_ view: Probe, context: Context) {}

    final class Probe: NSView {
        var report: ((Bool) -> Void)?
        private var observer: NSObjectProtocol?

        // The observer is removed whenever the view leaves a window, which always happens before it is freed.
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            if let observer { NotificationCenter.default.removeObserver(observer) }
            observer = nil
            guard let window else { return }
            observer = NotificationCenter.default.addObserver(forName: NSWindow.didChangeOcclusionStateNotification,
                                                              object: window, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.publish() }
            }
            publish()
        }

        private func publish() {
            guard let window else { return }
            let visible = window.occlusionState.contains(.visible)
            DispatchQueue.main.async { [weak self] in self?.report?(visible) }
        }

    }
}

private struct CreatorStageWindow: View {
    @ObservedObject var player: LyricPlayer

    var body: some View {
        PerformanceStage(showsCornerButton: true)
            .environmentObject(player)
            .ignoresSafeArea()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black)
        .ignoresSafeArea()
    }
}

@MainActor
final class CreatorStageController: NSObject, NSWindowDelegate {
    static let shared = CreatorStageController()

    private var windowController: NSWindowController?
    private var keyMonitor: Any?
    private weak var studioWindow: NSWindow?
    private var closingAfterFullscreen = false

    func open(player: LyricPlayer) {
        if let window = windowController?.window {
            // Reuse the observed player and existing stage instead of racing
            // a fullscreen-space teardown against another presentation.
            window.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
        } else {
            present(player: player)
        }
    }

    private func present(player: LyricPlayer) {
        studioWindow = NSApp.windows.first { $0.title == "Lyricly" }
        closingAfterFullscreen = false
        let initialFrame = NSRect(x: 0, y: 0, width: 1_440, height: 900)
        // Full screen opens where the listener is looking: on the display the Lyricly window is on. It used
        // to go to a second display whenever there was one, which left people who clicked it on a laptop
        // watching nothing happen.
        let targetScreen = studioWindow?.screen ?? NSApp.keyWindow?.screen ?? NSScreen.main
        let targetFrame = targetScreen?.visibleFrame ?? initialFrame
        let window = NSWindow(
            contentRect: targetFrame,
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.title = "Lyricly Live View"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.standardWindowButton(.closeButton)?.isHidden = true
        window.standardWindowButton(.miniaturizeButton)?.isHidden = true
        window.standardWindowButton(.zoomButton)?.isHidden = true
        window.backgroundColor = .black
        window.collectionBehavior = [.fullScreenPrimary]
        window.level = .normal
        window.hidesOnDeactivate = false
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.contentView = makeContentView(player: player)
        window.setFrame(targetFrame, display: true)

        let controller = NSWindowController(window: window)
        windowController = controller
        controller.showWindow(nil)
        window.orderFrontRegardless()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        installKeyMonitor(for: window)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) { [weak window] in
            guard let window, window.isVisible, !window.styleMask.contains(.fullScreen) else { return }
            window.toggleFullScreen(nil)
        }
    }

    func close() {
        removeKeyMonitor()
        guard let window = windowController?.window else { restoreStudio(); return }
        guard !closingAfterFullscreen else { return }
        if window.styleMask.contains(.fullScreen) {
            // Wait for macOS to leave the fullscreen Space before closing it.
            closingAfterFullscreen = true
            window.toggleFullScreen(nil)
        } else { window.close() }
    }

    func windowDidExitFullScreen(_ notification: Notification) {
        guard closingAfterFullscreen,
              let window = notification.object as? NSWindow,
              window === windowController?.window else { return }
        window.close()
    }

    private func restoreStudio() {
        let studio = studioWindow ?? NSApp.windows.first { $0.title == "Lyricly" }
        if studio?.isMiniaturized == true { studio?.deminiaturize(nil) }
        studio?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    private func makeContentView(player: LyricPlayer) -> NSView {
        let container = NSView()
        container.wantsLayer = true
        container.layer?.backgroundColor = NSColor.black.cgColor

        let host = NSHostingView(rootView: CreatorStageWindow(player: player))
        host.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(host)

        let exitButton = ImmediateActionButton(title: "Exit Live View", target: self, action: #selector(exitLiveView))
        exitButton.translatesAutoresizingMaskIntoConstraints = false
        exitButton.isBordered = false
        exitButton.font = .systemFont(ofSize: 13, weight: .semibold)
        exitButton.contentTintColor = .white
        exitButton.wantsLayer = true
        exitButton.layer?.backgroundColor = NSColor.black.withAlphaComponent(0.68).cgColor
        exitButton.layer?.cornerRadius = 19
        exitButton.layer?.borderWidth = 1
        exitButton.layer?.borderColor = NSColor.white.withAlphaComponent(0.20).cgColor
        exitButton.layer?.zPosition = 10_000
        exitButton.toolTip = "Close Live View (Escape or Shift-Command-W)"
        container.addSubview(exitButton, positioned: .above, relativeTo: host)

        NSLayoutConstraint.activate([
            host.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            host.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            host.topAnchor.constraint(equalTo: container.topAnchor),
            host.bottomAnchor.constraint(equalTo: container.bottomAnchor),
            exitButton.topAnchor.constraint(equalTo: container.topAnchor, constant: 24),
            exitButton.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -24),
            exitButton.widthAnchor.constraint(equalToConstant: 126),
            exitButton.heightAnchor.constraint(equalToConstant: 38)
        ])
        return container
    }

    private func installKeyMonitor(for window: NSWindow) {
        removeKeyMonitor()
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self, weak window] event in
            guard let self, let window, window.isKeyWindow else { return event }
            let closesWithEscape = event.keyCode == 53
            let closesWithShortcut = event.charactersIgnoringModifiers?.lowercased() == "w"
                && event.modifierFlags.intersection(.deviceIndependentFlagsMask) == [.command, .shift]
            guard closesWithEscape || closesWithShortcut else { return event }
            self.close()
            return nil
        }
    }

    private func removeKeyMonitor() {
        if let keyMonitor {
            NSEvent.removeMonitor(keyMonitor)
            self.keyMonitor = nil
        }
    }

    @objc private func exitLiveView() {
        close()
    }

    func windowWillClose(_ notification: Notification) {
        guard let closingWindow = notification.object as? NSWindow,
              closingWindow === windowController?.window else { return }
        removeKeyMonitor()
        windowController = nil
        closingAfterFullscreen = false
        DispatchQueue.main.async { [weak self] in self?.restoreStudio() }
    }
}

@MainActor
enum ScreenSaverSettingsController {
    static func open() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.Wallpaper-Settings.extension") else { return }
        NSWorkspace.shared.open(url)
    }
}

@MainActor
final class LyricPlayer: ObservableObject {
    @Published var isPlaying = true {
        didSet { updatePlaybackActivity() }
    }
    @Published var scene: SceneStyle = .visual {
        didSet {
            guard scene != oldValue else { return }
            if !previewingScene { UserDefaults.standard.set(scene.rawValue, forKey: "studioScene") }
            applyLook()
            persistSnapshot()
        }
    }
    private var previewingScene = false

    /// Shows a style without making it the listener's saved choice. The tour's styles change by
    /// themselves until one is picked, and a style nobody picked must not survive quitting.
    func preview(_ style: SceneStyle) {
        previewingScene = true
        scene = style
        previewingScene = false
    }
    /// The look on screen: the current style's own. Changing style swaps all of these together.
    @Published private(set) var palette: StudioPalette = .album
    @Published private(set) var typography: StudioTypography = .modern
    @Published private(set) var atmosphere: StudioAtmosphere = .soft
    @Published private(set) var studioSettings = StudioSettings()
    /// Every style's saved look, by style.
    @Published private(set) var looks: [String: StyleLook] = [:]
    /// The listener asked Lyricly to follow Spotify. Remembered between launches.
    @Published private(set) var spotifyLinked = false
    /// Which music app is followed: Spotify or Apple Music. Remembered between launches.
    @Published private(set) var service: MusicService = .spotify
    /// Why Spotify could not be read on the last attempt; nil when the last attempt worked.
    @Published private(set) var spotifyProblem: SpotifyPlaybackError?
    @Published private(set) var visualFamily: VisualFamily
    @Published private(set) var visualTags = ""
    @Published private(set) var spotifyIsConnected = false
    @Published private(set) var spotifyStatus = "Connect your music to bring your\nown soundtrack into the room."
    @Published private(set) var trackTitle = "CLOSER THAN YESTERDAY"
    @Published private(set) var artist = "Midnight Radio"
    @Published private(set) var album = "Lyricly demo session"
    @Published private(set) var artworkURL: URL?
    @Published private(set) var lyricsStatus = "Demo lyrics are animating."
    @Published private(set) var lyricsAvailable = true
    @Published private(set) var lyricsLookupInProgress = false
    /// What the search for this song's lyrics came to, for the window to explain.
    enum LyricsState: Equatable { case demo, finding, word, line, own, instrumental, untimed, missing, unreachable }
    @Published private(set) var lyricsState = LyricsState.demo
    @Published private(set) var everySongDelay: TimeInterval = UserDefaults.standard.double(forKey: "lyricDelay")
    @Published private(set) var thisSongDelay: TimeInterval = 0
    private var songDelays = (UserDefaults.standard.dictionary(forKey: "lyricDelays") as? [String: Double]) ?? [:]
    private let demoLines = [
        "the moon is listening", "keep your heart open", "the sun is rising",
        "under the northern lights", "the piano sings softly",
        "night turns to rain outside my home", "we found each other",
        "you are miles away", "just let me go",
        "the city lights are calling", "a butterfly against the wind",
        "letters from another life", "we dance until the stars return",
        "तेरे बिना अधूरा हूँ", "बारिश में रात का सफर",
        "we could start again", "stay here a little longer",
        "a candle against the dark", "a promise worth keeping",
        "the garden wakes at sunrise", "we cross this bridge together",
        "तेरा इंतज़ार है", "nothing else matters to me",
        "君と夜を歩く", "oh oh oh", "there is courage in us",
        "piece by piece we heal", "a feather drifts", "we never give up",
        "the wolf rests", "home is with you", "we are family",
        "our footprints in the sand", "the stars and the black hole",
        "the castle beyond the cliff", "the violin and the radio",
        "the train arrives", "with a locket full of hope",
        "दिल की धड़कन सुनो", "नया सवेरा"
    ]
    private var demoElapsed: TimeInterval = 0
    private var demoAnchor = Date()
    private var demoTime: TimeInterval { demoElapsed + (isPlaying ? Date().timeIntervalSince(demoAnchor) : 0) }
    private var index = 3
    private var timer: Timer?
    private var spotifyTimer: Timer?
    private var presentationTimer: Timer?
    private var lastLiveKey = ""
    private var lastLivePublish = Date.distantPast
    private var playbackActivity: NSObjectProtocol?
    private var spotifyConnectionTask: Task<Void, Never>?
    private var spotifySessionID = UUID()
    private var spotifyRefreshInFlight = false
    /// Readings of the music app that have failed in a row.
    private var failedReadings = 0
    @Published private(set) var spotifyIsConnecting = false
    private let spotify = SpotifyPlaybackProvider()
    /// A cover found for an Apple Music song, which arrives after the song does, and the search for it.
    private var foundCover: URL?
    private var coverTask: Task<Void, Never>?
    private let lyrics = SyncedLyricsProvider()
    private var lyricLines: [TimedLyricLine] = []
    private var lyricTimingPrecision: LyricTimingPrecision = .line
    private var playbackPosition: TimeInterval = 0
    private var trackDuration: TimeInterval = 0
    private var playbackAnchorDate = Date()
    /// What the latest reading of Spotify corrected the clock by, and when: eased in, never jumped.
    private var clockSlew: TimeInterval = 0
    private var clockSlewDate = Date.distantPast
    private var lyricsTask: Task<Void, Never>?
    private var lyricRequestID = UUID()
    private var lastSpotifyTrack: SpotifyTrack?
    private var playbackRevision = 0
    private var visualTagTask: Task<Void, Never>?
    private var visualTagRequestKey = ""
    private var visualTagsCache: [String: String] = [:]

    init() {
        let defaults = UserDefaults.standard
        visualFamily = VisualFamily(rawValue: defaults.string(forKey: "visualFamily") ?? "") ?? .liquid
        let arguments = CommandLine.arguments
        let requested = arguments.firstIndex(of: "--style").flatMap { $0 + 1 < arguments.count ? SceneStyle(rawValue: arguments[$0 + 1]) : nil }
        scene = requested ?? SceneStyle(rawValue: defaults.string(forKey: "studioScene") ?? defaults.string(forKey: "selectedScene") ?? "") ?? .visual
        if let saved = defaults.data(forKey: "styleLooks").flatMap({ try? JSONDecoder().decode([String: StyleLook].self, from: $0) }) {
            looks = saved
        } else {
            // First launch of per-style looks: what the listener had chosen stays with the style they chose it for.
            var settings = defaults.data(forKey: "studioSettings").flatMap { try? JSONDecoder().decode(StudioSettings.self, from: $0) } ?? StudioSettings()
            var mood = StudioAtmosphere(rawValue: defaults.string(forKey: "studioAtmosphere") ?? "") ?? .soft
            if mood == .still, scene != .fisheye { mood = .soft; settings.motion = .still }
            looks[scene.rawValue] = StyleLook(
                palette: StudioPalette(rawValue: defaults.string(forKey: "studioPalette") ?? "") ?? .album,
                typography: StudioTypography(rawValue: defaults.string(forKey: "studioTypography") ?? "") ?? .modern,
                atmosphere: mood, settings: settings).fitted(to: scene)
        }
        applyLook()
        // Review aids: `--palette amber`, `--motion still` show a look without saving it.
        if let index = arguments.firstIndex(of: "--palette"), index + 1 < arguments.count, let asked = StudioPalette(rawValue: arguments[index + 1]) { palette = asked }
        if let index = arguments.firstIndex(of: "--motion"), index + 1 < arguments.count, let asked = StudioMotion(rawValue: arguments[index + 1]) { studioSettings.motion = asked }
        scheduleTimer()
        startPresentationClock()
        persistSnapshot()
        // Pick up where the listener left off. Snapshot runs are for review and must stay on the demo.
        // Someone who connected under the earlier window, which forgot the connection at every launch, is
        // treated as still connected: that is what they asked for.
        service = MusicService(rawValue: defaults.string(forKey: "musicService") ?? "") ?? .spotify
        let linked = defaults.object(forKey: "spotifyLinked") == nil
            ? defaults.bool(forKey: "spotifyDisclosureAccepted") : defaults.bool(forKey: "spotifyLinked")
        // Measurement aid: the demo song held on its first frame, so nothing on screen changes.
        if arguments.contains("--paused") { isPlaying = false }
        // Review aid: a cover for the demo song, as a web address or a file path.
        if let index = arguments.firstIndex(of: "--cover"), index + 1 < arguments.count {
            artworkURL = arguments[index + 1].hasPrefix("http") ? URL(string: arguments[index + 1]) : URL(fileURLWithPath: arguments[index + 1])
        }
        // `--demo` holds the demo song for measurement runs, whatever is saved.
        if linked, !arguments.contains("--snapshot"), !arguments.contains("--demo") { connectSpotify() }
    }

    // MARK: Looks

    func look(for style: SceneStyle) -> StyleLook {
        (looks[style.rawValue] ?? StyleLook()).fitted(to: style)
    }

    private func applyLook() {
        let look = look(for: scene)
        palette = look.palette
        typography = look.typography
        atmosphere = look.atmosphere
        studioSettings = look.settings
    }

    private func commitLook() {
        looks[scene.rawValue] = StyleLook(palette: palette, typography: typography, atmosphere: atmosphere, settings: studioSettings)
        if let data = try? JSONEncoder().encode(looks) { UserDefaults.standard.set(data, forKey: "styleLooks") }
        persistSnapshot()
    }

    /// True when the current style looks exactly as it was designed.
    var lookIsOriginal: Bool { look(for: scene) == StyleLook().fitted(to: scene) }

    func resetLook() {
        looks[scene.rawValue] = StyleLook()
        applyLook()
        commitLook()
    }

    func stepStyle(by offset: Int) {
        let all = SceneStyle.allCases
        guard let index = all.firstIndex(of: scene) else { return }
        scene = all[(index + offset + all.count) % all.count]
    }

    func setPalette(_ value: StudioPalette) { palette = value; commitLook() }

    func setVisualFamily(_ value: VisualFamily) {
        visualFamily = value
        UserDefaults.standard.set(value.rawValue, forKey: "visualFamily")
        persistSnapshot()
    }

    func setTypography(_ value: StudioTypography) { typography = value; commitLook() }

    func setAtmosphere(_ value: StudioAtmosphere) { atmosphere = value; commitLook() }

    func tune<Value>(_ keyPath: WritableKeyPath<StudioSettings, Value>, _ value: Value) {
        studioSettings[keyPath: keyPath] = value
        studioSettings = studioSettings.normalized
        commitLook()
    }

    func toggle() {
        guard !spotifyIsConnected else { return }
        if isPlaying { demoElapsed = demoTime }
        else { demoAnchor = Date() }
        isPlaying.toggle()
        persistSnapshot()
    }

    /// One line of the lyric as the now-playing card lists it: how far it is from the one being sung.
    struct NowPlayingLine: Identifiable, Equatable { let id: Int; let text: String; let offset: Int }

    /// Two lines already sung, the one being sung, and three to come. Silences are left out.
    var nowPlayingLines: [NowPlayingLine] {
        guard !spotifyIsConnected || lyricsAvailable else { return [] }
        let texts = displayLines
        let sung = texts.indices.filter { !texts[$0].trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        guard !sung.isEmpty else { return [] }
        let here = sung.lastIndex { $0 <= activeLineIndex } ?? 0
        return (max(0, here - 2)...min(sung.count - 1, here + 3)).map { NowPlayingLine(id: sung[$0], text: texts[sung[$0]], offset: $0 - here) }
    }

    /// Play, pause and skip, from Lyricly's own controls. With Spotify these are passed to Spotify; the
    /// demo song steps a line at a time.
    func transport(_ command: SpotifyPlaybackProvider.Command) {
        guard spotifyIsConnected else {
            switch command {
            case .playPause: toggle()
            case .next: demoElapsed = (floor(demoTime / 5) + 1) * 5; demoAnchor = Date(); persistSnapshot()
            case .previous: demoElapsed = max(0, (floor(demoTime / 5) - 1) * 5); demoAnchor = Date(); persistSnapshot()
            }
            return
        }
        Task { [service] in await spotify.send(command, to: service) }
    }

    func toggleSpotifyConnection() {
        if spotifyLinked { disconnectSpotify() } else { connectSpotify() }
    }

    /// Follow this music app. Asking for the one already followed changes nothing; asking for the other
    /// lets go of the first.
    func connect(_ wanted: MusicService) {
        if spotifyLinked, wanted == service { return }
        if spotifyLinked { disconnectSpotify() }
        service = wanted
        UserDefaults.standard.set(wanted.rawValue, forKey: "musicService")
        connectSpotify()
    }

    /// The menu's switch for one music app: on follows it, off goes back to the demo song.
    func toggle(_ wanted: MusicService) {
        if spotifyLinked, wanted == service { disconnectSpotify() } else { connect(wanted) }
    }

    /// What is wrong with the music app, in words that name it.
    var problemDescription: String? { spotifyProblem?.description(for: service) }

    /// Start following Spotify, and keep following: if nothing is playing yet, the demo carries on
    /// until a song starts, and a song that starts later is picked up without another click.
    func connectSpotify() {
        UserDefaults.standard.set(true, forKey: "spotifyLinked")
        spotifyLinked = true
        let sessionID = UUID()
        spotifySessionID = sessionID
        spotifyIsConnecting = true
        spotifyProblem = nil
        spotifyStatus = "Connecting to \(service.name)…"
        spotifyConnectionTask?.cancel()
        spotifyConnectionTask = Task { @MainActor [weak self] in
            guard let self else { return }
            await self.refreshSpotify(sessionID: sessionID)
            guard self.spotifySessionID == sessionID else { return }
            self.startPresentationClock()
            self.startSpotifyPolling(sessionID: sessionID)
        }
    }

    /// The cover for an Apple Music song: the Music app's own picture if it has one, otherwise Apple's
    /// catalogue, asked by artist and title. Used only if the same song is still playing when it arrives.
    private func findCover(for track: SpotifyTrack) {
        coverTask = Task { @MainActor [weak self] in
            guard let self else { return }
            var cover = await self.spotify.localArtwork(title: track.title, artist: track.artist, album: track.album)
            if cover == nil, !Task.isCancelled {
                cover = await CoverLookup.find(title: track.title, artist: track.artist, album: track.album)
            }
            guard let cover, !Task.isCancelled, self.service == .appleMusic, self.spotifyIsConnected,
                  self.trackTitle == track.title, self.artist == track.artist else { return }
            self.foundCover = cover
            self.artworkURL = cover
            self.persistSnapshot()
        }
    }

    /// Where the music is coming from right now, in one word the window can act on.
    var sourceState: MusicSource {
        MusicSource.resolve(linked: spotifyLinked, connected: spotifyIsConnected, problem: spotifyProblem)
    }

    /// True when the current song's lyrics carry a time for each word.
    var lyricsAreWordTimed: Bool { lyricTimingPrecision == .word }

    var spotifyConnectionButtonTitle: String {
        if spotifyIsConnecting { return "Connecting…" }
        return spotifyIsConnected ? "Use demo scene" : "Connect \(service.name)"
    }

    /// Looks for this song's lyrics again, from the catalogue, forgetting what was found or not found before.
    /// A lyric file just added to the Lyrics folder is picked up here too.
    func retryLyricsLookup() {
        guard let track = lastSpotifyTrack, spotifyIsConnected, !lyricsLookupInProgress else { return }
        loadLyrics(for: track, fresh: true)
    }

    /// Opens the folder where a listener can put their own `Artist - Title.lrc` files.
    func openLyricsFolder() {
        let folder = LocalLyrics.folder
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        NSWorkspace.shared.open(folder)
    }

    /// The name a lyric file for the playing song should have.
    var lyricFileName: String { "\(LyricMatch.leadArtist(artist)) - \(LyricMatch.coreTitle(trackTitle)).lrc" }

    func disconnectSpotify() {
        UserDefaults.standard.set(false, forKey: "spotifyLinked")
        spotifyLinked = false
        spotifyProblem = nil
        spotifySessionID = UUID()
        spotifyConnectionTask?.cancel()
        spotifyConnectionTask = nil
        spotifyRefreshInFlight = false
        spotifyIsConnecting = false
        spotifyIsConnected = false
        spotifyTimer?.invalidate()
        spotifyTimer = nil
        trackTitle = "CLOSER THAN YESTERDAY"
        artist = "Midnight Radio"
        album = "Lyricly demo session"
        artworkURL = nil
        demoElapsed = 0
        demoAnchor = Date()
        isPlaying = true
        playbackRevision += 1
        lastSpotifyTrack = nil
        coverTask?.cancel()
        foundCover = nil
        spotifyStatus = "Connect your music to bring your\nown soundtrack into the room."
        lyricsLookupInProgress = false
        lyricsStatus = "Demo lyrics are animating."
        lyricsAvailable = true
        lyricsState = .demo
        thisSongDelay = 0
        lyricLines = []
        visualTagTask?.cancel()
        visualTagRequestKey = ""
        visualTagsCache.removeAll()
        visualTags = ""
        lyricTimingPrecision = .line
        playbackPosition = 0
        trackDuration = 0
        playbackAnchorDate = Date()
        lyricsTask?.cancel()
        lyricRequestID = UUID()
        persistSnapshot()
    }

    private func startSpotifyPolling(sessionID: UUID) {
        spotifyTimer?.invalidate()
        let timer = Timer(timeInterval: 1.5, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                await self?.refreshSpotify(sessionID: sessionID)
            }
        }
        spotifyTimer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    private func refreshSpotify(sessionID: UUID) async {
        guard spotifySessionID == sessionID, !spotifyRefreshInFlight else { return }
        spotifyRefreshInFlight = true
        let wasConnected = spotifyIsConnected
        let result = await spotify.readCurrentTrack(from: service)
        guard spotifySessionID == sessionID else {
            spotifyRefreshInFlight = false
            return
        }
        spotifyRefreshInFlight = false
        spotifyIsConnecting = false

        switch result {
        case .success(let track):
            let didChangeTrack = track.title != trackTitle || track.artist != artist || track.album != album
            let shown = livePlaybackPosition
            let wasPlaying = isPlaying && wasConnected
            if didChangeTrack || abs(track.position - shown) > 1.5 { playbackRevision += 1 }
            // Publish only what changed: this runs every 1.5 seconds and each publish redraws the window.
            failedReadings = 0
            if !spotifyIsConnected { spotifyIsConnected = true }
            if spotifyProblem != nil { spotifyProblem = nil }
            if trackTitle != track.title { trackTitle = track.title }
            if artist != track.artist { artist = track.artist }
            if album != track.album { album = track.album }
            // Spotify sends the cover with the song. For Apple Music it is found separately, a moment later,
            // and must not be wiped by the next reading.
            if didChangeTrack { coverTask?.cancel(); foundCover = nil }
            let cover = track.artworkURL ?? foundCover
            if artworkURL != cover { artworkURL = cover }
            if didChangeTrack, service == .appleMusic, track.artworkURL == nil { findCover(for: track) }
            lastSpotifyTrack = track
            if isPlaying != track.isPlaying { isPlaying = track.isPlaying }
            playbackPosition = track.position
            // The Music app gives no length for a song that is loaded but not yet playing, and lyrics found
            // without one can be another version's. When the length arrives, they are looked for again.
            let lengthArrived = !didChangeTrack && trackDuration <= 0 && track.duration > 0
            trackDuration = track.duration
            playbackAnchorDate = track.sampledAt
            // Two readings of the same playing song never agree to the hundredth of a second. Carry on from
            // the time already on screen and ease the difference in, rather than jump by it.
            clockSlew = 0
            let correction = livePlaybackPosition - shown
            ClockLog.note(correction, steady: !didChangeTrack && wasPlaying && track.isPlaying)
            if !didChangeTrack, wasPlaying, track.isPlaying, abs(correction) < 0.35 {
                clockSlew = correction
                clockSlewDate = Date()
            }
            if didChangeTrack { thisSongDelay = songDelays[LyricMatch.fileStem(title: track.title, artist: track.artist)] ?? 0 }
            let status = "\(track.album)\nSynced locally from \(service.name)."
            if spotifyStatus != status { spotifyStatus = status }
            if didChangeTrack {
                visualTagTask?.cancel()
                visualTagRequestKey = ""
                visualTagsCache.removeAll()
                visualTags = ""
                loadLyrics(for: track)
            } else if lengthArrived {
                loadLyrics(for: track, keepingWhatIsShown: true)
            }
            persistSnapshot()
        case .failure(let error):
            // One reading can fail as the music app moves between songs. While a song is on, a single
            // failure changes nothing: the clock carries on, and only a second in a row is believed.
            failedReadings += 1
            if wasConnected, failedReadings < 2 { return }
            if spotifyProblem != error { spotifyProblem = error }
            let status = error.description(for: service)
            if spotifyStatus != status { spotifyStatus = status }
            // A song that was playing stops where it was. Before any song has arrived, the demo simply carries on;
            // polling continues either way, so the moment Spotify plays something Lyricly follows it.
            guard wasConnected else { return }
            playbackPosition = livePlaybackPosition
            playbackAnchorDate = Date()
            if isPlaying { isPlaying = false }
            persistSnapshot()
        }
    }

    /// `keepingWhatIsShown`: a second look for the same song, made once its length is known. Lyrics
    /// already on screen stay there until the answer comes, and stay if it does not.
    private func loadLyrics(for track: SpotifyTrack, fresh: Bool = false, keepingWhatIsShown: Bool = false) {
        lyricsTask?.cancel()
        let requestID = UUID()
        lyricRequestID = requestID
        let quiet = keepingWhatIsShown && lyricsAvailable
        if !quiet {
            lyricLines = []
            lyricTimingPrecision = .line
            lyricsAvailable = false
            lyricsLookupInProgress = true
            lyricsState = .finding
            lyricsStatus = "Finding timed lyrics…"
        }
        lyricsTask = Task { [weak self] in
            do {
                guard let provider = self?.lyrics else { return }
                if fresh { await provider.forget(track) }
                let document = try await LyricsRecovery.fetch(for: track, provider: provider) { [weak self] _ in
                    await self?.showLyricsRecovery(requestID: requestID)
                }
                guard !Task.isCancelled, let self, self.lyricRequestID == requestID else { return }
                // The same lyrics again change nothing on screen; the line being sung is not started over.
                let unchanged = quiet && document.lines == self.lyricLines && document.precision == self.lyricTimingPrecision
                self.lyricsLookupInProgress = false
                self.lyricLines = document.lines
                self.lyricTimingPrecision = document.precision
                self.lyricsAvailable = true
                let own = document.providerName == "your Lyrics folder"
                self.lyricsState = own ? .own : (document.precision == .word ? .word : .line)
                self.lyricsStatus = document.precision == .word
                    ? "Timed word by word, from \(document.providerName)."
                    : "Timed line by line, from \(document.providerName). Words are paced by their length."
                if !unchanged { self.playbackRevision += 1 }
                self.persistSnapshot()
            } catch {
                guard !Task.isCancelled, let self, self.lyricRequestID == requestID else { return }
                // A second look that finds nothing leaves the first look's lyrics where they are.
                if quiet { return }
                self.lyricsLookupInProgress = false
                self.lyricsAvailable = false
                switch error as? LyricsLookupError {
                case .instrumental: self.lyricsState = .instrumental
                case .untimedOnly: self.lyricsState = .untimed
                case .unavailable, .malformed: self.lyricsState = .missing
                default: self.lyricsState = .unreachable
                }
                self.lyricsStatus = error.localizedDescription
                self.persistSnapshot()
            }
        }
    }

    private func showLyricsRecovery(requestID: UUID) {
        guard lyricRequestID == requestID, spotifyIsConnected else { return }
        lyricsStatus = "Reconnecting to timed lyrics automatically…"
    }

    private var activeLineIndex: Int {
        guard !lyricLines.isEmpty else { return Int(demoTime / 5) % demoLines.count }
        return finalLyricHoldIndex ?? PlaybackPresentation.lineIndex(lines: lyricLines, time: lyricClock) ?? 0
    }

    private var displayLines: [String] { lyricLines.isEmpty ? demoLines : lyricLines.map(\.text) }
    var previousLine: String { displayLines[max(0, activeLineIndex - 1)] }
    var currentLine: String { displayLines[activeLineIndex] }
    var nextLine: String { displayLines[min(displayLines.count - 1, activeLineIndex + 1)] }

    var activeWordPosition: Double {
        let lineWords = currentLine.split(whereSeparator: { $0.isWhitespace })
        guard !lineWords.isEmpty else { return 0 }
        guard !lyricLines.isEmpty else {
            let fraction = demoTime.truncatingRemainder(dividingBy: 5) / 5
            return min(Double(lineWords.count) - 0.001, fraction * Double(lineWords.count))
        }
        let timedWords = lyricLines[activeLineIndex].words
        if lyricTimingPrecision == .word, !timedWords.isEmpty {
            let nextLineTimestamp = lyricLines.indices.contains(activeLineIndex + 1)
                ? lyricLines[activeLineIndex + 1].timestamp
                : nil
            return WordTimingResolver.position(
                in: lyricLines[activeLineIndex],
                lineWordCount: lineWords.count,
                nextLineTimestamp: nextLineTimestamp ?? lyricLines[activeLineIndex].timestamp + 4,
                playbackTime: lyricClock
            )
        }
        let currentTime = lyricLines[activeLineIndex].timestamp
        let nextTime = lyricLines.indices.contains(activeLineIndex + 1) ? lyricLines[activeLineIndex + 1].timestamp : currentTime + 4
        let fraction = max(0, min(0.999, (lyricClock - currentTime) / max(0.4, nextTime - currentTime)))
        return min(Double(lineWords.count) - 0.001, fraction * Double(lineWords.count))
    }

    var activeWordIndex: Int {
        Int(activeWordPosition.rounded(.down))
    }

    private var usesTrackIdentityAsLyrics: Bool {
        spotifyIsConnected && !lyricsAvailable
    }

    private var finalLyricHoldIndex: Int? {
        guard spotifyIsConnected, lyricsAvailable else { return nil }
        return PlaybackPresentation.finalLyricHoldIndex(lines: lyricLines, time: lyricClock,
            enhanced: lyricTimingPrecision == .word)
    }

    /// Ship and Fisheye keep their established intro, final-word and no-lyrics presentations.
    private var usesLegacyStates: Bool { scene.usesLegacyStates }

    /// One decision about what is on screen, for every moment of a real song. Never empty.
    /// The legacy styles keep their own opening, ending and no-lyrics cards, and take everything sung
    /// from here: a word-timed lyric marks a silence after almost every line, and read literally those
    /// silences blanked the screen between lines and left the lines above and below empty.
    private var presentationFrame: PresentationFrame? {
        guard spotifyIsConnected else { return nil }
        let frame = PlaybackPresentation.frame(lines: lyricsAvailable ? lyricLines : [], time: lyricClock,
            enhanced: lyricTimingPrecision == .word, title: trackTitle, artist: artist)
        if usesLegacyStates {
            return PlaybackPresentation.legacyStyleTakes(frame.kind, lyricsAvailable: lyricsAvailable,
                                                         holdingFinalLyric: finalLyricHoldIndex != nil) ? frame : nil
        }
        return frame
    }

    /// The generic "no timed lyrics" card belongs only to the legacy styles; every other style shows its own.
    var presentationIsAmbient: Bool { spotifyIsConnected && !lyricsAvailable && usesLegacyStates }

    var presentationHoldsFinalLyric: Bool { presentationFrame == nil && finalLyricHoldIndex != nil }

    private var isLyricGap: Bool {
        presentationFrame == nil && spotifyIsConnected && lyricsAvailable && !presentationHoldsFinalLyric && PlaybackPresentation.isGap(lines: lyricLines, time: lyricClock, duration: trackDuration, enhanced: lyricTimingPrecision == .word)
    }

    var presentationID: String {
        if let frame = presentationFrame { return "\(trackTitle)|\(artist)|\(playbackRevision)|\(frame.identity)" }
        return "\(trackTitle)|\(artist)|\(playbackRevision)|\(activeLineIndex)"
    }

    var presentationPreviousLine: String {
        if let frame = presentationFrame { return frame.previous }
        return isLyricGap || presentationHoldsFinalLyric ? "" : (usesTrackIdentityAsLyrics ? album : previousLine)
    }

    var presentationCurrentLine: String {
        if let frame = presentationFrame { return frame.current }
        return isLyricGap ? "" : (usesTrackIdentityAsLyrics ? trackTitle : currentLine)
    }

    var presentationNextLine: String {
        if let frame = presentationFrame { return frame.next }
        return isLyricGap || presentationHoldsFinalLyric ? "" : (usesTrackIdentityAsLyrics ? artist : nextLine)
    }

    var presentationWordPosition: Double {
        if let frame = presentationFrame { return frame.position }
        if isLyricGap || usesTrackIdentityAsLyrics { return 0 }
        if presentationHoldsFinalLyric { return max(0, Double(currentLine.split(whereSeparator: \.isWhitespace).count) - 0.001) }
        return activeWordPosition
    }

    var presentationNextLyricTime: TimeInterval? {
        guard presentationFrame == nil, isLyricGap, lyricsAvailable else { return nil }
        return PlaybackPresentation.introLyricStart(lines: lyricLines, time: lyricClock)
    }

    var presentationPlaybackPosition: TimeInterval { spotifyIsConnected ? lyricClock : demoTime }

    var presentationSupportsWordTiming: Bool {
        if !spotifyIsConnected { return true }
        // Every frame carries a clock for its words: the song's own word times where it has them, and
        // otherwise the line paced by how long each word takes to sing. A line-timed song is most songs,
        // and it used to be shown with no word lighting at all.
        if let frame = presentationFrame { return frame.boundaries.count > 1 }
        return (presentationWordBoundaries?.count ?? 0) > 1
    }

    var presentationWordBoundaries: [Double]? {
        if let frame = presentationFrame { return frame.boundaries }
        guard !isLyricGap, !usesTrackIdentityAsLyrics else { return nil }
        let count = currentLine.split(whereSeparator: \.isWhitespace).count
        guard count > 0 else { return nil }
        if lyricLines.isEmpty {
            let start = floor(demoTime / 5) * 5
            return (0...count).map { start + Double($0) * 5 / Double(count) }
        }
        let line = lyricLines[activeLineIndex]
        let end = lyricLines.indices.contains(activeLineIndex + 1) ? lyricLines[activeLineIndex + 1].timestamp : line.timestamp + 4
        return WordTimingResolver.boundaries(in: line, lineWordCount: count, nextLineTimestamp: end,
                                            enhanced: lyricTimingPrecision == .word)
    }

    var presentationActiveWordIndex: Int {
        Int(presentationWordPosition.rounded(.down))
    }

    var presentationAfterglowLines: [AfterglowLine] {
        guard scene == .mercury || scene == .ship, !usesTrackIdentityAsLyrics else { return [] }
        let time = presentationPlaybackPosition
        if lyricLines.isEmpty {
            let slot = Int(time / 5)
            return (max(0, slot - (scene == .ship ? 5 : 3))...(slot + (scene == .ship ? 2 : 1))).map { index in
                let text = demoLines[index % demoLines.count]
                let count = text.split(whereSeparator: \.isWhitespace).count
                return AfterglowLine(ordinal: index, text: text,
                    boundaries: (0...count).map { Double(index) * 5 + Double($0) * 5 / Double(count) })
            }
        }
        if scene == .ship {
            // Ship scrolls one column of words through the whole song, so it is given the stretch around now.
            guard spotifyIsConnected, lyricsAvailable else { return [] }
            return PlaybackPresentation.wallWindow(lines: lyricLines, time: time, enhanced: lyricTimingPrecision == .word)
        }
        return PlaybackPresentation.afterglowWindow(lines: lyricLines, time: time, enhanced: lyricTimingPrecision == .word)
    }

    var playbackStamp: String {
        let seconds = Int(spotifyIsConnected ? livePlaybackPosition : Double(index) * 0.72)
        return String(format: "%d:%02d", seconds / 60, seconds % 60)
    }

    var playbackProgress: Double {
        guard trackDuration > 0 else { return 0 }
        return max(0, min(1, livePlaybackPosition / trackDuration))
    }

    /// The time the lyrics are read at: the song's own clock, moved by the listener's correction.
    /// A positive delay shows every word later, for sound that reaches the ear late (wireless speakers)
    /// or a lyric file timed a little early.
    private var lyricClock: TimeInterval { max(0, livePlaybackPosition - lyricDelay) }

    var lyricDelay: TimeInterval { everySongDelay + thisSongDelay }

    private var songKey: String { LyricMatch.fileStem(title: trackTitle, artist: artist) }

    /// Moves the lyrics for this song, or for every song, by a step. Clamped to two seconds either way.
    func nudgeLyrics(by step: TimeInterval, everySong: Bool) {
        func clamp(_ value: TimeInterval) -> TimeInterval { (max(-2, min(2, value)) * 20).rounded() / 20 }
        if everySong {
            everySongDelay = clamp(everySongDelay + step)
            UserDefaults.standard.set(everySongDelay, forKey: "lyricDelay")
        } else {
            let value = clamp(thisSongDelay + step)
            if value == 0 { songDelays.removeValue(forKey: songKey) } else { songDelays[songKey] = value }
            // A long listening history should not grow this without end.
            if songDelays.count > 400, let oldest = songDelays.keys.sorted().first { songDelays.removeValue(forKey: oldest) }
            UserDefaults.standard.set(songDelays, forKey: "lyricDelays")
            thisSongDelay = value
        }
        playbackRevision += 1
        persistSnapshot()
    }

    private var livePlaybackPosition: TimeInterval {
        let now = Date()
        let read = PlaybackPresentation.position(sample: playbackPosition, sampledAt: playbackAnchorDate, now: now,
                                                 playing: spotifyIsConnected && isPlaying, duration: trackDuration)
        guard clockSlew != 0, spotifyIsConnected, isPlaying else { return read }
        return max(0, read - PlaybackPresentation.slewRemaining(clockSlew, age: now.timeIntervalSince(clockSlewDate)))
    }

    private func persistSnapshot() {
        refreshVisualTags()
        LyricSnapshotStore.write(makeSnapshot())
    }

    private func refreshVisualTags() {
        // Only the song's own words are worth interpreting; the waiting marks and the title card are not lyrics.
        guard scene == .visual, !presentationCurrentLine.isEmpty, presentationFrame?.isLyric ?? true,
              !usesTrackIdentityAsLyrics, !isLyricGap else { return }
        let key = "\(trackTitle)|\(artist)|\(presentationCurrentLine)"
        let cached = visualTagsCache[key] ?? ""
        if visualTags != cached { visualTags = cached }
        // Let a request finish across ordinary line changes. Repeatedly
        // cancelling inference at each lyric boundary starves the prefetcher.
        if !visualTagRequestKey.isEmpty { return }
        let lookahead = (1...3).compactMap { offset -> String? in
            let lines = displayLines
            let target = activeLineIndex + offset
            guard lines.indices.contains(target), !lines[target].isEmpty else { return nil }
            return lines[target]
        }
        let requestKey: String
        let line: String
        if visualTagsCache[key] == nil {
            requestKey = key
            line = presentationCurrentLine
            visualTags = ""
        } else if let ahead = lookahead.first(where: { visualTagsCache["\(trackTitle)|\(artist)|\($0)"] == nil }) {
            requestKey = "\(trackTitle)|\(artist)|\(ahead)"
            line = ahead
        } else { return }
        visualTagRequestKey = requestKey
        visualTagTask = Task { [weak self] in
            var tags: String?
            if #available(macOS 26.0, *) {
                tags = await VisualTagger.shared.tags(for: line)
            }
            guard !Task.isCancelled, let self else { return }
            self.visualTagsCache[requestKey] = tags ?? ""
            if self.visualTagsCache.count > 200 {
                self.visualTagsCache = [requestKey: tags ?? ""]
            }
            guard self.visualTagRequestKey == requestKey else { return }
            self.visualTagRequestKey = ""
            self.visualTagTask = nil
            if "\(self.trackTitle)|\(self.artist)|\(self.presentationCurrentLine)" == requestKey {
                self.visualTags = tags ?? ""
            }
            self.refreshVisualTags()
            LyricSnapshotStore.write(self.makeSnapshot())
        }
    }

    private func persistLiveSnapshot() {
        refreshVisualTags()
        LyricSnapshotStore.writeLive(makeSnapshot())
    }

    private func makeSnapshot() -> LyricSnapshot {
        let isAmbient = presentationIsAmbient
        return LyricSnapshot(
            title: trackTitle,
            artist: artist,
            previousLine: presentationPreviousLine,
            currentLine: presentationCurrentLine,
            nextLine: presentationNextLine,
            activeWordIndex: presentationActiveWordIndex,
            activeWordPosition: presentationWordPosition,
            scene: scene.rawValue,
            palette: palette.rawValue,
            typography: typography.rawValue,
            density: StudioDensity.balanced.rawValue,
            atmosphere: atmosphere.rawValue,
            isPlaying: isPlaying,
            isAmbient: isAmbient,
            playbackPosition: presentationPlaybackPosition,
            duration: trackDuration,
            album: album,
            artworkURL: artworkURL,
            generatedAt: Date(),
            visualFamily: visualFamily.rawValue,
            playbackID: presentationID,
            visualTags: visualTags,
            nextLyricTimestamp: presentationNextLyricTime,
            wordBoundaries: presentationWordBoundaries,
            studioSettings: studioSettings,
            afterglowLines: scene == .mercury || scene == .ship ? presentationAfterglowLines : nil,
            holdsFinalLyric: presentationHoldsFinalLyric,
            supportsWordTiming: presentationSupportsWordTiming
        )
    }

    private func startPresentationClock() {
        presentationTimer?.invalidate()
        updatePlaybackActivity()
        // The display animates independently at refresh rate. A 15 Hz IPC lane
        // is enough for the screen saver to interpolate and avoids doing
        // pasteboard and JSON work on every UI frame.
        let timer = Timer(timeInterval: 1.0 / 15.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.isPlaying else { return }
                // The screen saver runs its own clock from each snapshot's time and word boundaries, so it
                // needs a new one only when the words change, and a heartbeat in between to stay fresh.
                let key = self.presentationID
                let now = Date()
                let carriesItsOwnClock = (self.presentationWordBoundaries?.count ?? 0) > 1
                guard key != self.lastLiveKey || !carriesItsOwnClock || now.timeIntervalSince(self.lastLivePublish) >= 0.5 else { return }
                self.lastLiveKey = key
                self.lastLivePublish = now
                self.persistLiveSnapshot()
            }
        }
        presentationTimer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    private func updatePlaybackActivity() {
        if isPlaying, playbackActivity == nil {
            // The dashboard can be hidden while ScreenSaverEngine relies on
            // this clock. Prevent App Nap only during playback, without
            // preventing the display or the Mac from sleeping normally.
            playbackActivity = ProcessInfo.processInfo.beginActivity(
                options: .userInitiatedAllowingIdleSystemSleep,
                reason: "Synchronize music with the Lyricly screen saver"
            )
        } else if !isPlaying, let activity = playbackActivity {
            ProcessInfo.processInfo.endActivity(activity)
            playbackActivity = nil
        }
    }

    private func scheduleTimer() {
        timer = Timer.scheduledTimer(withTimeInterval: 0.72, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                if self.isPlaying { self.index = (self.index + 1) % (self.demoLines.count * 3) }
                self.persistSnapshot()
            }
        }
    }
}
