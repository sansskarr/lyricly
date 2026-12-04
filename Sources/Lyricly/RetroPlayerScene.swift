import SwiftUI

/// A single, scalable listening surface. Decorative chrome never competes with lyrics.
struct RetroPlayerScene: View {
    let previous: String
    let current: String
    let next: String
    let activeWord: Int
    let phase: Double
    let title: String
    let artist: String
    let progress: Double
    let playing: Bool
    let typography: StudioTypography
    let typeScale: CGFloat
    var density: StudioDensity = .balanced
    var isInterlude: Bool = false
    var secondsUntilLyrics: Double? = nil
    var palette: StudioPalette = .album
    var settings: StudioSettings = StudioSettings()

    private let ink = Color(red: 0.12, green: 0.17, blue: 0.23)
    private var paper: Color { palette == .album ? Color(red: 0.91, green: 0.94, blue: 0.89) : palette.paper }
    private var accent: Color { palette == .album ? Color(red: 0.13, green: 0.34, blue: 0.29) : palette.receiverAccent }

    var body: some View {
        GeometryReader { geometry in
            let scale = max(0.01, min(geometry.size.width / 1120, geometry.size.height / 700))
            ZStack {
                palette == .album ? Color(red: 0.14, green: 0.23, blue: 0.25) : palette.shadow
                Canvas { context, size in
                    var grid = Path()
                    for x in stride(from: CGFloat(0), to: size.width, by: 28 * scale) {
                        grid.move(to: CGPoint(x: x, y: 0))
                        grid.addLine(to: CGPoint(x: x, y: size.height))
                    }
                    for y in stride(from: CGFloat(0), to: size.height, by: 28 * scale) {
                        grid.move(to: CGPoint(x: 0, y: y))
                        grid.addLine(to: CGPoint(x: size.width, y: y))
                    }
                    context.stroke(grid, with: .color(paper.opacity(0.06)), lineWidth: 0.5)
                }
                player
                    .frame(width: 940, height: 546)
                    .scaleEffect(scale)
                    .frame(width: 940 * scale, height: 546 * scale)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityDescription)
    }

    private var player: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Image(systemName: "waveform")
                Text("lyricly / stereo receiver")
                Spacer()
                Text("01")
                Image(systemName: "smallcircle.filled.circle")
            }
            .font(.system(size: 13, weight: .semibold, design: .monospaced))
            .padding(.horizontal, 22)
            .frame(height: 42)
            .foregroundStyle(ink)
            .background(LinearGradient(colors: [Color(red: 0.91, green: 0.93, blue: 0.93), Color(red: 0.65, green: 0.71, blue: 0.72)], startPoint: .top, endPoint: .bottom))

            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(title).font(.system(size: 22, weight: .bold)).lineLimit(1)
                        Text(artist).font(.system(size: 14, weight: .medium)).foregroundStyle(ink.opacity(0.7)).lineLimit(1)
                    }
                    Spacer(minLength: 24)
                    Label(playing ? "PLAYING" : "PAUSED", systemImage: playing ? "play.fill" : "pause.fill")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .padding(10)
                        .background(ink.opacity(0.06), in: RoundedRectangle(cornerRadius: 4))
                }
                .padding(.bottom, 22)

                VStack(spacing: 14) {
                    if isInterlude {
                        Spacer(minLength: 0)
                        Text(playing ? "MUSIC IS PLAYING" : "PLAYBACK PAUSED")
                            .font(.system(size: 13, weight: .bold, design: .monospaced))
                            .tracking(2.5)
                            .foregroundStyle(accent)
                        if let secondsUntilLyrics, secondsUntilLyrics > 0 {
                            Text(LyricInterludeClock.string(secondsUntilLyrics))
                                .font(.system(size: 83, weight: .bold, design: .monospaced))
                                .monospacedDigit()
                                .foregroundStyle(ink)
                                .contentTransition(.numericText(countsDown: true))
                            Text("LYRICS IN")
                                .font(.system(size: 14, weight: .bold, design: .monospaced))
                                .tracking(4)
                                .foregroundStyle(ink.opacity(0.61))
                        } else {
                            Text("JUST THE MUSIC")
                                .font(.system(size: 44, weight: .bold, design: .monospaced))
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                        }
                        Spacer(minLength: 0)
                    } else {
                        Text(previous.isEmpty || previous == current || density == .monumental ? " " : previous)
                            .font(.system(size: 17, weight: .medium, design: .monospaced))
                            .foregroundStyle(ink.opacity(0.53))
                            .lineLimit(1)
                        Text(highlightedLine)
.font(typography.font(size: 48 * min(1.4, max(0.67, typeScale))))
                            .tracking(48 * settings.letterSpacing.em)
                            .multilineTextAlignment(.center)
                            .lineLimit(3)
                            .minimumScaleFactor(0.42)
                            .frame(maxWidth: .infinity, minHeight: 166, maxHeight: 166)
                        Text(next.isEmpty || next == current || density == .monumental ? " " : next)
                            .font(.system(size: 17, weight: .medium, design: .monospaced))
                            .foregroundStyle(ink.opacity(0.53))
                            .lineLimit(1)
                    }
                }
                .frame(maxWidth: .infinity)
                .frame(height: 240)
                .padding(.horizontal, 24)
                .padding(.vertical, 20)
                .background(paper, in: RoundedRectangle(cornerRadius: 6))
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(ink.opacity(0.2), lineWidth: 1))

                HStack(alignment: .center, spacing: 24) {
                    HStack(alignment: .bottom, spacing: 4) {
                        ForEach(0..<24, id: \.self) { index in
                            Rectangle().fill(accent.opacity(0.8))
                                .frame(width: 5, height: playing ? 5 + 22 * abs(sin(phase * 1.5 + Double(index) * 0.7)) : 5)
                        }
                    }
                    .frame(height: 30, alignment: .bottom)
                    VStack(alignment: .leading, spacing: 7) {
                        HStack {
                            Text("TRACK POSITION")
                            Spacer()
                            Text("\(Int(max(0, min(1, progress)) * 100))%")
                                .monospacedDigit()
                        }
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        GeometryReader { bar in
                            Rectangle().fill(ink.opacity(0.12))
                            Rectangle().fill(accent)
                                .frame(width: bar.size.width * max(0, min(1, progress)))
                        }
                        .frame(height: 5)
                    }
                    Text("STEREO\nLYRICS ON")
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .lineSpacing(5)
                }
                .padding(.top, 24)
            }
            .foregroundStyle(ink)
            .padding(30)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(red: 0.82, green: 0.86, blue: 0.85))
        }
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(paper.opacity(0.8), lineWidth: 2))
        .compositingGroup()
        .shadow(color: ink.opacity(0.5), radius: 28, x: 0, y: 20)
    }

    private var highlightedLine: AttributedString {
        var result = AttributedString()
        let words = settings.letterCase.apply(current).split(whereSeparator: { $0.isWhitespace })
        for (index, word) in words.enumerated() {
            var part = AttributedString(String(word))
            part.foregroundColor = index == activeWord ? accent : ink
            if index == activeWord { part.underlineStyle = .single }
            result.append(part)
            if index < words.count - 1 { result.append(AttributedString(" ")) }
        }
        return result
    }

    private var accessibilityDescription: String {
        guard isInterlude else { return "\(title), \(artist). \(current)" }
        let playback = playing ? "Music is playing" : "Playback paused"
        guard let secondsUntilLyrics, secondsUntilLyrics > 0 else { return "\(title), \(artist). \(playback). No lyric is due yet." }
        return "\(title), \(artist). \(playback). Lyrics in \(Int(ceil(secondsUntilLyrics))) seconds."
    }
}
