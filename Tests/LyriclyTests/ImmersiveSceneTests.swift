import AppKit
import SwiftUI
import Testing
@testable import Lyricly

/// The immersive styles. Their full pictures are drawn by shaders, which do not run here; what is tested
/// is everything around them: the rules they keep, their vector form, and that they are never blank.
@MainActor struct ImmersiveSceneTests {
    private func clock(_ time: Double) -> SongClock {
        SongClock(playbackTime: time, boundaries: [10, 10.4, 10.8, 11.5, 13], wordPosition: 0, activeWord: 0)
    }

    private func lit(_ view: some View) throws -> Int {
        let renderer = ImageRenderer(content: view.frame(width: 480, height: 270))
        renderer.scale = 1
        let bitmap = NSBitmapImageRep(cgImage: try #require(renderer.cgImage))
        var count = 0
        for x in stride(from: 0, to: 480, by: 8) {
            for y in stride(from: 0, to: 270, by: 8) where (bitmap.colorAt(x: x, y: y)?.brightnessComponent ?? 0) > 0.1 { count += 1 }
        }
        return count
    }

    @Test func nothingStrobes() {
        // A word's pulse starts from nothing, never jumps between two frames, and is all but gone in a second.
        #expect(Trip.pulse(clock(10), word: 0, still: false) == 0)
        #expect(Trip.pulse(clock(9.5), word: 0, still: false) == 0)
        var previous = 0.0, peak = 0.0
        for frame in 0...180 {
            let value = Trip.pulse(clock(10 + Double(frame) / 60), word: 0, still: false)
            #expect(value >= 0 && value <= 1)
            #expect(abs(value - previous) < 0.30, "jumped at frame \(frame)")
            previous = value
            peak = max(peak, value)
        }
        #expect(peak > 0.5)
        #expect(Trip.pulse(clock(11.2), word: 0, still: false) < 0.05)
        // Still is still: no pulse, no time.
        #expect(Trip.pulse(clock(10.05), word: 0, still: true) == 0)
        #expect(Trip.time(clock(42), motion: 1, still: true) == 0)
        // Gentle runs slower than full, and both run forwards.
        #expect(Trip.time(clock(42), motion: StudioMotion.gentle.amount, still: false) < Trip.time(clock(42), motion: 1, still: false))
        #expect(Trip.time(clock(43), motion: 1, still: false) > Trip.time(clock(42), motion: 1, still: false))
    }

    @Test func aThemeKeepsToItsFamilyAndTheSpectrumTurnsRightRound() {
        func hue(_ colour: Color) -> Double { Double((NSColor(colour).usingColorSpace(.deviceRGB) ?? .black).hueComponent) }
        // The style's own palette visits every part of the wheel.
        let spectrum = Set((0..<24).map { Int(hue(Trip.colour(.album, Double($0) / 24)) * 6) % 6 })
        #expect(spectrum.count == 6)
        // A chosen theme swings a little either side of its own hue and no further.
        for palette in [StudioPalette.electric, .amber, .ultraviolet, .deepSea, .moss, .roseNoir] {
            let home = hue(palette.accent)
            for step in 0..<24 {
                var distance = abs(hue(Trip.colour(palette, Double(step) / 24)) - home)
                distance = min(distance, 1 - distance)
                #expect(distance < 0.10, "\(palette.rawValue) strayed \(distance)")
            }
        }
        #expect(Trip.spectrum(.album).spread == 1)
        #expect(Trip.spectrum(.electric).spread < 0.2)
    }

    @Test func everyImmersiveStyleDrawsWithoutItsShaders() throws {
        // This is the form used for thumbnails if shaders are missing, and wherever a picture is made off screen.
        let bounds = [10.0, 11, 12, 13, 14]
        let scenes: [(String, AnyView)] = [
            ("kaleidoscope", AnyView(KaleidoscopeScene(current: "keep your heart open", activeWord: 1, wordPosition: 1.5, wordBoundaries: bounds, playbackTime: 11.5))),
            ("liquid", AnyView(LiquidScene(current: "keep your heart open", activeWord: 1, wordPosition: 1.5, wordBoundaries: bounds, playbackTime: 11.5))),
            ("tunnel", AnyView(TunnelScene(current: "keep your heart open", activeWord: 1, wordPosition: 1.5, wordBoundaries: bounds, playbackTime: 11.5))),
            ("bloom", AnyView(BloomScene(current: "keep your heart open", activeWord: 1, wordPosition: 1.5, wordBoundaries: bounds, playbackTime: 11.5)))
        ]
        for (name, scene) in scenes {
            #expect(try lit(scene) > 300, "\(name) is blank")
            #expect(try lit(scene.environment(\.pictureIsOffscreen, true)) > 300, "\(name) is blank off screen")
        }
        #expect(SceneStyle.allCases.filter(\.isImmersive).count == 4)
        for style in SceneStyle.allCases where style.isImmersive {
            #expect(style.ownsItsRoom && !style.usesLegacyStates)
            #expect(style.options.motion == StudioMotion.allCases, "\(style.rawValue) must offer Still")
            #expect(style.originalPaletteName == (style == .kaleido ? "Album colours" : "Spectrum"))
        }
    }
}
