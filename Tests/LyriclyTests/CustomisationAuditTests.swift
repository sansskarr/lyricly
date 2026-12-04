import AppKit
import SwiftUI
import Testing
@testable import Lyricly

/// Measures what every customisation option really does to every style. An option that changes nothing
/// must not be offered for that style. Set `LYRICLY_CONTROLS_QA=<folder>` to write the table and the sheets.
@MainActor struct CustomisationAuditTests {
    struct Look {
        var palette: StudioPalette = .album
        var typography: StudioTypography = .modern
        var density: StudioDensity = .balanced
        var atmosphere: StudioAtmosphere = .soft
        var settings = StudioSettings()
    }

    static func render(_ style: SceneStyle, _ look: Look, width: CGFloat = 640) throws -> CGImage {
        let view = LyricSceneRenderer(style: style, palette: look.palette, atmosphere: look.atmosphere,
            previous: "the room is listening", current: "keep your heart open tonight", next: "we found each other",
            activeWord: 2, wordPosition: 2.5, phase: 3, typography: look.typography, density: look.density,
            typeScale: look.density.scale, trackTitle: "Closer Than Yesterday", trackArtist: "Midnight Radio", trackProgress: 0.4,
            trackIsPlaying: true, trackAlbum: "Demo", trackArtworkURL: nil, isLarge: false, backdropPulse: 0.5,
            playbackID: "audit|0|4", trackPosition: 12.5, wordBoundaries: [10, 11, 12, 13, 14, 15],
            frameDate: Date(timeIntervalSince1970: 1000), settings: look.settings)
            .frame(width: width, height: width * 9 / 16)
        let renderer = ImageRenderer(content: view)
        renderer.scale = 1
        return try #require(renderer.cgImage)
    }

    static func changed(_ a: CGImage, _ b: CGImage) -> Int {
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
        for i in stride(from: 0, to: left.count, by: 4)
            where abs(Int(left[i]) - Int(right[i])) + abs(Int(left[i + 1]) - Int(right[i + 1])) + abs(Int(left[i + 2]) - Int(right[i + 2])) > 24 { count += 1 }
        return count
    }

    static var variations: [(String, (inout Look) -> Void)] {
        var list: [(String, (inout Look) -> Void)] = []
        for palette in StudioPalette.allCases where palette != .album { list.append(("palette:\(palette.rawValue)", { $0.palette = palette })) }
        for face in StudioTypography.allCases where face != .modern { list.append(("font:\(face.rawValue)", { $0.typography = face })) }
        list.append(("density:compact", { $0.density = .compact }))
        list.append(("density:monumental", { $0.density = .monumental }))
        list.append(("size:80", { $0.settings.textScale = 0.8 }))
        list.append(("size:120", { $0.settings.textScale = 1.2 }))
        list.append(("spacing:tight", { $0.settings.letterSpacing = .tight }))
        list.append(("spacing:airy", { $0.settings.letterSpacing = .airy }))
        list.append(("case:upper", { $0.settings.letterCase = .uppercase }))
        list.append(("layout:reading", { $0.settings.composition = .reading }))
        list.append(("highlight:none", { $0.settings.wordHighlight = .none }))
        list.append(("highlight:colour", { $0.settings.wordHighlight = .colour }))
        list.append(("highlight:glow", { $0.settings.wordHighlight = .glow }))
        list.append(("background:wash", { $0.settings.background = .wash }))
        list.append(("background:ink", { $0.settings.background = .ink }))
        list.append(("colourStrength:20", { $0.settings.colourStrength = 0.2 }))
        list.append(("motion:still", { $0.settings.motion = .still }))
        list.append(("motion:gentle", { $0.settings.motion = .gentle }))
        for mood in StudioAtmosphere.allCases where mood != .soft { list.append(("lighting:\(mood.rawValue)", { $0.atmosphere = mood })) }
        list.append(("lightingStrength:0", { $0.settings.atmosphereStrength = 0 }))
        return list
    }

    /// Whether a style's sidebar offers the option a variation stands for. Nil where one frame cannot judge
    /// (stillness shows only over time) or where the option was retired on purpose.
    static func offered(_ name: String, by style: SceneStyle) -> Bool? {
        let offer = style.options
        let parts = name.split(separator: ":").map(String.init)
        switch parts[0] {
        case "palette":
            guard let palette = StudioPalette(rawValue: parts[1]) else { return nil }
            // Rose Noir is left out of the rooms on purpose: their own colour is already rose, and the two
            // differ by a shade no one would choose between.
            if palette == .roseNoir, !offer.palettes.contains(palette) { return nil }
            return offer.palettes.contains(palette)
        case "font": return StudioTypography(rawValue: parts[1]).map(offer.fonts.contains)
        case "size": return offer.size
        case "spacing": return offer.spacing
        case "case": return offer.uppercase
        case "highlight": return offer.highlight
        case "background", "colourStrength": return offer.background
        case "layout": return false
        case "motion": return parts[1] == "gentle" ? offer.motion.contains(.gentle) : nil
        case "lighting":
            guard let mood = StudioAtmosphere(rawValue: parts[1]) else { return nil }
            return mood == .still && style != .fisheye ? nil : offer.lighting.contains(mood)
        case "lightingStrength": return !offer.lighting.isEmpty
        default: return nil
        }
    }

    /// The promise behind the sidebar: every option shown for a style visibly changes that style, and
    /// nothing that would change it has been left out. Rendered, not assumed.
    @Test func theSidebarOffersExactlyWhatWorks() throws {
        for style in SceneStyle.allCases {
            let base = try Self.render(style, Look(), width: 480)
            for (name, change) in Self.variations {
                guard let offered = Self.offered(name, by: style) else { continue }
                var look = Look(); change(&look)
                let moved = Self.changed(base, try Self.render(style, look, width: 480))
                if offered { #expect(moved > 300, "\(style.rawValue) offers \(name) but it changes only \(moved) pixels") }
                else { #expect(moved < 300, "\(style.rawValue) does not offer \(name) though it changes \(moved) pixels") }
            }
        }
    }

    @Test func aLookNeverCarriesWhatItsStyleCannotShow() {
        var look = StyleLook()
        look.palette = .roseNoir; look.typography = .script; look.atmosphere = .film
        look.settings.textScale = 1.2; look.settings.letterCase = .uppercase; look.settings.motion = .gentle
        look.settings.wordHighlight = .glow; look.settings.background = .wash; look.settings.composition = .reading
        let flap = look.fitted(to: .flap)
        #expect(flap == StyleLook())
        let visual = look.fitted(to: .visual)
        #expect(visual.palette == .roseNoir && visual.typography == .script && visual.atmosphere == .film)
        #expect(visual.settings.wordHighlight == .glow && visual.settings.composition == .expressive)
        // A saved look survives a round trip, and an unreadable one falls back to the style's own.
        let data = try! JSONEncoder().encode(visual)
        #expect(try! JSONDecoder().decode(StyleLook.self, from: data) == visual)
        #expect((try? JSONDecoder().decode(StyleLook.self, from: Data("{\"palette\":\"gone\"}".utf8))) == StyleLook())
        for style in SceneStyle.allCases {
            #expect(StyleLook().fitted(to: style) == StyleLook(), "\(style.rawValue) must offer its own original look")
            #expect(style.options.palettes.first == .album)
            #expect(style.options.fonts.isEmpty != style.options.letteringNote.isEmpty, "\(style.rawValue): fonts or a reason, not both")
        }
    }

    @Test func whatEveryOptionDoesToEveryStyle() throws {
        guard let folder = ProcessInfo.processInfo.environment["LYRICLY_CONTROLS_QA"] else { return }
        let output = URL(fileURLWithPath: folder, isDirectory: true)
        try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
        var table = ["option\t" + SceneStyle.allCases.map(\.rawValue).joined(separator: "\t")]
        var base: [SceneStyle: CGImage] = [:]
        for style in SceneStyle.allCases { base[style] = try Self.render(style, Look()) }
        for (name, change) in Self.variations {
            var row = [name]
            for style in SceneStyle.allCases {
                var look = Look(); change(&look)
                let image = try Self.render(style, look)
                row.append(String(Self.changed(base[style]!, image)))
                if name.hasPrefix("palette:") || name.hasPrefix("font:") || name == "case:upper" || name.hasPrefix("size:") {
                    let file = "\(name.replacingOccurrences(of: ":", with: "-"))_\(style.rawValue).png"
                    try NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])?.write(to: output.appendingPathComponent(file))
                }
            }
            table.append(row.joined(separator: "\t"))
        }
        for style in SceneStyle.allCases {
            try NSBitmapImageRep(cgImage: base[style]!).representation(using: .png, properties: [:])?
                .write(to: output.appendingPathComponent("default_\(style.rawValue).png"))
        }
        try table.joined(separator: "\n").write(to: output.appendingPathComponent("effects.tsv"), atomically: true, encoding: .utf8)
    }
}
