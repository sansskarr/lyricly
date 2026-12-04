import AppKit
import SwiftUI
import Testing
@testable import Lyricly

@MainActor struct VisualCompositionTests {
    @Test func keepsArticlesWithTheirSubjects() {
        let rows = KineticPhrase.rows(words: ["the", "moon", "is", "listening"],
            widths: [110, 440, 80, 290], heights: [90, 180, 90, 90])
        #expect(rows == [0..<2, 2..<4])
        let heart = KineticPhrase.rows(words: ["keep", "your", "heart", "open"],
            widths: [150, 150, 460, 160], heights: [90, 90, 180, 90])
        #expect(heart == [0..<2, 2..<4])
    }

    @Test func preservesEveryWordAcrossMeasuredLayouts() {
        for count in 1...8 {
            for scale: CGFloat in [0.8, 1, 1.2] {
                let words = Array(repeating: "word", count: count)
                let rows = KineticPhrase.rows(words: words,
                    widths: (0..<count).map { CGFloat(90 + $0 * 45) * scale },
                    heights: Array(repeating: 160 * scale, count: count))
                #expect(rows.flatMap(Array.init) == Array(0..<count))
                #expect(rows.count <= 3)
                #expect(rows.allSatisfy { !$0.isEmpty })
            }
        }
    }

    @Test func renderCompositionFixtures() throws {
        guard let path = ProcessInfo.processInfo.environment["LYRICLY_COMPOSITION_QA"] else { return }
        let directory = URL(fileURLWithPath: path)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        for (name, line) in [("moon", "the moon is listening"), ("heart", "keep your heart open"),
                             ("long", "we dance beneath the midnight sky"), ("short", "stay close")] {
            let view = SculptureScene(previous: "", current: line, next: "", activeWord: 1,
                wordPosition: 1.4, playing: false, typography: .modern, density: .balanced,
                palette: .roseNoir).frame(width: 1200, height: 675)
                .background(Color(red: 0.025, green: 0.023, blue: 0.032))
            let image = try #require(ImageRenderer(content: view).cgImage)
            let data = try #require(NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]))
            try data.write(to: directory.appendingPathComponent(name + ".png"))
        }
    }
}

@Suite struct ComposedSceneTests {
    private func pick(_ line: String) -> ComposedScene? {
        let words = line.split(separator: " ").map(String.init)
        return ComposedScene.select(cues: VisualCueScore.cues(words: words, range: words.indices), words: words)?.scene
    }

    @Test func concretePlacesOutrankAmbientSubjects() {
        #expect(pick("let the night take us home") == .home)
        #expect(pick("dancing under the moonlight") == .moon)
        #expect(pick("keep your heart open") == .heart)
    }

    @Test func broadMotifsNeedAnExactToken() {
        // "light" and "water" stay typography; only the sun and the sea earn a scene.
        #expect(pick("turn off the light") == nil)
        #expect(pick("here comes the sun again") == .dawn)
        #expect(pick("a glass of water") == nil)
        #expect(pick("across the ocean") == .ocean)
    }

    @Test func unmatchedLyricsStayTypography() {
        #expect(pick("I never thought that I would say it") == nil)
    }

    @Test func everySceneIsReachable() {
        var reached: Set<ComposedScene> = []
        for motif in VisualMotif.allCases {
            for alias in motif.aliases.split(separator: " ") {
                if let scene = ComposedScene.scene(for: motif, token: VisualCueScore.normalize(String(alias))) { reached.insert(scene) }
            }
        }
        #expect(reached == Set(ComposedScene.allCases).subtracting(ComposedScene.ambient))
        // Ambient rooms are stable per line and never claim a subject.
        #expect(ComposedScene.ambient(for: "I never thought") == ComposedScene.ambient(for: "I never thought"))
        #expect(ComposedScene.ambient(for: "anything at all").isAmbient)
    }

    @Test func stagesAreDeterministicAndBounded() {
        #expect(ComposedStage.ease(-4) == 0)
        #expect(ComposedStage.ease(9) == 1)
        #expect(ComposedStage.ease(.nan) == 0)
        let stage = ComposedStage(t: 2, beat: 1, still: true, accent: .red, ink: .white, dim: .gray, deep: .black,
                                  accentLight: .pink, accentDeep: .red, dimDeep: .black)
        #expect(stage.wave(3) == 0)
        #expect(stage.loop(1) == stage.loop(7))
    }
}

@Suite struct NewStyleTimingTests {
    @Test func neonStaysDarkUntilSungThenBurnsSteadily() {
        #expect(NeonIgnition.light(since: -0.2, index: 0, still: false) == 0)
        #expect(NeonIgnition.light(since: .nan, index: 0, still: false) == 0)
        #expect(NeonIgnition.light(since: 0.06, index: 0, still: false) < 0.3)
        #expect(NeonIgnition.light(since: 2, index: 3, still: false) > 0.9)
        #expect(NeonIgnition.light(since: 0.06, index: 0, still: true) == 1)
    }

    @Test func flapsRestBlankThenLandOnTheirLetter() {
        let before = FlapTiming.state(since: -1, cell: 4, letter: 0, still: false)
        #expect(before.shown == 0 && before.progress == 0)
        let during = FlapTiming.state(since: 0.1, cell: 4, letter: 0, still: false)
        #expect(during.shown < during.total)
        let after = FlapTiming.state(since: 3, cell: 4, letter: 6, still: false)
        #expect(after.shown == after.total && after.progress == 0)
        // Reduce Motion lands at once, with no tumbling.
        let still = FlapTiming.state(since: 0.01, cell: 4, letter: 6, still: true)
        #expect(still.shown == still.total && still.progress == 0)
    }

    @Test func newStylesKeepTheirPreferenceValues() throws {
        #expect(try JSONDecoder().decode(SceneStyle.self, from: Data(#""neon""#.utf8)) == .neon)
        #expect(try JSONDecoder().decode(SceneStyle.self, from: Data(#""flap""#.utf8)) == .flap)
    }
}

@Suite struct SongClockStyleTests {
    @Test func clockReadsTheSongNotTheView() {
        let clock = SongClock(playbackTime: 2.5, boundaries: [1, 2, 3, 4], wordPosition: 0, activeWord: 1)
        #expect(clock.since(0) == 1.5)
        #expect(clock.progress(0) == 1)
        #expect(clock.progress(1) == 0.5)
        #expect(clock.progress(2) == 0)
        #expect(clock.since(2) < 0)
        // Without boundaries it falls back to the word position.
        let loose = SongClock(playbackTime: nil, boundaries: nil, wordPosition: 1.25, activeWord: 1)
        #expect(loose.progress(1) == 0.25)
        #expect(loose.progress(0) == 1)
    }

    @Test func lettersLandAcrossTheWordAndNeverOverrun() {
        #expect(TypeStrike.count(letters: 4, progress: 0) == 0)
        #expect(TypeStrike.count(letters: 4, progress: 0.26) == 2)
        #expect(TypeStrike.count(letters: 4, progress: 1) == 4)
        #expect(TypeStrike.count(letters: 4, progress: 9) == 4)
        #expect(TypeStrike.count(letters: 0, progress: 0.5) == 0)
        #expect(TypeStrike.count(letters: 4, progress: .nan) == 0)
    }

    @Test func ballLandsOnEveryWordBoundary() {
        #expect(KaraokeBall.hop(progress: 0) == 0)
        #expect(abs(KaraokeBall.hop(progress: 1)) < 0.0001)
        #expect(KaraokeBall.hop(progress: 0.5) == 1)
        #expect(KaraokeBall.hop(progress: .nan) == 0)
    }

    @Test func everyStyleDescribesItselfAndDecodes() throws {
        for style in SceneStyle.allCases {
            #expect(!style.name.isEmpty && !style.description.isEmpty && style.colors.count == 2)
            let data = try JSONEncoder().encode(style)
            #expect(try JSONDecoder().decode(SceneStyle.self, from: data) == style)
        }
    }
}

@Suite struct CleanStyleTests {
    @Test func balancedRowsNeverLeaveAnOrphan() {
        // Greedy would put five words on one row and one on the next.
        let widths: [CGFloat] = [100, 100, 100, 100, 100, 100]
        let greedy = StyleKit.wrap(widths, gap: 10, limit: 560)
        #expect(greedy.map(\.count) == [5, 1])
        let balanced = StyleKit.balancedWrap(widths, gap: 10, limit: 560)
        #expect(balanced.map(\.count) == [3, 3])
        // A line that fits stays on one row, and every word is kept in order.
        #expect(StyleKit.balancedWrap(widths, gap: 10, limit: 2000) == [[0, 1, 2, 3, 4, 5]])
        #expect(balanced.flatMap { $0 } == Array(0..<6))
    }

    @Test func visualScrollsOnceWithoutOvershootAndWordsSettle() {
        #expect(VisualLyricMotion.scroll(lineAge: 0, still: false) == 0)
        #expect(VisualLyricMotion.scroll(lineAge: 5, still: false) == 1)
        #expect(VisualLyricMotion.scroll(lineAge: 0, still: true) == 1)
        #expect(VisualLyricMotion.scroll(lineAge: .nan, still: false) == 1)
        // Never past its resting place, and always moving forward.
        let samples = (0...120).map { VisualLyricMotion.scroll(lineAge: Double($0) * 0.01, still: false) }
        #expect(samples.allSatisfy { $0 >= 0 && $0 <= 1 })
        #expect(zip(samples, samples.dropFirst()).allSatisfy { $1 >= $0 })
        #expect(VisualLyricMotion.lift(progress: 0, sinceEnd: -1, still: false) == 0)
        #expect(VisualLyricMotion.lift(progress: 0.6, sinceEnd: -1, still: false) == 1)
        #expect(VisualLyricMotion.lift(progress: 1, sinceEnd: 3, still: false) < 0.001)
        #expect(VisualLyricMotion.lift(progress: 0.6, sinceEnd: -1, still: true) == 0)
        // The glow a sung word keeps: full as it lands, then a steady quieter light, never dark.
        #expect(VisualLyricMotion.afterglow(sinceEnd: 0, still: false) == 1)
        #expect(abs(VisualLyricMotion.afterglow(sinceEnd: 30, still: false) - 0.45) < 0.001)
        #expect(VisualLyricMotion.afterglow(sinceEnd: 1, still: true) == 0.45)
    }

    @Test func marqueeLettersHangInOrderAndBulbsChase() {
        #expect(MarqueeTiming.hang(since: -0.1, letter: 0, still: false) == 0)
        #expect(MarqueeTiming.hang(since: 0.01, letter: 3, still: false) == 0)
        #expect(MarqueeTiming.hang(since: 2, letter: 3, still: false) == 1)
        #expect(MarqueeTiming.hang(since: 0.2, letter: 0, still: true) == 1)
        #expect(MarqueeTiming.hang(since: .nan, letter: 0, still: false) == 0)
        // One bulb in three leads, and the lead moves on with the clock.
        let now = (0..<6).map { MarqueeTiming.bulb($0, clock: 0, flash: 0, still: false) }
        #expect(now.filter { $0 == 1 }.count == 2)
        let later = (0..<6).map { MarqueeTiming.bulb($0, clock: 0.2, flash: 0, still: false) }
        #expect(now != later)
        #expect((0..<6).allSatisfy { MarqueeTiming.bulb($0, clock: 3, flash: 5, still: false) <= 1 })
        #expect(MarqueeTiming.bulb(1, clock: 0, flash: 0, still: true) == MarqueeTiming.bulb(2, clock: 9, flash: 0, still: true))
    }

}

/// The word-to-visual engine is the product. These pin the matches a listener would notice.
@MainActor @Suite struct VisualSymbolBookTests {
    private func marks(_ line: String) -> [String: String] {
        let words = line.split(separator: " ").map(String.init)
        var result: [String: String] = [:]
        for (index, symbol) in VisualSymbolBook.symbols(in: words) { result[words[index]] = symbol }
        return result
    }

    @Test func plainSubjectsGetTheirSymbol() {
        #expect(marks("let the night take us home") == ["night": "moon.stars.fill", "home": "house.fill"])
        #expect(marks("you make my heart beat faster")["heart"] == "heart.fill")
        #expect(marks("the rain keeps knocking on my window") == ["rain": "cloud.rain.fill", "window": "window.vertical.closed"])
        #expect(marks("I am alone again tonight") == ["alone": "person.fill", "tonight": "moon.stars.fill"])
        #expect(marks("sing me something sweet and slow")["sing"] == "music.mic")
        #expect(marks("you are the dream I cannot keep")["dream"] == "cloud.moon.fill")
    }

    @Test func phrasesBeatLiteralWords() {
        // Falling in love is about love, not falling.
        let love = marks("all my friends are falling in love")
        #expect(love["love"] == "heart.fill" && love["falling"] == nil)
        // Calling out a name is a voice, not a telephone; a real call still is.
        #expect(marks("the wind is calling out my name")["calling"] == "waveform")
        #expect(marks("call me when you make it home")["call"] == "phone.fill")
        // Courage sits on the word that carries it.
        #expect(marks("I am not afraid of the dark")["afraid"] == "shield.fill")
        // An idiom is not an object.
        #expect(marks("you hold the key to my heart")["key"] == nil)
    }

    @Test func negationWithholdsTheSymbol() {
        #expect(marks("no more tears left to cry").isEmpty)
        #expect(marks("this house is not a home without you")["home"] == nil)
        #expect(marks("this house is not a home without you")["house"] == "house.fill")
        // A new clause ends the negation.
        #expect(marks("I never cried but the rain came down")["rain"] == "cloud.rain.fill")
        #expect(VisualSymbolBook.isNegated(["no", "more", "tears"], at: 2))
        #expect(!VisualSymbolBook.isNegated(["never", "mind", "and", "the", "rain"], at: 4))
    }

    @Test func hinglishIsNotMisreadAsEnglish() {
        // "sun" here means "listen".
        let line = marks("dil ki baatein sun le zara")
        #expect(line["dil"] == "heart.fill" && line["sun"] == nil)
        // In English it is still the sun.
        #expect(marks("the sun came up and you were gone")["sun"] == "sun.max.fill")
        #expect(marks("चाँद सितारे तेरे नाम")["चाँद"] == "moon.fill")
    }

    @Test func restraintAndHonesty() {
        // Never more than two in an ordinary line (three in a long one), never neighbours, never the same mark twice.
        for line in ["the sun the moon the stars the rain the fire", "heart heart heart heart", "love and night and home and rain"] {
            let words = line.split(separator: " ").map(String.init)
            let found = VisualSymbolBook.symbols(in: words)
            #expect(found.count <= (words.count > 9 ? 3 : 2))
            let indices = found.keys.sorted()
            #expect(zip(indices, indices.dropFirst()).allSatisfy { $1 - $0 >= 2 })
            #expect(Set(found.values).count == found.count)
        }
        // A word with no honest picture stays as type, and broken glass is not a broken heart.
        #expect(marks("broken glass on the bathroom floor").isEmpty)
        #expect(marks("say my name like you mean it").isEmpty)
        // Every symbol the book returns can be drawn on this Mac, and none is an emoji.
        for motif in VisualMotif.allCases where !motif.isSignature {
            for alias in motif.aliases.split(separator: " ").map(String.init) {
                guard let cue = VisualCueScore.cues(words: [alias], range: 0..<1).first,
                      let name = VisualSymbolBook.symbol(for: cue, words: [alias]) else { continue }
                #expect(VisualWordArt.nativeImage(name) != nil, "\(alias) → \(name) cannot be drawn")
            }
        }
    }

    @Test func symbolsPerformTheirMeaningAndSettle() {
        #expect(SymbolGesture.gesture(for: "heart.fill") == .beat)
        #expect(SymbolGesture.gesture(for: "sunrise.fill") == .rise)
        #expect(SymbolGesture.gesture(for: "flame.fill") == .flicker)
        #expect(SymbolGesture.gesture(for: "clock.fill") == .spin)
        #expect(SymbolGesture.gesture(for: "moon.stars.fill") == .twinkle)
        #expect(SymbolGesture.gesture(for: "cloud.rain.fill") == .drip)
        #expect(SymbolGesture.gesture(for: "bird.fill") == .fly)
        #expect(SymbolGesture.gesture(for: "house.fill") == .nod)
        for gesture in SymbolGesture.allCases {
            // At rest before the word, with Reduce Motion, and with bad input.
            #expect(gesture.pose(since: -1, ambient: 3, still: false) == SymbolGesture.Pose())
            #expect(gesture.pose(since: 0.3, ambient: 3, still: true) == SymbolGesture.Pose())
            #expect(gesture.pose(since: .nan, ambient: 3, still: false) == SymbolGesture.Pose())
            // Always bounded: a performance, never a symbol flying off its slot.
            for step in 0...80 {
                let pose = gesture.pose(since: Double(step) * 0.05, ambient: Double(step) * 0.05, still: false)
                #expect(abs(pose.dx) <= 12 && abs(pose.dy) <= 12 && pose.scale > 0.8 && pose.scale < 1.25 && pose.opacity > 0.7)
            }
        }
    }
}
