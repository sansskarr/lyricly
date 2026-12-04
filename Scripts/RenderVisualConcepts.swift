import SwiftUI
import AppKit

/// Renders the three candidate directions for Visual on two covers, for an owner decision.
/// Usage: VisualConcepts <output-directory> [cover-image ...]
@main struct RenderVisualConcepts {
    @MainActor static func main() throws {
        let directory = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let covers: [(String, URL?)] = [("demo", nil)] + CommandLine.arguments.dropFirst(2).enumerated().map { ("cover\($0.offset + 1)", URL(fileURLWithPath: $0.element)) }

        func image<V: View>(_ view: V) throws -> CGImage {
            let renderer = ImageRenderer(content: view)
            renderer.scale = 1
            guard let image = renderer.cgImage else { throw NSError(domain: "Concepts", code: 1) }
            return image
        }
        func save(_ image: CGImage, _ name: String) throws {
            guard let data = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else { throw NSError(domain: "Concepts", code: 2) }
            try data.write(to: directory.appendingPathComponent(name + ".png"))
            print("Rendered \(name)")
        }

        let line = "let the night take us home"
        let words = line.split(separator: " ")
        let boundaries = (0...words.count).map { Double($0) * 0.55 }
        for (label, url) in covers {
            let backdrop = try image(LivingArtwork(url: url, phase: 40).frame(width: 1200, height: 675))
            let cover: CGImage
            if let url, let loaded = NSImage(contentsOf: url)?.cgImage(forProposedRect: nil, context: nil, hints: nil) { cover = loaded }
            else { cover = try image(DemoCover().frame(width: 600, height: 600)) }
            for (moment, position) in [("mid", 3.5), ("end", 5.6)] {
                let clock = SongClock(playbackTime: position * 0.55, boundaries: boundaries, wordPosition: position, activeWord: Int(position))
                let input = ConceptInput(previous: "keep your heart open", current: line, next: "we drive until the morning comes",
                                         clock: clock, activeWord: Int(position), backdrop: backdrop, cover: cover,
                                         title: "Closer Than Yesterday", artist: "Midnight Radio")
                try save(image(GlassConcept(input: input)), "glass-\(label)-\(moment)")
                try save(image(PosterConcept(input: input)), "poster-\(label)-\(moment)")
                try save(image(CoverConcept(input: input)), "cover-\(label)-\(moment)")
            }
        }
    }
}
