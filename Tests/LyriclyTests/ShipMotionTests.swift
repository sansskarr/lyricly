import AppKit
import SwiftUI
import Testing
@testable import Lyricly

/// Ship has one thing to offer: a column of words that glides. These hold it to that, frame by frame.
@MainActor @Suite struct ShipMotionTests {
    /// Word-timed, and uneven on purpose: quick words, a long held word, a line that follows at once,
    /// a short pause and a long instrumental break.
    static let song: [TimedLyricLine] = {
        func line(_ start: Double, _ text: String, _ gaps: [Double]) -> TimedLyricLine {
            let words = text.split(separator: " ").map(String.init)
            var time = start
            var timed: [TimedLyricWord] = []
            for (index, word) in words.enumerated() {
                timed.append(TimedLyricWord(timestamp: time, text: word))
                time += gaps[index % gaps.count]
            }
            return TimedLyricLine(timestamp: start, text: text, words: timed)
        }
        return [
            line(10.0, "keep your heart open", [0.18, 0.22, 1.40, 0.60]),
            line(12.4, "let the night take us home", [0.15, 0.15, 0.90, 0.20, 0.25, 0.80]),
            line(14.9, "we drive until the morning comes", [0.35, 0.12, 0.12, 0.14, 1.10, 0.50]),
            line(18.0, "I am alone again tonight", [0.50, 0.20, 0.20, 0.60, 0.90]),
            line(41.0, "you make my heart beat faster", [0.16, 0.16, 0.16, 0.16, 0.16, 0.70]),
            line(43.2, "closer than yesterday", [0.40, 0.30, 1.20])
        ]
    }()

    static let frame = 1.0 / 60.0

    /// Where each word of the wall sits at `time`, in rows from the centre, keyed by when the word begins.
    private func rows(_ time: Double) -> [Double: Double] {
        let lines = PlaybackPresentation.wallWindow(lines: Self.song, time: time, enhanced: true)
        let wall = ShipWall(lines: lines)
        let focus = wall.focus(at: time)
        var result: [Double: Double] = [:]
        for (index, start) in wall.starts.enumerated() { result[start] = Double(index) - focus }
        return result
    }

    /// How the column moved before: in step with each word's own length.
    private func oldFocus(_ time: Double) -> Double {
        let sung = Self.song.indices.filter { Self.song[$0].timestamp <= time }
        guard let index = sung.last else { return 0 }
        let before = Self.song[..<index].reduce(0) { $0 + $1.text.split(separator: " ").count }
        let bounds = PlaybackPresentation.sungBoundaries(lines: Self.song, index: index, enhanced: true)
        return Double(before) + PlaybackPresentation.wordPosition(boundaries: bounds, time: time)
    }

    @Test func theColumnNeverSteps() {
        // Every frame from the first word to well past the last, the wall rebuilt each frame as the app does.
        var last = rows(10.0)
        var lastMove: Double?
        var worstMove = 0.0, worstChange = 0.0
        var step = 1
        while 10.0 + Double(step) * Self.frame < 52 {
            let time = 10.0 + Double(step) * Self.frame
            let now = rows(time)
            // The words near the centre, which are the ones on screen.
            let shared = now.keys.filter { last[$0] != nil && abs(now[$0]!) < 5 }
            #expect(!shared.isEmpty, "nothing carried over at \(time)")
            let moves = shared.map { now[$0]! - last[$0]! }
            if let first = moves.first {
                // The column moves as one: every word by the same amount.
                #expect(moves.allSatisfy { abs($0 - first) < 1e-9 }, "words moved apart at \(time)")
                worstMove = max(worstMove, abs(first))
                if let lastMove { worstChange = max(worstChange, abs(first - lastMove)) }
                lastMove = first
            }
            last = now
            step += 1
        }
        // At most a seventh of a row in one frame, even through the quickest words, and never a change of
        // speed of more than a fortieth of a row from one frame to the next.
        #expect(worstMove < 0.15, "largest move in a frame: \(worstMove) rows")
        #expect(worstChange < 0.025, "largest change of speed in a frame: \(worstChange) rows")

        // The same song the way the column used to move, for the record.
        var oldMove = 0.0, oldChange = 0.0
        var before = oldFocus(10.0), beforeMove: Double?
        for step in 1..<Int(42 / Self.frame) {
            let time = 10.0 + Double(step) * Self.frame
            let focus = oldFocus(time)
            let move = focus - before
            oldMove = max(oldMove, abs(move))
            if let beforeMove { oldChange = max(oldChange, abs(move - beforeMove)) }
            beforeMove = move
            before = focus
        }
        print(String(format: "ship motion: move per frame %.3f rows (was %.3f), change of speed per frame %.4f rows (was %.4f)",
                     worstMove, oldMove, worstChange, oldChange))
        #expect(worstChange < oldChange / 3)
    }

    @Test func thePlaneSlidesFromWordToWord() {
        var last: Double?
        var widest = 0.0
        var resting = 0, frames = 0
        for step in 0..<Int(42 / Self.frame) {
            let time = 10.0 + Double(step) * Self.frame
            let wall = ShipWall(lines: PlaybackPresentation.wallWindow(lines: Self.song, time: time, enhanced: true))
            // Measured against the column, so the wall being rebuilt does not matter.
            let lens = wall.lens(at: time)
            let lean = lens - wall.focus(at: time)
            // It is never far from the centre, and it never crosses from one word to the next in a frame or two.
            widest = max(widest, abs(lean))
            if let last { #expect(abs(lean - last) < 0.25, "the plane jumped at \(time)") }
            last = lean
            frames += 1
            if abs(lens - lens.rounded()) < 0.06 { resting += 1 }
        }
        #expect(widest < 0.8, "the plane strayed \(widest) rows from the centre")
        // Most of the time it is resting squarely on one word, even in a song with runs of quick words.
        #expect(Double(resting) / Double(frames) > 0.75, "the plane rests on a word in only \(resting) of \(frames) frames")
    }

    @Test func aHeldWordIsReachedAndHeld() {
        // "open" begins at 11.80 and nothing follows until 12.40: half a second in, the column rests on it.
        let wall = ShipWall(lines: PlaybackPresentation.wallWindow(lines: Self.song, time: 12.35, enhanced: true))
        let index = try! #require(wall.starts.firstIndex(of: 11.8))
        #expect(wall.words[index] == "open")
        #expect(abs(wall.focus(at: 12.3) - Double(index)) < 0.03)
        #expect(abs(wall.lens(at: 12.3) - Double(index)) < 0.01)
        // And a break is counted in with the song's marks, then the next verse follows on without a seam.
        let waiting = ShipWall(lines: PlaybackPresentation.wallWindow(lines: Self.song, time: 30, enhanced: true))
        #expect(waiting.words.contains("\u{25CF}"))
        #expect(waiting.words.contains("tonight"))
        #expect(waiting.words.contains("you"))
        #expect(zip(waiting.starts, waiting.starts.dropFirst()).allSatisfy { $1 > $0 }, "the wall is out of order")
    }

    @Test func withoutTheWiderSongItStillPerforms() {
        // A frame's three lines alone: the word being sung is at the centre and lit.
        let bounds = [20.0, 20.5, 21.0, 21.5, 22.0]
        let (wall, time) = ShipWall.resolve(lines: nil, previous: "the room is listening", current: "keep your heart open",
                                            next: "we found each other", boundaries: bounds, wordPosition: 2.8, time: 21.4)
        #expect(wall.words.count == 10)
        #expect(abs(wall.focus(at: time) - 5) < 0.06)
        #expect(abs(wall.lens(at: time) - 5) < 0.06)
        // No clock at all, as on the card for a track with no lyrics: its first word is already there.
        let (card, at) = ShipWall.resolve(lines: nil, previous: "", current: "Closer Than Yesterday", next: "Midnight Radio",
                                          boundaries: nil, wordPosition: 0, time: nil)
        #expect(abs(card.focus(at: at)) < 0.01)
        #expect(abs(card.lens(at: at)) < 0.01)
        // A window that does not hold the line on screen is not used.
        let stale = [AfterglowLine(ordinal: 0, text: "something else", boundaries: [1, 2, 3])]
        let (local, _) = ShipWall.resolve(lines: stale, previous: "", current: "keep your heart open", next: "",
                                          boundaries: bounds, wordPosition: 0, time: 20.2)
        #expect(local.words == ["keep", "your", "heart", "open"])
    }

    @Test func theClockIsCorrectedWithoutAStep() {
        // A reading that moves the clock by 40 ms: nothing at first, half of it by half a second, all of it by one.
        #expect(PlaybackPresentation.slewRemaining(0.04, age: 0) == 0.04)
        #expect(abs(PlaybackPresentation.slewRemaining(0.04, age: 0.5) - 0.02) < 1e-9)
        #expect(PlaybackPresentation.slewRemaining(0.04, age: 1) == 0)
        #expect(PlaybackPresentation.slewRemaining(0.04, age: 9) == 0)
        #expect(PlaybackPresentation.slewRemaining(.nan, age: 0.2) == 0)
        // Never more than a few percent off true speed while it does so.
        var last = PlaybackPresentation.slewRemaining(0.04, age: 0)
        for step in 1...60 {
            let now = PlaybackPresentation.slewRemaining(0.04, age: Double(step) / 60)
            #expect(abs(now - last) < 0.0011)
            last = now
        }
    }

    /// `LYRICLY_SHIP_SHEET=<folder>` renders Ship through a quick run of words and a line change, for looking at.
    @Test func shipSheet() throws {
        guard let folder = ProcessInfo.processInfo.environment["LYRICLY_SHIP_SHEET"] else { return }
        let directory = URL(fileURLWithPath: folder)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let times = ProcessInfo.processInfo.environment["LYRICLY_SHIP_TIMES"]?.split(separator: ",").compactMap { Double($0) }
            ?? stride(from: 12.20, through: 13.60, by: 0.10).map { $0 }
        for (number, time) in times.enumerated() {
            let now = PlaybackPresentation.frame(lines: Self.song, time: time, enhanced: true, title: "Closer", artist: "Radio")
            let view = LyricSceneRenderer(style: .ship, palette: .album, atmosphere: .soft,
                previous: now.previous, current: now.current, next: now.next,
                activeWord: Int(now.position), wordPosition: now.position, phase: time, typography: .modern, density: .balanced,
                typeScale: 1, trackTitle: "Closer Than Yesterday", trackArtist: "Midnight Radio", trackProgress: 0.4,
                trackIsPlaying: true, trackAlbum: "Demo", trackArtworkURL: nil, isLarge: true, backdropPulse: 0.5,
                playbackID: "ship|0|\(now.identity)", trackPosition: time, wordBoundaries: now.boundaries,
                frameDate: Date(timeIntervalSince1970: 1000), settings: StudioSettings().normalized,
                afterglowLines: PlaybackPresentation.wallWindow(lines: Self.song, time: time, enhanced: true),
                showsTrackIdentity: false)
                .frame(width: 960, height: 600)
            let renderer = ImageRenderer(content: view)
            renderer.scale = 1
            let image = try #require(renderer.cgImage)
            let data = try #require(NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]))
            try data.write(to: directory.appendingPathComponent(String(format: "ship-%02d-%.2f.png", number, time)))
        }
    }
}
