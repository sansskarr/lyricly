import AppKit
import SwiftUI
import Testing
@testable import Lyricly

/// A look at every style with lyrics that try to break it: short and long, English and Hindi, in every
/// font the style offers. `LYRICLY_QA=<folder>` writes the pictures and a table of which ones put lyric
/// ink against the edge of the frame. Without it, a smaller pass runs as a test: nothing may crash, and
/// every style must draw something for a Hindi line.
@MainActor struct LyricQATests {
    static let lines: [(name: String, previous: String, current: String, next: String)] = [
        ("en-short", "the room is listening", "Hold on", "we found each other"),
        ("en-long", "I never thought that I would find a way", "I don't wanna be the one who's waiting in the rain for you tonight", "and every little thing you said to me comes back"),
        ("en-words", "nothing", "Unbelievably extraordinary misunderstandings everywhere", "always"),
        ("hi-short", "ये रातें ये मौसम", "तुम ही हो", "अब तुम ही हो"),
        ("hi-long", "कभी कभी मेरे दिल में ख़याल आता है", "मैं तेरा इंतज़ार करता रहूँगा हर एक पल हर एक रात यूँ ही", "के जैसे तुझको बनाया गया है मेरे लिए"),
        ("mixed", "dil se re", "Dil से re baby तेरे बिना I can't breathe", "ओ साथी रे")
    ]

    static func render(_ style: SceneStyle, font: StudioTypography, line: (name: String, previous: String, current: String, next: String),
                       current: String? = nil, size: CGSize, end: Bool) throws -> CGImage {
        let text = current ?? line.current
        let words = max(1, line.current.split(separator: " ").count)
        let bounds = (0...words).map { 10 + Double($0) }
        let time = end ? 10 + Double(words) - 0.05 : 10 + Double(words) / 2 + 0.6
        let position = min(Double(words) - 0.001, max(0, time - 10))
        // `LYRICLY_QA_SCALE` and `LYRICLY_QA_UPPER` try the listener's own settings: larger lettering, capitals.
        var settings = StudioSettings()
        if let scale = ProcessInfo.processInfo.environment["LYRICLY_QA_SCALE"].flatMap(Double.init) { settings.textScale = scale }
        if ProcessInfo.processInfo.environment["LYRICLY_QA_UPPER"] != nil { settings.letterCase = .uppercase }
        let view = LyricSceneRenderer(style: style, palette: .album, atmosphere: .soft,
            previous: line.previous, current: text, next: line.next,
            activeWord: Int(position), wordPosition: position, phase: time, typography: font, density: .balanced,
            typeScale: 1, trackTitle: "Tum Hi Ho", trackArtist: "Arijit Singh", trackProgress: 0.4,
            trackIsPlaying: true, trackAlbum: "Aashiqui 2", trackArtworkURL: nil, isLarge: true, backdropPulse: 0.5,
            playbackID: "qa|0|line-4", trackPosition: time, wordBoundaries: text == line.current ? bounds : [10, 10.5],
            frameDate: Date(timeIntervalSince1970: 1000), settings: settings.normalized, showsTrackIdentity: false)
            .frame(width: size.width, height: size.height)
        let renderer = ImageRenderer(content: view)
        renderer.scale = 1
        return try #require(renderer.cgImage)
    }

    static func bytes(_ image: CGImage) -> [UInt8] {
        var pixels = [UInt8](repeating: 0, count: image.width * image.height * 4)
        let context = CGContext(data: &pixels, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: image.width * 4,
                                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        context?.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        return pixels
    }

    /// Which edges of the frame the lyric reaches: the pixels that differ from the same picture with a
    /// one-letter lyric, counted along each border. Also the share of the frame the lyric changes.
    static func reach(_ shown: CGImage, _ blank: CGImage) -> (edges: String, share: Double) {
        let a = bytes(shown), b = bytes(blank)
        let w = shown.width, h = shown.height
        guard a.count == b.count else { return ("?", 0) }
        func differs(_ x: Int, _ y: Int) -> Bool {
            let i = (y * w + x) * 4
            return abs(Int(a[i]) - Int(b[i])) + abs(Int(a[i + 1]) - Int(b[i + 1])) + abs(Int(a[i + 2]) - Int(b[i + 2])) > 60
        }
        var left = 0, right = 0, top = 0, bottom = 0, all = 0
        for y in 0..<h {
            for x in 0..<w where differs(x, y) {
                all += 1
                if x < 3 { left += 1 }
                if x >= w - 3 { right += 1 }
                if y < 3 { top += 1 }
                if y >= h - 3 { bottom += 1 }
            }
        }
        var edges = ""
        if left > 6 { edges += "L" }
        if right > 6 { edges += "R" }
        if top > 6 { edges += "T" }
        if bottom > 6 { edges += "B" }
        return (edges, Double(all) / Double(w * h))
    }

    @Test func everyStyleSurvivesHardLyrics() throws {
        let folder = ProcessInfo.processInfo.environment["LYRICLY_QA"].map { URL(fileURLWithPath: $0, isDirectory: true) }
        let only = ProcessInfo.processInfo.environment["LYRICLY_QA_STYLES"]?.split(separator: ",").map(String.init)
        if let folder { try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true) }
        var table = "style\tfont\tline\tmoment\tedges\tshare\n"
        // `LYRICLY_QA_SIZE=WxH` tries another window; `LYRICLY_QA_LINES=a,b` keeps to some of the lyrics.
        var size = CGSize(width: 960, height: 600)
        if let parts = ProcessInfo.processInfo.environment["LYRICLY_QA_SIZE"]?.split(separator: "x").compactMap({ Double($0) }), parts.count == 2 {
            size = CGSize(width: parts[0], height: parts[1])
        }
        let chosen = ProcessInfo.processInfo.environment["LYRICLY_QA_LINES"]?.split(separator: ",").map(String.init)
        for style in SceneStyle.allCases where only?.contains(style.rawValue) ?? true {
            let fonts = folder == nil ? [StudioTypography.modern] : (style.options.fonts.isEmpty ? [.modern] : style.options.fonts)
            for font in fonts {
                for line in Self.lines where (folder != nil || line.name == "hi-long" || line.name == "en-long") && (chosen?.contains(line.name) ?? true) {
                    for end in (folder == nil ? [true] : [false, true]) {
                        let shown = try Self.render(style, font: font, line: line, size: size, end: end)
                        guard let folder else {
                            let blank = try Self.render(style, font: font, line: line, current: "", size: size, end: end)
                            #expect(Self.reach(shown, blank).share > 0.0015, "\(style.rawValue) draws nothing for \(line.name)")
                            continue
                        }
                        let blank = try Self.render(style, font: font, line: line, current: "a", size: size, end: end)
                        let found = Self.reach(shown, blank)
                        table += "\(style.rawValue)\t\(font.rawValue)\t\(line.name)\t\(end ? "end" : "mid")\t\(found.edges.isEmpty ? "-" : found.edges)\t\(String(format: "%.3f", found.share))\n"
                        let name = "\(style.rawValue)_\(font.rawValue)_\(line.name)_\(end ? "end" : "mid").png"
                        try NSBitmapImageRep(cgImage: shown).representation(using: .png, properties: [:])?.write(to: folder.appendingPathComponent(name))
                    }
                }
            }
        }
        if let folder { try table.write(to: folder.appendingPathComponent("edges.tsv"), atomically: true, encoding: .utf8) }
    }
}
