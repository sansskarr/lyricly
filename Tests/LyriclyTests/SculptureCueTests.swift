import Testing
@testable import Lyricly

struct SculptureCueTests {
    @Test func collectionAssetsAreDistinctAndStable() {
        #expect(Set(VisualFamily.allCases.map(\.assetName)).count == 3)
        #expect(VisualFamily.liquid.assetName == "liquid-platinum")
        #expect(VisualFamily.light.assetName == "refracted-glass")
        #expect(VisualFamily.particles.assetName == "orbital-silver")
        for elapsed in [3.2, 4.0, 20.0] {
            #expect(MoonMoment.opacity(progress: 0.5, elapsed: elapsed) == 0)
        }
        #expect(MoonMoment.opacity(progress: 1.1, elapsed: 0.5) == 0)
    }
    @Test func moonMomentHasBoundedEntranceAndExit() {
        #expect(MoonMoment.opacity(progress: -0.1, elapsed: 0) == 0)
        #expect(MoonMoment.opacity(progress: 0, elapsed: 0) == 0)
        #expect(MoonMoment.opacity(progress: 0.4, elapsed: 1) == 1)
        #expect(MoonMoment.opacity(progress: 1, elapsed: 1) == 0)
        #expect(MoonMoment.opacity(progress: 0.4, elapsed: 3.3) == 0)
        #expect(MoonMoment.opacity(progress: .nan, elapsed: 1) == 0)
    }
    @Test func proceduralDirectionUsesWholeTokensAndStableFallbacks() {
        #expect(VisualFamily.select(line: "Let the rain come softly", seed: "song") == .liquid)
        #expect(VisualFamily.select(line: "the moon is listening", seed: "song") == .light)
        #expect(VisualFamily.select(line: "keep your heart open", seed: "song") == .particles)
        #expect(VisualFamily.select(line: "unmatched words", seed: "song") == VisualFamily.select(line: "another phrase", seed: "song"))
        #expect(VisualFamily.select(line: "brain", seed: "song") == VisualFamily.select(line: "", seed: "song"))
    }
    @Test func phrasesPreserveWordsAndSeparateAsides() {
        let words = "Is it anything like I feel? (Let me know)".split(separator: " ").map(String.init)
        let ranges = KineticPhrase.ranges(words)
        #expect(ranges.flatMap { Array(words[$0]) } == words)
        #expect(ranges.allSatisfy { $0.count <= 4 && !$0.isEmpty })
        #expect(ranges.last.map { words[$0.lowerBound] } == "(Let")
        #expect(KineticPhrase.ranges([]).isEmpty)
        #expect(KineticPhrase.ranges(["hello"]) == [0..<1])
    }
    @Test func emphasisIsStableAndMotionIsBounded() {
        #expect(KineticPhrase.emphasis(["like", "I", "feel?"]) == 2)
        #expect(KineticPhrase.emphasis(["heart", "is", "in", "my"]) == 0)
        #expect(KineticPhrase.ease(-1) == 0)
        #expect(KineticPhrase.ease(1) == 1)
        #expect(KineticPhrase.ease(2) == 1)
    }
    @Test func artworkBelongsOnlyToItsWord() {
        #expect(SculptureCue.asset(for: "moon,") == "moon")
        #expect(SculptureCue.asset(for: "heart") == "heart")
        #expect(SculptureCue.asset(for: "rain") == "water")
        #expect(SculptureCue.asset(for: "the") == nil)
        #expect(SculptureCue.asset(for: "heartless") == nil)
    }
    @Test func sustainedWordsAndLineGapsCannotKeepArtworkAlive() {
        #expect(SculptureCue.opacity(progress: 0.3, elapsed: 0.4) == 1)
        #expect(SculptureCue.opacity(progress: 0.3, elapsed: 1.3) == 0)
        #expect(SculptureCue.opacity(progress: 0.95, elapsed: 0.4) == 0)
        #expect(SculptureCue.opacity(progress: .nan, elapsed: 0.4) == 0)
    }
    @Test func phraseCuesShareVocabularyAcrossLanguages() {
        func cue(_ line: String) -> VisualCue? {
            let words = line.split(separator: " ").map(String.init)
            return VisualCueScore.cue(words: words, range: words.indices)
        }
        #expect(cue("on the highway")?.motif == .journey)
        #expect(cue("on the highway")?.motif != .flight)
        #expect(cue("fly with me")?.motif == .flight)
        #expect(cue("dil ki baat")?.motif == cue("दिल की बात")?.motif)
        #expect(cue("बारिश की रात")?.motif == .rain)
        #expect(cue("my broken heart")?.broken == true)
        #expect(cue("my broken heart")?.motif == .fracture)
        #expect(cue("sometimes brain heartless") == nil)
        #expect(cue("every time I leave") == nil)
        #expect(cue("unclassified words") == nil)
    }

    @Test func cueCannotRepeatOrSurviveItsPhrase() {
        let cue = VisualCueScore.cue(words: ["the", "rain", "comes", "down"], range: 0..<4)!
        #expect(cue.progress(at: 0.9) == nil)
        #expect(cue.progress(at: 1.5) != nil)
        #expect(cue.progress(at: 3.9) == nil)
        #expect(cue.progress(at: .nan) == nil)
        #expect(VisualCue.opacity(progress: 0.4, elapsed: 0.8) == 1)
        #expect(VisualCue.opacity(progress: 0.4, elapsed: 2.5) == 0)
        #expect(VisualCue.opacity(progress: 1, elapsed: 1) == 0)
    }
}
