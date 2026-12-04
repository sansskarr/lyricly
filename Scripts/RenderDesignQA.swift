import SwiftUI
import AppKit

/// Deterministic composition checks, independent of live Spotify and window capture.
@main
struct RenderDesignQA {
    @MainActor static func main() throws {
        let directory = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let cases: [(String, CGFloat, CGFloat, String, StudioTypography, CGFloat)] = [
            ("y2k-preview", 660, 371.25, "stay here a little longer", .modern, 1),
            ("y2k-live", 1440, 900, "the night is still ours", .mono, 1),
            ("y2k-long-line", 660, 371.25, "Somewhere between the midnight radio and the morning light we found our way back home", .editorial, 1.18),
            ("y2k-narrow", 600, 700, "let the room breathe", .rounded, 1)
        ]
        for (name, width, height, line, typography, scale) in cases {
            let view = RetroPlayerScene(previous: "closer than yesterday", current: line, next: "the light knows the way home", activeWord: 2,
                                        phase: 1, title: "Closer Than Yesterday", artist: "Midnight Radio", progress: 0.42,
                                        playing: true, typography: typography, typeScale: scale)
                .frame(width: width, height: height)
            let renderer = ImageRenderer(content: view)
            renderer.scale = 2
            guard let image = renderer.cgImage else { fatalError("No rendered image: \(name)") }
            let bitmap = NSBitmapImageRep(cgImage: image)
            guard let data = bitmap.representation(using: .png, properties: [:]) else { fatalError("No PNG: \(name)") }
            try data.write(to: directory.appendingPathComponent(name + ".png"))
            print("Rendered \(name): \(width) × \(height)")
        }
    }
}
