import AppKit
import SwiftUI
import ImageIO
import UniformTypeIdentifiers

@main struct RenderAfterglowQA {
    @MainActor static func main() throws {
        let directory = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let lines = [
            AfterglowLine(ordinal: 0, text: "let the room breathe.", boundaries: [0.9, 1.8, 2.7, 3.6, 4.9]),
            AfterglowLine(ordinal: 1, text: "stay a little longer.", boundaries: [4.9, 5.8, 6.7, 7.6, 9]),
            AfterglowLine(ordinal: 2, text: "we move like light.", boundaries: [9, 9.9, 10.8, 11.7, 13.15]),
            AfterglowLine(ordinal: 3, text: "into the afterglow.", boundaries: [13.15, 14.35, 15.55, 17.25], final: true)
        ]
        func save(_ image: CGImage, _ name: String) throws {
            guard let data = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else { fatalError("PNG") }
            try data.write(to: directory.appendingPathComponent(name + ".png"))
        }
        func renderer(_ name: String, time: Double, lines: [AfterglowLine] = lines,
                      size: CGSize = CGSize(width: 960, height: 540), settings: StudioSettings = StudioSettings(),
                      typography: StudioTypography = .modern, atmosphere: StudioAtmosphere = .soft,
                      palette: StudioPalette = .album, gap: Bool = false) throws -> CGImage {
            let active = lines.last { $0.boundaries.first! <= time && time < $0.boundaries.last! }
            let view = LyricSceneRenderer(style: .mercury, palette: palette, atmosphere: atmosphere,
                previous: "", current: gap ? "" : active?.text ?? "", next: "", activeWord: 1, wordPosition: 1.5,
                phase: 2, typography: typography, density: .balanced, typeScale: 1,
                trackTitle: "Afterglow", trackArtist: "Lyricly motion session", trackProgress: time / 20,
                trackIsPlaying: true, trackAlbum: "", trackArtworkURL: nil, isLarge: size.width > 1000,
                backdropPulse: 0.7, nextLyricTimestamp: time < 0.9 ? 0.9 : nil, trackPosition: time,
                settings: settings, afterglowLines: lines).frame(width: size.width, height: size.height)
            let renderer = ImageRenderer(content: view)
            renderer.scale = 1
            guard let image = renderer.cgImage else { fatalError("Native image render") }
            try save(image, name)
            return image
        }
        var board: [CGImage] = []
        for (name, time) in [("phrase", 3.5), ("handoff", 5.4), ("sweep", 9.5), ("unfurl", 13.75), ("final", 18.2), ("expired", 20.1)] {
            board.append(try renderer(name, time: time))
        }
        _ = try renderer("compact", time: 5.4, size: CGSize(width: 480, height: 270))
        _ = try renderer("live", time: 5.4, size: CGSize(width: 1440, height: 900))
        _ = try renderer("ultrawide", time: 5.4, size: CGSize(width: 1600, height: 675))
        _ = try renderer("narrow", time: 5.4, size: CGSize(width: 500, height: 760))
        _ = try renderer("intro", time: 0.2, gap: true)
        _ = try renderer("gap-release", time: 5.3, lines: [lines[0]], gap: true)
        _ = try renderer("gap", time: 8, lines: [lines[0]], gap: true)
        var still = StudioSettings(); still.motion = .still
        _ = try renderer("motion-off", time: 5.4, settings: still)
        var maximal = StudioSettings(); maximal.letterSpacing = .airy; maximal.letterCase = .uppercase; maximal.composition = .reading
        var checked = 0
        for text in ["Somewhere between the midnight radio and the morning light we found our way back home",
                     "तेरे दिल की बातें सुनूँ मेरे साथ चलो", "تم میرے ساتھ رہو", "हमें राह दिखा, stay with me", "stay 🌙 close ❤️"] {
            let words = text.split(whereSeparator: \.isWhitespace)
            let line = AfterglowLine(ordinal: 0, text: text, boundaries: (0...words.count).map { Double($0) * 0.8 })
            for typography in StudioTypography.allCases {
                let phrase = AfterglowScore.phrases(lines: [line], fullLine: true)[0]
                let painting = AfterglowPainting(words: phrase.words, typography: typography, density: .monumental,
                    scale: 1.392, palette: .album, settings: maximal)
                let bounds = painting.readingBounds
                guard bounds.minX >= 110, bounds.maxX <= 1170, bounds.minY >= 130, bounds.maxY <= 590 else { fatalError("Unsafe lyric bounds: \(text): \(bounds)") }
                _ = try renderer("shaping-\(checked)", time: 2.5, lines: [line], settings: maximal, typography: typography)
                checked += 1
            }
        }
        for palette in StudioPalette.allCases {
            _ = try renderer("palette-\(palette.rawValue)", time: 5.4, palette: palette)
        }
        guard let c = CGContext(data: nil, width: 1920, height: 1620, bitsPerComponent: 8, bytesPerRow: 0,
              space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { fatalError("Board") }
        for (index, image) in board.enumerated() {
            c.draw(image, in: CGRect(x: index % 2 * 960, y: (2 - index / 2) * 540, width: 960, height: 540))
        }
        try save(c.makeImage()!, "review")

        // Exercise the actual production painter, not the study implementation.
        let phrases = AfterglowScore.phrases(lines: lines)
        let paintings = phrases.map { AfterglowPainting(words: $0.words, typography: .modern, density: .balanced,
            scale: 1, palette: .album, settings: StudioSettings()) }
        // Review every authored flight using identities that naturally select
        // it. Nothing overrides the production scorer or the trajectory.
        let showcaseURL = directory.appendingPathComponent("departure-showcase.gif")
        guard let showcase = CGImageDestinationCreateWithURL(showcaseURL as CFURL, UTType.gif.identifier as CFString, 8 * 48, nil) else { fatalError("Showcase") }
        CGImageDestinationSetProperties(showcase, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]] as CFDictionary)
        var flightBoard: [CGImage] = []
        for gesture in [AfterglowGesture.wave, .split, .orbit, .sweep, .cascade, .recoil, .unfurl, .drift] {
            let sample = (0..<256).map { ordinal in
                AfterglowScore.phrases(lines: [AfterglowLine(ordinal: ordinal, text: "we move like light.", boundaries: [0, 0.6, 1.2, 1.8, 2.4])])[0]
            }.first { $0.gesture == gesture }!
            let painting = AfterglowPainting(words: sample.words, typography: .modern, density: .balanced,
                scale: 1, palette: .album, settings: StudioSettings())
            for frame in 0..<48 {
                let age = -0.3 + Double(frame) / 16
                let cg = CGContext(data: nil, width: 640, height: 360, bitsPerComponent: 8, bytesPerRow: 0,
                    space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
                cg.scaleBy(x: 0.5, y: 0.5)
                cg.setFillColor(NSColor(calibratedRed: 0.065, green: 0.035, blue: 0.045, alpha: 1).cgColor)
                cg.fill(CGRect(x: 0, y: 0, width: 1280, height: 720))
                AfterglowPainting.drawFrame(phrases: [sample], paintings: [painting], in: cg, time: sample.end + age, motion: 1)
                let image = cg.makeImage()!
                CGImageDestinationAddImage(showcase, image, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: 1.0 / 16]] as CFDictionary)
                if frame == 18 {
                    try save(image, "flight-\(gesture)")
                    flightBoard.append(image)
                }
            }
        }
        guard CGImageDestinationFinalize(showcase) else { fatalError("Showcase export") }
        let flightCanvas = CGContext(data: nil, width: 1920, height: 1080, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        for (index, image) in flightBoard.enumerated() {
            flightCanvas.draw(image, in: CGRect(x: index % 3 * 640, y: (2 - index / 3) * 360, width: 640, height: 360))
        }
        try save(flightCanvas.makeImage()!, "flights-review")
        // A reviewable motion sample uses the shared production painter.
        let previewURL = directory.appendingPathComponent("motion-preview.gif")
        guard let animation = CGImageDestinationCreateWithURL(previewURL as CFURL, UTType.gif.identifier as CFString, 96, nil) else { fatalError("Animation") }
        CGImageDestinationSetProperties(animation, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]] as CFDictionary)
        for frame in 0..<96 {
            let time = 3.6 + Double(frame) / 16
            let cg = CGContext(data: nil, width: 640, height: 360, bitsPerComponent: 8, bytesPerRow: 0,
                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
            cg.scaleBy(x: 0.5, y: 0.5)
            cg.setFillColor(NSColor(calibratedRed: 0.065, green: 0.035, blue: 0.045, alpha: 1).cgColor)
            cg.fill(CGRect(x: 0, y: 0, width: 1280, height: 720))
            AfterglowPainting.drawFrame(phrases: phrases, paintings: paintings, in: cg, time: time, motion: 1)
            CGImageDestinationAddImage(animation, cg.makeImage()!, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: 1.0 / 16]] as CFDictionary)
        }
        guard CGImageDestinationFinalize(animation) else { fatalError("Animation export") }
        // Inspect the final release directly too; the product holds its last
        // sung word during the outro while internal gaps retain finite light.
        for (name, time) in [("release-early", 17.55), ("release-peak", 18.2), ("release-fade", 19.1)] {
            let cg = CGContext(data: nil, width: 1280, height: 720, bitsPerComponent: 8, bytesPerRow: 0,
                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
            cg.setFillColor(NSColor(calibratedRed: 0.065, green: 0.035, blue: 0.045, alpha: 1).cgColor)
            cg.fill(CGRect(x: 0, y: 0, width: 1280, height: 720))
            AfterglowPainting.drawFrame(phrases: phrases, paintings: paintings, in: cg, time: time, motion: 1)
            try save(cg.makeImage()!, name)
        }
        func pixels(_ time: Double, motion: Double = 1) -> Data {
            let cg = CGContext(data: nil, width: 1280, height: 720, bitsPerComponent: 8, bytesPerRow: 0,
                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
            AfterglowPainting.drawFrame(phrases: phrases, paintings: paintings, in: cg, time: time, motion: motion)
            return cg.makeImage()!.dataProvider!.data! as Data
        }
        let paused = pixels(5.4)
        _ = pixels(18.2)
        guard pixels(5.4) == paused else { fatalError("Seek history changed pixels") }
        let transported = try JSONDecoder().decode([AfterglowLine].self, from: JSONEncoder().encode(lines))
        guard AfterglowScore.phrases(lines: transported) == phrases else { fatalError("Saver score differs") }
        guard pixels(20.1) == pixels(0), pixels(18.2, motion: 0) == pixels(0) else { fatalError("Stale/reduced-motion trail") }
        let started = Date()
        for index in 0..<120 { _ = pixels(Double(index) / 6) }
        print("PASS: source bounds, \(checked) multilingual/type samples, finite expiry, deterministic pause/seek, snapshot parity and motion-off")
        print("Cached production drawing benchmark (CPU bitmap, not live GPU): \(Date().timeIntervalSince(started) / 120 * 1000) ms/frame")
        print("Review: \(directory.appendingPathComponent("review.png").path)")
    }
}
