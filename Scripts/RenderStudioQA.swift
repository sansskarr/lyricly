import SwiftUI
import AppKit

/// Deterministic shared-renderer matrix. Uses original fixture lyrics, no
/// Spotify, remote artwork, or live playback; screenshots remain reproducible.
@main struct RenderStudioQA {
    @MainActor static func main() throws {
        let directory = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        var count = 0
        var paletteImages: [CGImage] = []
        var atmosphereImages: [CGImage] = []
        func render(_ name: String, style: SceneStyle = .visual, palette: StudioPalette = .roseNoir,
                    typography: StudioTypography = .modern, density: StudioDensity = .balanced,
                    atmosphere: StudioAtmosphere = .soft, settings: StudioSettings = StudioSettings(),
                    line: String = "keep your heart open", size: CGSize = CGSize(width: 720, height: 405)) throws -> CGImage {
            let words = line.split(whereSeparator: \.isWhitespace)
            let view = LyricSceneRenderer(style: style, palette: palette, atmosphere: atmosphere,
                previous: "the room is listening", current: line, next: "stay beside the morning light",
                activeWord: 2, wordPosition: 2.45, phase: 2, typography: typography, density: density,
                typeScale: density.scale, trackTitle: "Studio Session", trackArtist: "Lyricly", trackProgress: 0.42,
                trackIsPlaying: false, trackAlbum: "Studio", trackArtworkURL: nil, isLarge: size.width > 1000,
                backdropPulse: 0.6, playbackID: "studio-qa", trackPosition: 2.45,
                wordBoundaries: (0...words.count).map(Double.init), frameDate: Date(timeIntervalSince1970: 100), settings: settings)
                .frame(width: size.width, height: size.height)
            let renderer = ImageRenderer(content: view)
            renderer.scale = 1
            guard let image = renderer.cgImage,
                  let data = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else {
                throw NSError(domain: "StudioQA", code: 1)
            }
            try data.write(to: directory.appendingPathComponent(name + ".png"))
            count += 1
            return image
        }
        func board(_ name: String, images: [CGImage], columns: Int) throws {
            let rows = (images.count + columns - 1) / columns
            guard let context = CGContext(data: nil, width: 720 * columns, height: 405 * rows,
                bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { fatalError("Board context") }
            for (index, image) in images.enumerated() {
                context.draw(image, in: CGRect(x: (index % columns) * 720, y: (rows - 1 - index / columns) * 405, width: 720, height: 405))
            }
            guard let image = context.makeImage(), let data = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else { fatalError("Board image") }
            try data.write(to: directory.appendingPathComponent(name + ".png"))
        }
        _ = try render("visual-desktop", size:CGSize(width:1440,height:900))
        _ = try render("visual-ultrawide", size:CGSize(width:1720,height:720))
        _ = try render("visual-compact", size:CGSize(width:360,height:240))
        for palette in StudioPalette.allCases {
            for style in SceneStyle.allCases {
                let image = try render("palette-\(palette.rawValue)-\(style.rawValue)", style: style, palette: palette)
                if style == .visual { paletteImages.append(image) }
            }
        }
        for typography in StudioTypography.allCases {
            for density in StudioDensity.allCases {
                _ = try render("type-\(typography.rawValue)-\(density.rawValue)", typography: typography, density: density)
            }
        }
        for atmosphere in StudioAtmosphere.allCases {
            let image = try render("atmosphere-\(atmosphere.rawValue)", atmosphere: atmosphere)
            atmosphereImages.append(image)
            _ = try render("afterglow-\(atmosphere.rawValue)", style: .mercury, palette: .deepSea, atmosphere: atmosphere)
        }
        for background in StudioBackground.allCases {
            var settings = StudioSettings()
            settings.background = background
            _ = try render("background-\(background.rawValue)", palette: .electric, settings: settings)
        }
        // Check rendered pixels, not just the bound slider value. Fallback art
        // must also differ from the selected palette when no cover is available.
        for style in SceneStyle.allCases {
            for palette in [StudioPalette.album, .electric, .monochrome] {
                var settings = StudioSettings()
                settings.colourStrength = 0
                let quiet = try render("blend-\(palette.rawValue)-\(style.rawValue)-0", style: style, palette: palette, settings: settings)
                settings.colourStrength = 1
                let full = try render("blend-\(palette.rawValue)-\(style.rawValue)-100", style: style, palette: palette, settings: settings)
                let a = NSBitmapImageRep(cgImage: quiet), b = NSBitmapImageRep(cgImage: full)
                var difference = 0.0
                for y in stride(from: 20, to: 385, by: 12) {
                    for x in stride(from: 20, to: 700, by: 12) {
                        guard let ac = a.colorAt(x: x, y: y)?.usingColorSpace(.deviceRGB),
                              let bc = b.colorAt(x: x, y: y)?.usingColorSpace(.deviceRGB) else { continue }
                        difference += abs(ac.redComponent - bc.redComponent) + abs(ac.greenComponent - bc.greenComponent) + abs(ac.blueComponent - bc.blueComponent)
                    }
                }
                guard difference > 5 else { throw NSError(domain: "StudioQA-InertBlend-\(palette.rawValue)-\(style.rawValue)", code: 2) }
                print("PASS: \(palette.rawValue)/\(style.rawValue) blend changes rendered pixels")
            }
        }
        var maximal = StudioSettings()
        maximal.textScale = 1.2
        maximal.letterSpacing = .airy
        maximal.letterCase = .uppercase
        for style in SceneStyle.allCases {
            _ = try render("long-\(style.rawValue)", style: style, typography: .editorial, density: .monumental, settings: maximal,
                           line: "Somewhere between the midnight radio and the morning light we found our way back home")
        }
        for line in ["तेरे दिल की बातें सुनूँ", "تم میرے ساتھ رہو"] {
            _ = try render("shaping-\(count)", typography: .editorial, settings: maximal, line: line)
        }
        maximal.composition = .reading
        _ = try render("reading-preview", typography: .editorial, settings: maximal)
        _ = try render("reading-live", typography: .editorial, settings: maximal, size: CGSize(width: 1440, height: 900))
        _ = try render("reading-long", typography: .mono, settings: maximal,
                       line: "Somewhere between the midnight radio and the morning light we found our way back home")
        _ = try render("narrow", typography: .rounded, settings: maximal, size: CGSize(width: 500, height: 760))
        try board("palettes", images: paletteImages, columns: 2)
        try board("atmospheres", images: atmosphereImages, columns: 2)
        print("Rendered \(count) customization compositions and two comparison boards")
    }
}
