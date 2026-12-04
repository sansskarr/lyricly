import SwiftUI
import AppKit

/// Deterministic stills of every scene through the shared renderer.
/// Usage: Showcase <output-directory> [filter]
@main struct RenderShowcase {
    struct Fixture {
        let name: String
        let style: SceneStyle
        let line: String
        var active: Int = 2
        var fraction: Double = 0.45
        var palette: StudioPalette = .album
        var size = CGSize(width: 1200, height: 675)
        var still = false
        var previous = "the room is listening"
        var next = "stay beside the morning light"
        var art: String? = nil
    }
    @MainActor static func main() throws {
        let directory = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
        let filter = CommandLine.arguments.count > 2 ? CommandLine.arguments[2] : ""
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        for fixture in ShowcaseFixtures.all where filter.isEmpty || fixture.name.contains(filter) {
            let words = fixture.line.split(whereSeparator: \.isWhitespace)
            // Words are sung 0.55 s apart, so authored beats are inspected at a realistic pace.
            let boundaries = (0...words.count).map { Double($0) * 0.55 }
            let position = Double(fixture.active) + fixture.fraction
            var settings = StudioSettings()
            if fixture.still { settings.motion = .still }
            let view = LyricSceneRenderer(style: fixture.style, palette: fixture.palette, atmosphere: .soft,
                previous: fixture.previous, current: fixture.line, next: fixture.next,
                activeWord: fixture.active, wordPosition: position, phase: 2, typography: .modern, density: .balanced,
                typeScale: 1, trackTitle: "Studio Session", trackArtist: "Lyricly", trackProgress: 0.42,
                trackIsPlaying: false, trackAlbum: "Studio", trackArtworkURL: fixture.art.map { URL(fileURLWithPath: $0) }, isLarge: fixture.size.width > 1000,
                backdropPulse: 0.6, playbackID: "showcase-\(fixture.name)", trackPosition: position * 0.55,
                wordBoundaries: boundaries, frameDate: Date(timeIntervalSince1970: 100), settings: settings)
                .frame(width: fixture.size.width, height: fixture.size.height)
            let renderer = ImageRenderer(content: view)
            renderer.scale = 1
            guard let image = renderer.cgImage,
                  let data = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else {
                throw NSError(domain: "Showcase", code: 1)
            }
            try data.write(to: directory.appendingPathComponent(fixture.name + ".png"))
            print("Rendered \(fixture.name)")
        }
    }
}

enum ShowcaseFixtures {
    typealias F = RenderShowcase.Fixture
    static let all: [F] = [
        F(name: "ship", style: .ship, line: "keep your heart open"),
        F(name: "fisheye", style: .fisheye, line: "keep your heart open"),
        F(name: "afterglow", style: .mercury, line: "keep your heart open"),
        F(name: "ship-long", style: .ship, line: "somewhere between the midnight radio and the morning", active: 4, fraction: 0.5),
        F(name: "ship-first", style: .ship, line: "keep your heart open", active: 0, fraction: 0.1),
        F(name: "fisheye-long", style: .fisheye, line: "somewhere between the midnight radio and the morning", active: 4),
        F(name: "neon-1", style: .neon, line: "keep your heart open", active: 2, fraction: 0.6),
        F(name: "neon-2", style: .neon, line: "let the night take us home", active: 5, fraction: 0.9),
        F(name: "neon-strike", style: .neon, line: "let the night take us home", active: 2, fraction: 0.2),
        F(name: "neon-long", style: .neon, line: "somewhere between the midnight radio and the morning light", active: 6, palette: .electric),
        F(name: "neon-hindi", style: .neon, line: "तेरे दिल की बातें सुनूँ", active: 2, palette: .amber),
        F(name: "flap-1", style: .flap, line: "keep your heart open", active: 2, fraction: 0.9, palette: .amber),
        F(name: "flap-mid", style: .flap, line: "let the night take us home", active: 3, fraction: 0.25, palette: .amber),
        F(name: "flap-long", style: .flap, line: "somewhere between the midnight radio and the morning light", active: 6, fraction: 0.3),
        F(name: "flap-hindi", style: .flap, line: "तेरे दिल की बातें सुनूँ", active: 2, fraction: 0.9, palette: .amber),
        F(name: "karaoke-1", style: .karaoke, line: "let the night take us home", active: 3, fraction: 0.5),
        F(name: "karaoke-long", style: .karaoke, line: "somewhere between the midnight radio and the morning light", active: 5, fraction: 0.3, palette: .electric),
        F(name: "stage-1", style: .stage, line: "let the night take us home", active: 2, fraction: 0.7),
        F(name: "stage-long", style: .stage, line: "somewhere between the midnight radio and the morning light", active: 6, fraction: 0.5, palette: .ultraviolet),
        F(name: "paper-1", style: .paper, line: "let the night take us home", active: 3, fraction: 0.5),
        F(name: "paper-long", style: .paper, line: "somewhere between the midnight radio and the morning light", active: 6, fraction: 0.5, palette: .electric),
        F(name: "paper-hindi", style: .paper, line: "तेरे दिल की बातें सुनूँ", active: 2, fraction: 0.9),
        F(name: "s-1", style: .sleeve, line: "let the night take us home", active: 3, fraction: 0.5, previous: "keep your heart open", next: "we drive until the morning comes"),
        F(name: "s-art", style: .sleeve, line: "you make my heart beat faster", active: 4, fraction: 0.4, previous: "let the night take us home", next: "I am alone again tonight", art: "Assets/xp-hills.png"),
        F(name: "s-long", style: .sleeve, line: "somewhere between the midnight radio and the morning light we found our way", active: 6, fraction: 0.4, palette: .electric),
        F(name: "s-hindi", style: .sleeve, line: "तेरे दिल की बातें सुनूँ", active: 2, fraction: 0.5, previous: "चाँद सुन रहा है", next: "मेरे साथ चलो"),
        F(name: "v-heart", style: .visual, line: "you make my heart beat faster", active: 4, fraction: 0.4, previous: "let the night take us home", next: "I am alone again tonight"),
        F(name: "v-art", style: .visual, line: "let the night take us home", active: 2, fraction: 0.5, previous: "keep your heart open", next: "we drive until the morning comes", art: "Assets/xp-hills.png"),
        F(name: "v-end", style: .visual, line: "let the night take us home", active: 3, fraction: 0.15, previous: "keep your heart open", next: "we drive until the morning comes"),
        F(name: "v-1", style: .visual, line: "let the night take us home", active: 2, fraction: 0.5, previous: "keep your heart open", next: "we drive until the morning comes"),
        F(name: "v-scroll", style: .visual, line: "let the night take us home", active: 0, fraction: 0.25, previous: "keep your heart open", next: "we drive until the morning comes"),
        F(name: "v-plain", style: .visual, line: "I never thought that I would say it", active: 4, fraction: 0.5),
        F(name: "v-long", style: .visual, line: "somewhere between the midnight radio and the morning light we found our way", active: 6, fraction: 0.4, palette: .electric),
        F(name: "v-hindi", style: .visual, line: "तेरे दिल की बातें सुनूँ", active: 2, fraction: 0.5, palette: .amber, previous: "चाँद सुन रहा है", next: "मेरे साथ चलो"),
        F(name: "v-wait", style: .visual, line: "wait another minute", active: 2, fraction: 0.5, previous: "", next: "time is running out"),
        F(name: "marquee-1", style: .mercury, line: "let the night take us home", active: 3, fraction: 0.6),
        F(name: "marquee-hang", style: .mercury, line: "let the night take us home", active: 5, fraction: 0.2),
        F(name: "marquee-long", style: .mercury, line: "somewhere between the midnight radio and the morning light", active: 6, fraction: 0.5, palette: .electric),
        F(name: "marquee-hindi", style: .mercury, line: "तेरे दिल की बातें सुनूँ", active: 3, fraction: 0.9, palette: .amber),
        F(name: "audit-neon", style: .neon, line: "let the night take us home", active: 4, fraction: 0.5, size: CGSize(width: 1600, height: 900)),
        F(name: "audit-flap", style: .flap, line: "let the night take us home", active: 4, fraction: 0.5, palette: .amber, size: CGSize(width: 1600, height: 900)),
        F(name: "audit-karaoke", style: .karaoke, line: "let the night take us home", active: 4, fraction: 0.5, size: CGSize(width: 1600, height: 900)),
        F(name: "audit-stage", style: .stage, line: "let the night take us home", active: 4, fraction: 0.5, size: CGSize(width: 1600, height: 900)),
        F(name: "audit-paper", style: .paper, line: "let the night take us home", active: 4, fraction: 0.5, size: CGSize(width: 1600, height: 900)),
        F(name: "audit-marquee", style: .mercury, line: "let the night take us home", active: 4, fraction: 0.5, size: CGSize(width: 1600, height: 900)),
        F(name: "visual-plain", style: .visual, line: "I never thought that I would say it"),
        F(name: "a-1", style: .visual, line: "I never thought that I would say it", active: 4),
        F(name: "a-2", style: .visual, line: "and I know you feel it too", active: 3),
        F(name: "a-3", style: .visual, line: "say what you want to say", active: 2),
        F(name: "a-4", style: .visual, line: "nothing ever really changes", active: 2),
        F(name: "a-5", style: .visual, line: "we could be anything tonight", active: 3),
        F(name: "a-6", style: .visual, line: "all I ever wanted was you", active: 4),
        F(name: "a-7", style: .visual, line: "maybe this is how it goes", active: 2),
        F(name: "a-hindi", style: .visual, line: "तेरे बिना ज़िंदगी से कोई शिकवा नहीं", active: 3),
        F(name: "c-heart", style: .visual, line: "you make my heart beat", active: 3, fraction: 0.9),
        F(name: "c-heart-open", style: .visual, line: "keep your heart open", active: 3, fraction: 0.95),
        F(name: "c-heart-broken", style: .visual, line: "you left my heart broken", active: 4, fraction: 0.95),
        F(name: "c-home", style: .visual, line: "let the night take us home", active: 5, fraction: 0.9),
        F(name: "c-drive", style: .visual, line: "we drive until the morning comes", active: 3),
        F(name: "c-skyline", style: .visual, line: "this city never sleeps without you", active: 4),
        F(name: "c-music", style: .visual, line: "turn the music up tonight", active: 3, fraction: 0.9),
        F(name: "c-dawn", style: .visual, line: "here comes the sun again", active: 4, fraction: 0.9),
        F(name: "c-dusk", style: .visual, line: "we watched the sunset fade", active: 4, fraction: 0.9),
        F(name: "c-moon", style: .visual, line: "dancing under the moonlight", active: 3, fraction: 0.95),
        F(name: "c-rain", style: .visual, line: "I hear the rain falling down", active: 5),
        F(name: "c-storm", style: .visual, line: "we were born inside a storm", active: 5, fraction: 0.35),
        F(name: "c-ocean", style: .visual, line: "sailing my boat across the ocean", active: 5, fraction: 0.9),
        F(name: "c-flame", style: .visual, line: "set the whole world on fire", active: 5, fraction: 0.9),
        F(name: "c-stars", style: .visual, line: "count the stars with me tonight", active: 5),
        F(name: "c-clock", style: .visual, line: "the clock keeps running out", active: 2, fraction: 0.6),
        F(name: "c-flight", style: .visual, line: "one day we will fly away", active: 5),
        F(name: "c-together", style: .visual, line: "we belong together you and I", active: 4),
        F(name: "c-apart", style: .visual, line: "a thousand miles away from you", active: 5),
        F(name: "c-bloom", style: .visual, line: "like a flower in the spring", active: 5),
        F(name: "c-eye", style: .visual, line: "I see it in your eyes", active: 5, fraction: 0.9),
        F(name: "c-tears", style: .visual, line: "no more tears left to cry", active: 4),
        F(name: "c-door", style: .visual, line: "leave the door open for me", active: 5),
        F(name: "c-mountain", style: .visual, line: "we can move a mountain", active: 4, fraction: 0.9),
        F(name: "c-snow", style: .visual, line: "first snow of the year", active: 4),
        F(name: "c-compact", style: .visual, line: "let the night take us home", active: 5, size: CGSize(width: 600, height: 338)),
        F(name: "c-still", style: .visual, line: "keep your heart open", active: 3, still: true),
        F(name: "c-palette", style: .visual, line: "sailing my boat across the ocean", active: 5, palette: .deepSea)
    ]
}
