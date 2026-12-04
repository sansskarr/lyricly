import AppKit
import SwiftUI
import Testing
@testable import Lyricly

/// Styles drawn as a kept still layer plus a moving layer must look exactly as they did drawn whole.
/// `LYRICLY_LAYER_QA=<folder>` writes the frames, so two builds can be compared picture by picture;
/// `LYRICLY_LAYER_STYLES=a,b` and `LYRICLY_LAYER_MOMENTS=10.2,18.6` choose which.
@MainActor struct LayeredSceneTests {
    static func frame(_ style: SceneStyle, time: Double, palette: StudioPalette = .album, line: String = "keep your heart open tonight") throws -> CGImage {
        // `LYRICLY_LAYER_LINE` and `LYRICLY_LAYER_ID` put another lyric, or another line of the song, in the picture.
        let line = ProcessInfo.processInfo.environment["LYRICLY_LAYER_LINE"] ?? line
        let identity = ProcessInfo.processInfo.environment["LYRICLY_LAYER_ID"] ?? "layers|0|4"
        let words = line.split(separator: " ").count
        let bounds = (0...words).map { 10 + Double($0) }
        let position = min(Double(words) - 0.001, max(0, time - 10))
        let view = LyricSceneRenderer(style: style, palette: palette, atmosphere: .soft,
            previous: "the room is listening", current: line, next: "we found each other",
            activeWord: Int(position), wordPosition: position, phase: time, typography: .modern, density: .balanced,
            typeScale: 1, trackTitle: "Closer Than Yesterday", trackArtist: "Midnight Radio", trackProgress: 0.4,
            trackIsPlaying: true, trackAlbum: "Demo", trackArtworkURL: ProcessInfo.processInfo.environment["LYRICLY_LAYER_COVER"].map { URL(fileURLWithPath: $0) }, isLarge: false, backdropPulse: 0.5,
            playbackID: identity, trackPosition: time, wordBoundaries: bounds,
            frameDate: Date(timeIntervalSince1970: 1000))
            .frame(width: 960, height: 540)
        let renderer = ImageRenderer(content: view)
        renderer.scale = 1
        return try #require(renderer.cgImage)
    }

    /// Moments chosen to catch flaps at rest, mid-fall, mid-landing, and with several words in flight.
    static let moments: [Double] = [9.5, 10.0, 10.03, 10.06, 10.1, 10.16, 10.24, 10.4, 11.02, 11.09, 11.2, 12.05, 12.5, 13.01, 13.12, 14.9]

    @Test func writesFramesForComparison() throws {
        guard let folder = ProcessInfo.processInfo.environment["LYRICLY_LAYER_QA"] else { return }
        let output = URL(fileURLWithPath: folder, isDirectory: true)
        try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
        let styles = (ProcessInfo.processInfo.environment["LYRICLY_LAYER_STYLES"] ?? "flap").split(separator: ",").compactMap { SceneStyle(rawValue: String($0)) }
        for style in styles {
            let chosen = ProcessInfo.processInfo.environment["LYRICLY_LAYER_MOMENTS"]?.split(separator: ",").compactMap { Double($0) }
            for (index, time) in (chosen ?? Self.moments).enumerated() {
                for (name, palette, line) in [("a", StudioPalette.album, "keep your heart open tonight"), ("b", .electric, "● ● ●"),
                                              ("c", .amber, "we could run until the morning comes and never look back")] {
                    let image = try Self.frame(style, time: time, palette: palette, line: line)
                    try NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])?
                        .write(to: output.appendingPathComponent(String(format: "%@_%@_%02d.png", style.rawValue, name, index)))
                }
            }
        }
    }

    /// The still layer may only depend on where flaps have landed, never on the time within a flip.

    /// The still layer may only depend on where flaps have landed, never on the time within a flip.
    @Test func aBoardAtRestIsTheSameDescriptionFromFrameToFrame() {
        let flaps: [Int: FlapBoardPainter.Flap] = [0: .init(shown: 2, progress: 0.4, total: 3, lit: false), 1: .init(shown: 3, progress: 0, total: 3, lit: true)]
        let early = FlapBoardPainter(current: "ab", palette: .album, trackTitle: "T", trackArtist: "A", flaps: flaps, focusRow: 0)
        var later = early
        later.flaps[0]?.progress = 0.9
        #expect(early != later)
        #expect(early.atRest == later.atRest)
        later.flaps[0] = .init(shown: 3, progress: 0, total: 3, lit: false)
        #expect(early.atRest != later.atRest)
        #expect(FlapBoardPainter.plan(for: "keep your heart open").cells.count == 17)
        #expect(FlapBoardPainter.plan(for: "").cells.isEmpty)
    }
}
