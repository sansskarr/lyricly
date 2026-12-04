import SwiftUI
import AppKit

/// The picture, and what stands in for it when it is put away. Clicking the song's cover puts the
/// animation away and leaves a quiet card: the cover, the controls, the lyric as plain lines. Clicking
/// the cover again brings the animation back, opening out from it.
struct PerformanceStage: View {
    @EnvironmentObject private var player: LyricPlayer
    @AppStorage("stageMinimised") private var minimised = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var showsTrackIdentity = true
    /// The small cover in the corner that puts the picture away. The main window has its own, in the chip.
    var showsCornerButton = false
    /// A clock over the animation, for the lock screen. The card always carries its own.
    var showsClock = false
    /// Shows the animation even if the listener has put it away, without changing what they chose: the
    /// tour's steps on styles and colours have nothing to show on the Now Playing card.
    var forcesAnimation = false
    /// The tour's scene on switching views: the album on the card is ringed and says what it does.
    var teachesSwitch = false
    @State private var cornerHovered = false
    /// The corner cover says "Now Playing" for a few seconds each time the visuals come up. A bare circle
    /// in the corner of a full screen does not explain itself.
    @State private var cornerIntroduced = false

    private var cornerLabelled: Bool { cornerHovered || cornerIntroduced || teachesSwitch }

    var body: some View {
        ZStack {
            if minimised && !forcesAnimation {
                NowPlayingCard(showsClock: showsClock, teachesSwitch: teachesSwitch, expand: { minimised = false })
                    .transition(.asymmetric(insertion: .opacity.combined(with: .scale(scale: 1.06)), removal: .opacity.combined(with: .scale(scale: 1.10))))
            } else {
                PlaybackPreview(style: player.scene, isLarge: true, showsTrackIdentity: showsTrackIdentity)
                    .allowsHitTesting(false)
                    .transition(.asymmetric(insertion: .opacity.combined(with: .scale(scale: 0.86)), removal: .opacity.combined(with: .scale(scale: 0.90))))
                if showsClock {
                    GeometryReader { geometry in
                        LockClock(height: geometry.size.height)
                            .padding(.top, geometry.size.height * 0.055)
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    }
                    .allowsHitTesting(false)
                    .transition(.opacity)
                }
                if showsCornerButton {
                    Button { minimised = true } label: {
                        HStack(spacing: 10) {
                            if cornerLabelled {
                                Text("Now Playing")
                                    .font(.system(size: 13, weight: .semibold)).foregroundStyle(.white)
                                    .fixedSize()
                                    .padding(.leading, 16)
                                    .transition(.opacity)
                            }
                            TripCover(url: player.spotifyIsConnected ? player.artworkURL : nil)
                                .frame(width: 46, height: 46)
                                .clipShape(Circle())
                                .overlay(Circle().stroke(Color.white.opacity(0.35), lineWidth: 1))
                                .background { if teachesSwitch { PulseRing(shape: Circle(), reach: 1.8) } }
                        }
                        .padding(cornerLabelled ? 4 : 0)
                        .background(Color.black.opacity(cornerLabelled ? 0.58 : 0), in: Capsule())
                        .overlay(Capsule().stroke(Color.white.opacity(cornerLabelled ? 0.22 : 0), lineWidth: 1))
                        .shadow(color: .black.opacity(0.4), radius: 10, y: 3)
                        .opacity(cornerLabelled ? 1 : 0.62)
                        .scaleEffect(cornerHovered ? 1.04 : 1, anchor: .trailing)
                        .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .onHover { cornerHovered = $0 }
                    .animation(reduceMotion ? nil : .spring(response: 0.4, dampingFraction: 0.85), value: cornerLabelled)
                    .task {
                        // Named when it arrives, then it steps back to a quiet circle.
                        cornerIntroduced = true
                        try? await Task.sleep(for: .seconds(4.5))
                        cornerIntroduced = false
                    }
                    .help("Put the animation away and show what is playing")
                    .accessibilityLabel("Show now playing")
                    .padding(cornerLabelled ? 22 : 26)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                    .transition(.opacity)
                }
            }
        }
        .animation(reduceMotion ? nil : .spring(response: 0.52, dampingFraction: 0.86), value: minimised)
    }
}

/// What is playing, at rest: the cover over its own blur, a clock, the controls, and the lyric in lines.
struct NowPlayingCard: View {
    @EnvironmentObject private var player: LyricPlayer
    /// Only on the lock screen. In a window the Mac's own clock is already in the menu bar.
    var showsClock = false
    var teachesSwitch = false
    let expand: () -> Void
    @State private var coverHovered = false

    private var cover: URL? { player.spotifyIsConnected ? player.artworkURL : nil }

    var body: some View {
        GeometryReader { geometry in
            let W = geometry.size.width, H = geometry.size.height
            let side = max(120, min(H * 0.42, W * 0.30, 400))
            ZStack {
                TripCover(url: cover)
                    .frame(width: W, height: H)
                    .clipped()
                    .scaleEffect(1.25)
                    .blur(radius: 70)
                    .overlay(Color.black.opacity(0.40))
                    .clipped()
                VStack(spacing: 0) {
                    if showsClock {
                        LockClock(height: H).padding(.top, H * 0.055)
                    }
                    Spacer(minLength: 0)
                    HStack(alignment: .top, spacing: side * 0.17) {
                        VStack(alignment: .leading, spacing: side * 0.05) {
                            Button(action: expand) {
                                TripCover(url: cover)
                                    .frame(width: side, height: side)
                                    .clipShape(RoundedRectangle(cornerRadius: side * 0.075, style: .continuous))
                                    .overlay(RoundedRectangle(cornerRadius: side * 0.075, style: .continuous).stroke(Color.white.opacity(0.16), lineWidth: 1))
                                    .shadow(color: .black.opacity(0.45), radius: side * 0.09, y: side * 0.035)
                                    .scaleEffect(coverHovered ? 1.02 : 1)
                                    .overlay {
                                        if teachesSwitch {
                                            PulseRing(shape: RoundedRectangle(cornerRadius: side * 0.075, style: .continuous), reach: 1.09)
                                        }
                                    }
                                    .overlay(alignment: .bottom) {
                                        if teachesSwitch {
                                            Text("Click the album for the visuals")
                                                .font(.system(size: 12.5, weight: .semibold)).foregroundStyle(.white)
                                                .padding(.horizontal, 13).frame(height: 30)
                                                .background(Color.black.opacity(0.72), in: Capsule())
                                                .overlay(Capsule().stroke(Color.white.opacity(0.25), lineWidth: 1))
                                                .padding(.bottom, 14)
                                                .allowsHitTesting(false)
                                        }
                                    }
                                    .contentShape(RoundedRectangle(cornerRadius: side * 0.075, style: .continuous))
                            }
                            .buttonStyle(.plain)
                            .onHover { coverHovered = $0 }
                            .animation(.easeOut(duration: 0.18), value: coverHovered)
                            .help("Bring the lyric animation back")
                            .accessibilityLabel("Show the lyric animation")
                            TransportBar(width: side)
                        }
                        LyricLines(size: max(15, side * 0.066))
                            .frame(width: min(W * 0.36, 480), height: side + side * 0.05 + 58, alignment: .leading)
                    }
                    Spacer(minLength: 0)
                    Spacer().frame(height: H * 0.07)
                }
            }
        }
    }
}

/// Title, artist and the three buttons, on dark glass under the cover.
private struct TransportBar: View {
    @EnvironmentObject private var player: LyricPlayer
    let width: CGFloat

    var body: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(player.trackTitle).font(.system(size: 13, weight: .semibold)).lineLimit(1)
                Text(player.artist).font(.system(size: 11.5)).foregroundStyle(.white.opacity(0.62)).lineLimit(1)
            }
            Spacer(minLength: 4)
            button("backward.fill", "Previous", size: 12) { player.transport(.previous) }
            button(player.isPlaying ? "pause.fill" : "play.fill", player.isPlaying ? "Pause" : "Play", size: 15) { player.transport(.playPause) }
            button("forward.fill", "Next", size: 12) { player.transport(.next) }
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 14)
        .frame(width: width, height: 58)
        .background(Color.black.opacity(0.30), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Color.white.opacity(0.14), lineWidth: 1))
    }

    private func button(_ symbol: String, _ name: String, size: CGFloat, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: size, weight: .semibold)).frame(width: 30, height: 30).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(name)
        .accessibilityLabel(name)
    }
}

/// The lyric as plain lines: two already sung, the one being sung, three to come.
private struct LyricLines: View {
    @EnvironmentObject private var player: LyricPlayer
    let size: CGFloat

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.25)) { _ in
            let lines = player.nowPlayingLines
            VStack(alignment: .leading, spacing: size * 0.62) {
                if lines.isEmpty {
                    Text(player.spotifyIsConnected ? "No timed lyrics for this song yet." : "")
                        .font(.system(size: size, weight: .medium)).foregroundStyle(.white.opacity(0.6))
                }
                ForEach(lines) { line in
                    Text(line.text)
                        .font(.system(size: size, weight: line.offset == 0 ? .bold : .medium))
                        .foregroundStyle(.white.opacity(line.offset == 0 ? 1 : (abs(line.offset) == 1 ? 0.58 : 0.34)))
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                        .transition(.opacity)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .animation(.easeInOut(duration: 0.35), value: lines.first { $0.offset == 0 }?.id)
        }
    }
}
