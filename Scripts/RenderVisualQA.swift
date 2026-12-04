import SwiftUI
import AppKit

@main struct RenderVisualQA {
    @MainActor static func main() throws {
        let directory = URL(fileURLWithPath: CommandLine.arguments[1])
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let cases: [(String, String, Int, Double, CGFloat, CGFloat)] = [
            ("hindi-preview", "तुम मेरे साथ रहो", 2, 2.35, 720, 405),
            ("hindi-long", "ख़्वाबों की ख़ामोशियों में ज़िंदगी मुस्कुराती है", 2, 2.35, 720, 405),
            ("hinglish", "dil ki baat सुनो", 2, 2.35, 720, 405),
            ("urdu", "تم میرے ساتھ رہو", 2, 2.35, 720, 405),
            ("japanese", "君と夜を歩く", 0, 0.35, 720, 405),
            ("ultrawide", "Keep the room breathing", 2, 2.35, 1720, 720),
            ("narrow-preview", "Stay here a little longer", 2, 2.35, 360, 240),
            ("instrumental", "", 0, 0, 720, 405),
            ("feel-preview", "Is it anything like I feel? (Let me know)", 5, 5.35, 720, 405),
            ("aside-live", "Is it anything like I feel? (Let me know)", 7, 7.35, 1440, 900),
            ("single-word", "breathe", 0, 0.35, 720, 405),
            ("moon-preview", "the moon is listening", 1, 1.35, 720, 405),
            ("heart-live", "keep your heart open", 2, 2.35, 1440, 900),
            ("water-preview", "let the rain come softly", 2, 2.35, 720, 405),
            ("water-live", "let the rain come softly", 2, 2.35, 1440, 810),
            ("water-ended", "let the rain come softly", 2, 2.85, 720, 405),
            ("not-rain", "let the brain work softly", 2, 2.35, 720, 405),
            ("finished", "the moon is listening", 1, 1.95, 720, 405),
            ("unmapped", "stay here a little longer", 2, 2.35, 720, 405),
            ("long-line", "Somewhere between the midnight radio and the morning light we found our way back home", 3, 3.35, 720, 405),
            ("side-before", "be by your side", 2, 2.35, 1200, 675),
            ("side-active", "be by your side", 3, 3.35, 1200, 675),
            ("cue-time-preview", "And every time I leave", 2, 2.35, 720, 405),
            ("cue-time-live", "And every time I leave", 2, 2.35, 1440, 810),
            ("cue-time-ended", "And every time I leave", 2, 2.85, 720, 405),
            ("cue-highway", "They think this thing is a highway", 6, 6.35, 1200, 675),
            ("cue-insta", "Insta love", 0, 0.35, 1200, 675)
        ]
        for (name, line, index, position, width, height) in cases {
            let scene = SculptureScene(previous: "closer than yesterday", current: line, next: "stay here a little longer",
                                       activeWord: index, wordPosition: position, playing: false, typography: .modern, density: .balanced)
                .frame(width: width, height: height)
                .background(Color(red: 0.025, green: 0.023, blue: 0.032))
            let renderer = ImageRenderer(content: scene)
            renderer.scale = 2
            guard let image = renderer.cgImage,
                  let data = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else {
                throw NSError(domain: "VisualQA", code: 1)
            }
            try data.write(to: directory.appendingPathComponent(name + ".png"))
            print(name)
        }
        for family in VisualFamily.allCases {
            for time in [0.0, 6.0] {
                let scene = ZStack {
                    Color(red: 0.025, green: 0.023, blue: 0.032)
                    ProceduralField(family: family, time: time, tint: Color(red: 0.75, green: 0.79, blue: 0.88))
                    SculptureScene(previous: "", current: "let the room breathe", next: "", activeWord: 3,
                                   wordPosition: 3.5, playing: false, typography: .modern, density: .balanced,
                                   visualFamily: family)
                    CollectionSculpture(family: family, progress: 0.55, elapsed: 1.2, reducedMotion: false)
                        .frame(width: 1200, height: 675)
                }.frame(width: 1200, height: 750)
                let renderer = ImageRenderer(content: scene)
                renderer.scale = 1
                guard let image = renderer.cgImage,
                      let data = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else {
                    throw NSError(domain: "VisualQA", code: 2)
                }
                try data.write(to: directory.appendingPathComponent("procedural-\(family.rawValue)-\(Int(time)).png"))
            }
        }
        let concepts: [(String, String)] = [
            ("flow", "बारिश की रात में"),
            ("radiance", "The sun spills into the room"),
            ("rush", "We dance until the morning"),
            ("fracture", "Everything falls and breaks"),
            ("pulse", "dil se pyaar")
        ]
        for (name, line) in concepts {
            let direction = VisualDirector.direction(line: line, activeWord: "")
            let recipe = VisualDirector.recipe(line: line, activeWord: "")
            let scene = ZStack {
                Color(red: 0.025, green: 0.023, blue: 0.032)
                ProceduralField(family: .liquid, time: 1.2,
                                tint: Color(red: 0.95, green: 0.64, blue: 0.74),
                                direction: direction, recipe: recipe, wordPosition: 1.18)
                SculptureScene(previous: "", current: line, next: "", activeWord: 1,
                               wordPosition: 1.18, playing: false, typography: .modern,
                               density: .balanced, visualFamily: .liquid)
            }.frame(width: 1200, height: 675)
            let renderer = ImageRenderer(content: scene)
            renderer.scale = 1
            guard let image = renderer.cgImage,
                  let data = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else {
                throw NSError(domain: "VisualQA", code: 3)
            }
            try data.write(to: directory.appendingPathComponent("concept-\(name).png"))
            print("concept-\(name): \(direction.gesture.rawValue)")
        }
        for (name, focus) in [("midnight", "midnight"), ("dance", "dance")] {
            let line = "We dance beneath the midnight sky"
            let direction = VisualDirector.direction(line: line, activeWord: focus)
            let recipe = VisualDirector.recipe(line: line, activeWord: focus)
            let scene = ZStack {
                Color(red: 0.025, green: 0.023, blue: 0.032)
                ProceduralField(family: .light, time: 2.4,
                                tint: Color(red: 0.95, green: 0.64, blue: 0.74),
                                direction: direction, recipe: recipe, wordPosition: 3.18)
                SculptureScene(previous: "", current: line, next: "", activeWord: name == "dance" ? 1 : 4,
                               wordPosition: name == "dance" ? 1.18 : 4.18, playing: false,
                               typography: .modern, density: .balanced, visualFamily: .light)
            }.frame(width: 1200, height: 675)
            let renderer = ImageRenderer(content: scene)
            renderer.scale = 1
            guard let image = renderer.cgImage,
                  let data = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else {
                throw NSError(domain: "VisualQA", code: 4)
            }
            try data.write(to: directory.appendingPathComponent("recipe-\(name).png"))
            print("recipe-\(name): \(recipe.primary.rawValue) + \(recipe.secondary?.rawValue ?? "none")")
        }
    }
}
