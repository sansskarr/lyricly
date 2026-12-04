import AppKit
import SwiftUI

@main struct RenderGapQA {
    @MainActor static func main() throws {
        let directory = URL(fileURLWithPath: CommandLine.arguments[1])
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        for style in SceneStyle.allCases {
        for (name, size, next, position, playing) in [
            ("intro-preview", CGSize(width: 720, height: 405), 32.0 as Double?, 9.0 as Double?, true),
            ("intro-live", CGSize(width: 1440, height: 900), 32.0 as Double?, 9.0 as Double?, true),
            ("paused-preview", CGSize(width: 720, height: 405), 32.0 as Double?, 9.0 as Double?, false),
            ("mid-song-gap", CGSize(width: 720, height: 405), nil as Double?, 75.0 as Double?, true),
            ("mid-song-paused", CGSize(width: 720, height: 405), nil as Double?, 75.0 as Double?, false),
            ("outro-preview", CGSize(width: 720, height: 405), nil as Double?, 189.0 as Double?, true)
        ] {
            let view = LyricSceneRenderer(
                style: style, palette: .album, atmosphere: .soft,
                previous: "", current: name == "outro-preview" ? "hold the final word" : "", next: "", activeWord: 3, wordPosition: 3.999,
                phase: 0, typography: .modern, density: .balanced, typeScale: 1,
                trackTitle: "Last Light", trackArtist: "Lyricly Session", trackProgress: 0.08,
                trackIsPlaying: playing, trackAlbum: "Listening Room", trackArtworkURL: nil,
                isLarge: name == "intro-live", backdropPulse: 0.6,
                nextLyricTimestamp: next, trackPosition: position, holdsFinalLyric: name == "outro-preview"
            )
            .frame(width: size.width, height: size.height)
            let renderer = ImageRenderer(content: view)
            renderer.scale = 2
            guard let image = renderer.cgImage,
                  let data = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else {
                throw NSError(domain: "GapQA", code: 1)
            }
            try data.write(to: directory.appendingPathComponent(style.rawValue + "-" + name + ".png"))
        }
        }
        print("Rendered six instrumental states for each scene")
    }
}
