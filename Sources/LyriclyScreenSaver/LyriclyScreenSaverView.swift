import AppKit
import ScreenSaver
import SwiftUI

@objc(LyriclyScreenSaverView)
final class LyriclyScreenSaverView: ScreenSaverView {
    private let model = ScreenSaverSceneModel()
    private var host: NSHostingView<ScreenSaverScene>?

    override init?(frame: NSRect, isPreview: Bool) {
        super.init(frame: frame, isPreview: isPreview)
        configure()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        configure()
    }

    private func configure() {
        // ScreenSaverView polls playback state. The shared outer TimelineView
        // drives the lyric scene from one frame clock.
        animationTimeInterval = 1.0 / 30.0
        wantsLayer = true
        layer?.backgroundColor = NSColor.black.cgColor

        let host = NSHostingView(rootView: ScreenSaverScene(model: model))
        host.translatesAutoresizingMaskIntoConstraints = false
        addSubview(host)
        NSLayoutConstraint.activate([
            host.leadingAnchor.constraint(equalTo: leadingAnchor),
            host.trailingAnchor.constraint(equalTo: trailingAnchor),
            host.topAnchor.constraint(equalTo: topAnchor),
            host.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])
        self.host = host
        model.refresh()
    }

    override func animateOneFrame() {
        model.refresh()
    }
}

@MainActor
private final class ScreenSaverSceneModel: ObservableObject {
    @Published private(set) var snapshot: LyricSnapshot?

    private var latestSnapshot: LyricSnapshot?
    private var snapshotReceivedAt = Date().timeIntervalSinceReferenceDate
    private var interpolationDuration = 1.0 / 15.0
    private var interpolationStart = 0.0
    private var interpolationEnd = 0.0
    private var previousSampleTime: TimeInterval?
    /// What the latest snapshot corrected the clock by, and when: eased in, never jumped.
    private var clockSlew = 0.0
    private var clockSlewStart = 0.0

    func refresh() {
        let now = Date().timeIntervalSinceReferenceDate
        guard let incoming = LyricSnapshotStore.read(), incoming.isFresh() else {
            if snapshot != nil { snapshot = nil }
            latestSnapshot = nil
            previousSampleTime = nil
            return
        }
        guard incoming != latestSnapshot else { return }

        updateInterpolation(with: incoming, at: now)
        // Two snapshots of the same playing song never agree to the hundredth of a second. Carry on from the
        // time already on screen and ease the difference in over the next second, rather than jump by it.
        let shown = displayedPlaybackPosition(at: now)
        let sameSong = incoming.title == latestSnapshot?.title && incoming.artist == latestSnapshot?.artist
            && incoming.isPlaying && latestSnapshot?.isPlaying == true
        snapshotReceivedAt = now
        latestSnapshot = incoming
        clockSlew = 0
        if sameSong, let shown, let read = displayedPlaybackPosition(at: now), abs(read - shown) < 0.35 {
            clockSlew = read - shown
            clockSlewStart = now
        }
        if requiresPublishedUpdate(from: snapshot, to: incoming) {
            snapshot = incoming
        }
    }

    func displayedWordPosition(at frameTime: TimeInterval) -> Double {
        guard let latestSnapshot else { return 0 }
        if let time = displayedPlaybackPosition(at: frameTime),
           let position = latestSnapshot.wordPosition(at: time) { return position }
        let base = latestSnapshot.activeWordPosition ?? Double(latestSnapshot.activeWordIndex)
        guard latestSnapshot.isPlaying, interpolationEnd >= interpolationStart else { return base }
        let elapsed = max(0, frameTime - snapshotReceivedAt)
        let amount = min(1, elapsed / max(0.06, interpolationDuration))
        return interpolationStart + (interpolationEnd - interpolationStart) * amount
    }

    func displayedPlaybackProgress(at frameTime: TimeInterval) -> Double {
        guard let latestSnapshot,
              let position = displayedPlaybackPosition(at: frameTime),
              let duration = latestSnapshot.duration,
              duration > 0 else { return 0 }
        return max(0, min(1, position / duration))
    }

    func displayedPlaybackPosition(at frameTime: TimeInterval) -> Double? {
        guard let latestSnapshot, let position = latestSnapshot.playbackPosition else { return nil }
        // Absolute lyric clocks include transport latency, not the time this
        // process happened to receive the frame. Cap extrapolation like the app.
        let anchor = latestSnapshot.generatedAt?.timeIntervalSinceReferenceDate ?? snapshotReceivedAt
        let elapsed = latestSnapshot.isPlaying ? min(3, max(0, frameTime - anchor)) : 0
        var value = max(0, position + elapsed)
        if clockSlew != 0, latestSnapshot.isPlaying {
            let u = (frameTime - clockSlewStart) / 1.0
            if u < 1 { value = max(0, value - clockSlew * (1 - max(0, u) * max(0, u) * (3 - 2 * max(0, u)))) }
        }
        if let duration = latestSnapshot.duration, duration > 0 { return min(value, duration) }
        return value
    }

    private func updateInterpolation(with incoming: LyricSnapshot, at now: TimeInterval) {
        let position = incoming.activeWordPosition ?? Double(incoming.activeWordIndex)
        let previousPosition = latestSnapshot?.activeWordPosition ?? latestSnapshot.map { Double($0.activeWordIndex) }
        let displayedPosition = displayedWordPosition(at: now)
        let sameLine = incoming.currentLine == latestSnapshot?.currentLine
            && incoming.playbackID == latestSnapshot?.playbackID
            && incoming.title == latestSnapshot?.title
        let elapsed = previousSampleTime.map { now - $0 } ?? 1.0 / 15.0
        previousSampleTime = now

        guard incoming.isPlaying,
              sameLine,
              let previousPosition,
              position >= previousPosition,
              position - previousPosition < 1.5 else {
            interpolationStart = position
            interpolationEnd = position
            interpolationDuration = 1.0 / 15.0
            return
        }

        // Start from the *displayed* value, not the last sampled value. New
        // samples can arrive before a tween completes; jumping to the old
        // target was a visible hitch at word boundaries.
        interpolationStart = displayedPosition
        interpolationEnd = position
        interpolationDuration = min(0.14, max(1.0 / 60.0, elapsed))
    }

    private func requiresPublishedUpdate(from current: LyricSnapshot?, to incoming: LyricSnapshot) -> Bool {
        guard let current else { return true }
        return current.title != incoming.title
            || current.artist != incoming.artist
            || current.album != incoming.album
            || current.artworkURL != incoming.artworkURL
            || current.previousLine != incoming.previousLine
            || current.currentLine != incoming.currentLine
            || current.nextLine != incoming.nextLine
            || current.scene != incoming.scene
            || current.palette != incoming.palette
            || current.typography != incoming.typography
            || current.density != incoming.density
            || current.atmosphere != incoming.atmosphere
            || current.studioSettings != incoming.studioSettings
            || current.isPlaying != incoming.isPlaying
            || current.isAmbient != incoming.isAmbient
            || current.duration != incoming.duration
            || current.activeWordIndex != incoming.activeWordIndex
            || current.visualFamily != incoming.visualFamily
            || current.playbackID != incoming.playbackID
            || current.visualTags != incoming.visualTags
            || current.nextLyricTimestamp != incoming.nextLyricTimestamp
            || current.wordBoundaries != incoming.wordBoundaries
            || current.afterglowLines != incoming.afterglowLines
            || current.holdsFinalLyric != incoming.holdsFinalLyric
            || current.supportsWordTiming != incoming.supportsWordTiming
    }
}

private struct ScreenSaverScene: View {
    @ObservedObject var model: ScreenSaverSceneModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: model.snapshot?.isPlaying != true)) { timeline in
            Group {
                if let snapshot = model.snapshot {
                    scene(snapshot, frameTime: timeline.date.timeIntervalSinceReferenceDate)
                } else {
                    waitingScene
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(red: 0.035, green: 0.03, blue: 0.045))
        .preferredColorScheme(.dark)
    }

    private func scene(_ snapshot: LyricSnapshot, frameTime: TimeInterval) -> some View {
        let style = SceneStyle(rawValue: snapshot.scene ?? "") ?? .ship
        let palette = StudioPalette(rawValue: snapshot.palette ?? "") ?? .album
        let typography = StudioTypography(rawValue: snapshot.typography ?? "") ?? .modern
        let density = StudioDensity(rawValue: snapshot.density ?? "") ?? .balanced
        let atmosphere = StudioAtmosphere(rawValue: snapshot.atmosphere ?? "") ?? .soft
        let animatedPhase = reduceMotion ? 0 : frameTime * atmosphere.motionRate
        let pulse = reduceMotion || !snapshot.isPlaying
            ? 0.7
            : (sin(frameTime * 2.1) + 1) / 2
        let wordPosition = model.displayedWordPosition(at: frameTime)

        return LyricSceneRenderer(
            style: style,
            palette: palette,
            atmosphere: atmosphere,
            previous: snapshot.previousLine,
            current: snapshot.currentLine,
            next: snapshot.nextLine,
            activeWord: Int(wordPosition.rounded(.down)),
            wordPosition: wordPosition,
            phase: animatedPhase,
            typography: typography,
            density: density,
            typeScale: density.scale,
            trackTitle: snapshot.title,
            trackArtist: snapshot.artist,
            trackProgress: model.displayedPlaybackProgress(at: frameTime),
            trackIsPlaying: snapshot.isPlaying,
            trackAlbum: snapshot.album ?? "",
            trackArtworkURL: snapshot.artworkURL,
            isLarge: true,
            backdropPulse: pulse,
            visualFamily: VisualFamily(rawValue: snapshot.visualFamily ?? "") ?? .liquid,
            playbackID: snapshot.playbackID ?? snapshot.title,
            visualTags: snapshot.visualTags ?? "",
            isAmbient: snapshot.isAmbient,
            nextLyricTimestamp: snapshot.nextLyricTimestamp,
            trackPosition: model.displayedPlaybackPosition(at: frameTime),
            wordBoundaries: snapshot.wordBoundaries,
            frameDate: Date(timeIntervalSinceReferenceDate: frameTime),
            settings: snapshot.studioSettings ?? StudioSettings(),
            afterglowLines: snapshot.afterglowLines,
            holdsFinalLyric: snapshot.holdsFinalLyric ?? false,
            supportsWordTiming: snapshot.supportsWordTiming ?? true
        )
    }

    private var waitingScene: some View {
        VStack(spacing: 12) {
            LyriclyBrandMark(size: 72)
            Text("LYRICLY")
                .font(.system(size: 13, weight: .bold))
                .tracking(2.2)
                .foregroundStyle(.white.opacity(0.42))
            Text("Open Lyricly and play a song")
                .font(.system(size: 32, weight: .semibold))
                .foregroundStyle(.white.opacity(0.82))
        }
    }
}
