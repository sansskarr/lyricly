import AppKit
import SwiftUI
import Testing
@testable import Lyricly

/// A style must always have something to perform. These cover how a song comes in, how it goes out,
/// every kind of break in between, and a track with no lyrics at all.
@MainActor @Suite struct PlaybackStateTests {
    /// A song with an intro, a marked break, an unmarked break and an ending. Line-timed, like most lyric files.
    static let song = [
        TimedLyricLine(timestamp: 12, text: "keep your heart open"),
        TimedLyricLine(timestamp: 16, text: "let the night take us home"),
        TimedLyricLine(timestamp: 20, text: ""),
        TimedLyricLine(timestamp: 46, text: "we drive until the morning comes"),
        TimedLyricLine(timestamp: 50, text: "I am alone again tonight"),
        TimedLyricLine(timestamp: 90, text: "you make my heart beat faster")
    ]
    private func frame(_ time: Double, _ lines: [TimedLyricLine] = song, enhanced: Bool = false) -> PresentationFrame {
        PlaybackPresentation.frame(lines: lines, time: time, enhanced: enhanced, title: "Closer Than Yesterday", artist: "Midnight Radio")
    }

    @Test func thereIsAlwaysSomethingToPerform() {
        // Every tenth of a second across the song, and well past its end: never an empty line, never a broken clock.
        for step in 0...1400 {
            let time = Double(step) * 0.1
            let now = frame(time)
            #expect(!now.current.trimmingCharacters(in: .whitespaces).isEmpty, "empty at \(time)")
            let words = now.current.split(separator: " ").count
            #expect(now.boundaries.count == words + 1, "clock does not match words at \(time)")
            #expect(zip(now.boundaries, now.boundaries.dropFirst()).allSatisfy { $1 > $0 }, "clock runs backwards at \(time)")
            #expect(now.position >= 0 && now.position < Double(words), "position out of range at \(time)")
        }
        // Bad input still produces a frame.
        #expect(!frame(.nan).current.isEmpty)
        #expect(!frame(-5).current.isEmpty)
        #expect(!frame(30, []).current.isEmpty)
        #expect(!frame(30, [TimedLyricLine(timestamp: 5, text: "   ")]).current.isEmpty)
    }

    @Test func howTheSongComesIn() {
        // Its own card first, with the first lyric waiting as what comes next.
        let card = frame(2)
        #expect(card.kind == .intro && card.current == "Closer Than Yesterday" && card.next == "keep your heart open")
        // Every word of the card is already lit: nothing pretends to be sung.
        #expect(card.position > 2.99)
        // Then the marks count the first lyric in, and the last one lands exactly on it.
        let count = frame(10.6)
        #expect(count.kind == .intro && count.current == PlaybackPresentation.waitingLine)
        #expect(count.boundaries.last == 12)
        #expect(frame(11.99).position > 2.9)
        #expect(frame(12).kind == .singing && frame(12).current == "keep your heart open")
        // A song that starts singing at once has no card to show and is not delayed.
        let immediate = [TimedLyricLine(timestamp: 0.2, text: "straight in")]
        #expect(PlaybackPresentation.frame(lines: immediate, time: 0.3, enhanced: false, title: "T", artist: "A").kind == .singing)
    }

    @Test func aMarkedBreakNeverGoesBlank() {
        // The line before the break ends at the blank timestamp, is held a moment, then the marks take over.
        #expect(frame(19.5).kind == .singing)
        #expect(frame(20.5).kind == .singing && frame(20.5).position > 5.9)
        let waiting = frame(30)
        #expect(waiting.kind == .interlude && waiting.current == PlaybackPresentation.waitingLine)
        // The listener can still see where they were and what is coming.
        #expect(waiting.previous == "let the night take us home" && waiting.next == "we drive until the morning comes")
        // The marks turn in whole cycles; the last turn ends exactly on the next lyric.
        #expect(frame(45.9).boundaries.last == 46)
        #expect(frame(46).current == "we drive until the morning comes")
        // Each turn is a new presentation, so a style restarts its marks rather than freezing on lit ones.
        #expect(frame(22).identity != frame(30).identity)
    }

    @Test func anUnmarkedBreakIsFoundAndTheLineDoesNotCrawl() {
        // "I am alone again tonight" starts at 50; the next lyric is at 90 and nothing marks the gap.
        // The line is given a natural length instead of being stretched across forty seconds.
        let sung = frame(53)
        #expect(sung.kind == .singing && sung.current == "I am alone again tonight")
        #expect((sung.boundaries.last ?? 99) < 60)
        #expect(frame(72).kind == .interlude)
        #expect(frame(72).previous == "I am alone again tonight" && frame(72).next == "you make my heart beat faster")
        // A short pause between two lines is not a break: the line is simply held.
        let close = [TimedLyricLine(timestamp: 10, text: "one two three"), TimedLyricLine(timestamp: 16, text: "four five six")]
        let held = PlaybackPresentation.frame(lines: close, time: 15.5, enhanced: false, title: "T", artist: "A")
        #expect(held.kind == .singing && held.current == "one two three")
    }

    @Test func aLongHeldWordIsStillOneWord() {
        // Word-timed lyric with one word sung for six seconds: the clock follows the singer, it is not a break.
        let line = TimedLyricLine(timestamp: 10, text: "hold on", words: [
            TimedLyricWord(timestamp: 10, text: "hold"), TimedLyricWord(timestamp: 16, text: "on")], endTimestamp: 17)
        let lines = [line, TimedLyricLine(timestamp: 19, text: "let go")]
        let mid = PlaybackPresentation.frame(lines: lines, time: 13, enhanced: true, title: "T", artist: "A")
        #expect(mid.kind == .singing && mid.position > 0.4 && mid.position < 0.6)
        // Before a long break, the last word is not stretched to fill it.
        let before = [TimedLyricLine(timestamp: 10, text: "hold on", words: [
            TimedLyricWord(timestamp: 10, text: "hold"), TimedLyricWord(timestamp: 11, text: "on")]), TimedLyricLine(timestamp: 60, text: "let go")]
        let ended = PlaybackPresentation.sungBoundaries(lines: before, index: 0, enhanced: true)
        #expect((ended.last ?? 99) < 15)
        #expect(PlaybackPresentation.frame(lines: before, time: 30, enhanced: true, title: "T", artist: "A").kind == .interlude)
    }

    @Test func howTheSongGoesOut() {
        // The last lyric is held, fully sung, then the song's own card returns until the track ends.
        let last = frame(92)
        #expect(last.kind == .singing && last.current == "you make my heart beat faster")
        let end = last.boundaries.last ?? 0
        #expect(frame(end + 2).kind == .singing && frame(end + 2).position > 5.9)
        let out = frame(end + PlaybackPresentation.finalHold + 1)
        #expect(out.kind == .outro && out.current == "Closer Than Yesterday" && out.previous == "you make my heart beat faster")
        // It stays that way however long the track runs on.
        #expect(frame(end + 600).kind == .outro)
    }

    @Test func aTrackWithNoLyricsShowsItsCard() {
        let card = frame(30, [])
        #expect(card.kind == .untimed && card.current == "Closer Than Yesterday" && card.next == "Midnight Radio")
        // A track with no title still shows something.
        #expect(PlaybackPresentation.frame(lines: [], time: 3, enhanced: false, title: "", artist: "").current == "\u{266A}")
    }

    @Test func seekingLandsOnTheSameFrameAsPlayingThere() {
        // The decision depends only on the song and the time, so a seek, a pause or a fresh screen agree.
        for time in [2.0, 10.6, 17.8, 30.0, 45.2, 72.0, 98.0, 112.0] { #expect(frame(time) == frame(time)) }
        #expect(PlaybackPresentation.wordPosition(boundaries: [10, 11, 12], time: 9) == 0)
        #expect(PlaybackPresentation.wordPosition(boundaries: [10, 11, 12], time: 11.5) == 1.5)
        #expect(PlaybackPresentation.wordPosition(boundaries: [10, 11, 12], time: 99) < 2)
        #expect(PlaybackPresentation.wordPosition(boundaries: [], time: 1) == 0)
    }

    /// The window's account of where the music comes from, for every situation a listener can be in.
    @Test func whereTheMusicComesFrom() {
        typealias S = MusicSource
        #expect(S.resolve(linked: false, connected: false, problem: nil) == .demo)
        // Never asked for: a stale error must not surface.
        #expect(S.resolve(linked: false, connected: false, problem: .notPermitted) == .demo)
        #expect(S.resolve(linked: true, connected: false, problem: nil) == .connecting)
        #expect(S.resolve(linked: true, connected: true, problem: nil) == .live)
        // Spotify closed or stopped, before and after a first song: keep waiting, do not give up.
        #expect(S.resolve(linked: true, connected: false, problem: .notRunning) == .waiting)
        #expect(S.resolve(linked: true, connected: true, problem: .notRunning) == .waiting)
        // Things only the listener can put right.
        for problem in [SpotifyPlaybackError.notInstalled, .notPermitted, .unreadable("x")] {
            #expect(S.resolve(linked: true, connected: false, problem: problem) == .needsAttention)
            #expect(S.resolve(linked: true, connected: true, problem: problem) == .needsAttention)
            #expect(problem.localizedDescription.isEmpty == false)
        }
    }

    /// No style may draw an empty or near-empty screen in any state. This is the regression for the
    /// report that the player "completely vanished" during a long gap.
    @Test func noStyleEverVanishes() throws {
        let moments: [(String, [TimedLyricLine], Double)] = [
            ("1-intro-card", Self.song, 2.0), ("2-intro-count-in", Self.song, 10.6), ("3-singing", Self.song, 17.8),
            ("4-break", Self.song, 30.0), ("5-break-ending", Self.song, 45.2), ("6-unmarked-break", Self.song, 72.0),
            ("7-final-hold", Self.song, 98.0), ("8-outro", Self.song, 112.0), ("9-no-lyrics", [], 30.0)
        ]
        let output = ProcessInfo.processInfo.environment["LYRICLY_STATES_QA"].map { URL(fileURLWithPath: $0, isDirectory: true) }
        if let output { try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true) }
        for (name, lines, time) in moments {
            let now = frame(time, lines)
            for style in SceneStyle.allCases {
                // Ship and Fisheye take the shared decision only for a break; their other moments are unchanged.
                if style.usesLegacyStates, now.kind != .interlude, now.kind != .singing { continue }
                func image(current: String) throws -> CGImage {
                    let view = LyricSceneRenderer(style: style, palette: .roseNoir, atmosphere: .soft,
                        previous: now.previous, current: current, next: now.next,
                        activeWord: Int(now.position), wordPosition: now.position, phase: time, typography: .modern, density: .balanced,
                        typeScale: 1, trackTitle: "", trackArtist: "", trackProgress: time / 120,
                        trackIsPlaying: true, trackAlbum: "", trackArtworkURL: nil, isLarge: false, backdropPulse: 0.5,
                        playbackID: now.identity, trackPosition: time, wordBoundaries: now.boundaries,
                        frameDate: Date(timeIntervalSince1970: 1000 + time))
                        .frame(width: 640, height: 360)
                    let renderer = ImageRenderer(content: view)
                    renderer.scale = 1
                    return try #require(renderer.cgImage)
                }
                let shown = try image(current: now.current)
                if let output, let data = NSBitmapImageRep(cgImage: shown).representation(using: .png, properties: [:]) {
                    try data.write(to: output.appendingPathComponent("\(name)_\(style.rawValue).png"))
                }
                // What the style draws for this moment must differ, visibly, from what it draws with nothing to perform.
                let blank = try image(current: "")
                #expect(Self.difference(shown, blank) > 600, "\(style.rawValue) shows nothing at \(name)")
            }
        }
    }

    /// Number of pixels that differ clearly between two renders of the same size.
    private static func difference(_ a: CGImage, _ b: CGImage) -> Int {
        func bytes(_ image: CGImage) -> [UInt8] {
            var pixels = [UInt8](repeating: 0, count: image.width * image.height * 4)
            let context = CGContext(data: &pixels, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: image.width * 4,
                                    space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
            context?.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
            return pixels
        }
        let left = bytes(a), right = bytes(b)
        guard left.count == right.count else { return .max }
        var count = 0
        for index in stride(from: 0, to: left.count, by: 4) {
            let delta = abs(Int(left[index]) - Int(right[index])) + abs(Int(left[index + 1]) - Int(right[index + 1])) + abs(Int(left[index + 2]) - Int(right[index + 2]))
            if delta > 60 { count += 1 }
        }
        return count
    }

    /// A word-timed lyric marks a silence after almost every line. Ship and Fisheye read those literally:
    /// the screen blanked between lines and the lines above and below came up empty.
    @Test func theLegacyStylesTakeEverythingSungFromTheSharedFrame() {
        let lines: [TimedLyricLine] = [
            .init(timestamp: 10, text: "first line here", endTimestamp: 12), .init(timestamp: 12, text: ""),
            .init(timestamp: 12.6, text: "second line here", endTimestamp: 14.5), .init(timestamp: 14.5, text: ""),
            .init(timestamp: 15, text: "third line here", endTimestamp: 17), .init(timestamp: 17, text: "")
        ]
        // While the second line is sung, and in the marked silence after it, its neighbours are the sung lines.
        for time in [13.0, 14.7] {
            let frame = PlaybackPresentation.frame(lines: lines, time: time, enhanced: false, title: "T", artist: "A")
            #expect(frame.kind == .singing)
            #expect(frame.previous == "first line here")
            #expect(frame.current == "second line here")
            #expect(frame.next == "third line here")
            #expect(PlaybackPresentation.legacyStyleTakes(frame.kind, lyricsAvailable: true, holdingFinalLyric: false))
        }
        // Their own opening, held final word and no-lyrics card stay theirs.
        #expect(!PlaybackPresentation.legacyStyleTakes(.intro, lyricsAvailable: true, holdingFinalLyric: false))
        #expect(!PlaybackPresentation.legacyStyleTakes(.singing, lyricsAvailable: true, holdingFinalLyric: true))
        #expect(!PlaybackPresentation.legacyStyleTakes(.outro, lyricsAvailable: true, holdingFinalLyric: true))
        #expect(!PlaybackPresentation.legacyStyleTakes(.untimed, lyricsAvailable: false, holdingFinalLyric: false))
        #expect(PlaybackPresentation.legacyStyleTakes(.interlude, lyricsAvailable: true, holdingFinalLyric: false))
    }
}
