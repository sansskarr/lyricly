import Testing
@testable import Lyricly

struct VisualDirectorTests {
    @Test func semanticTagsDriveGesturesWithoutNewAssets() {
        #expect(VisualDirector.direction(line: "Along the window", activeWord: "", semanticTags: "flow").gesture == .flow)
        #expect(VisualDirector.direction(line: "We danced together", activeWord: "").gesture == .rush)
        #expect(VisualDirector.direction(line: "बारिश की रात", activeWord: "").gesture == .flow)
        #expect(VisualDirector.direction(line: "dil se pyaar", activeWord: "").gesture == .pulse)
        #expect(VisualDirector.direction(line: "A phrase nobody classified", activeWord: "").gesture == .ambient)
        #expect(VisualDirector.direction(line: "the city melted into blue", activeWord: "", semanticTags: "ascent").gesture == .flow)
        #expect(VisualDirector.direction(line: "i want to feel you close", activeWord: "", semanticTags: "flow").gesture == .pulse)
    }
    @Test func sungImageChangesDirectionWithinACompositeLine() {
        let night = VisualDirector.direction(line: "Night turns to rain", activeWord: "Night")
        let rain = VisualDirector.direction(line: "Night turns to rain", activeWord: "rain")
        let turns = VisualDirector.direction(line: "Night turns to rain", activeWord: "turns")
        #expect(night.gesture == .veil)
        #expect(rain.gesture == .flow)
        #expect(turns.gesture == .flow)
        #expect(night.seed == rain.seed)
    }
    @Test func sceneRecipeBlendsMeaningWithoutChangingItsIdentity() {
        let line = "We dance beneath the midnight sky"
        let dance = VisualDirector.recipe(line: line, activeWord: "dance")
        let midnight = VisualDirector.recipe(line: line, activeWord: "midnight")
        #expect(dance.primary == .rush)
        #expect(midnight.primary == .veil)
        #expect(dance.secondary == .veil)
        #expect(midnight.secondary == .ascent || midnight.secondary == .rush)
        #expect(dance.seed == midnight.seed)
        #expect(dance.energy >= 0.30 && dance.energy <= 1)
        #expect(dance.spread >= 0.84 && dance.spread <= 1.14)

        let metaphor = VisualDirector.recipe(line: "You pulled me backwards", activeWord: "me", semanticTags: "echo|fracture")
        #expect(metaphor.primary == .echo)
        #expect(metaphor.secondary == .fracture)
    }
    @Test func modelImageryRequiresEvidenceFromTheLyric() {
        #expect(VisualEvidence.appears("melted", in: "The city melted into blue"))
        #expect(VisualEvidence.appears("बारिश", in: "बारिश की रात"))
        #expect(!VisualEvidence.appears("sunshine", in: "There is a distance I cannot name"))
        #expect(!VisualEvidence.appears("", in: "We dance"))
    }
    @Test func preservesDirectionForTheSameLine() {
        let first = VisualDirector.direction(line: "Dancing under the moon", activeWord: "moon")
        let second = VisualDirector.direction(line: "Dancing under the moon", activeWord: "moon")

        #expect(first.seed == second.seed)
        #expect(first.composition == second.composition)
        #expect(first.symbol == "moon.fill")
        #expect(first.isFocusMatched)
    }

    @Test func readsThePhraseBeyondTheActiveWord() {
        let direction = VisualDirector.direction(line: "We drive through the rain", activeWord: "through")

        #expect(direction.symbol == "cloud.rain.fill" || direction.secondarySymbol == "cloud.rain.fill")
        #expect(!direction.isFocusMatched)
    }

    @Test func visualAccentFinishesBeforeTheWordEnds() {
        #expect(VisualTiming.motifOpacity(progress: 0) == 0)
        #expect(VisualTiming.motifOpacity(progress: 0.20) == 1)
        #expect(VisualTiming.motifOpacity(progress: 0.79) > 0)
        #expect(VisualTiming.motifOpacity(progress: 0.80) == 0)
        #expect(VisualTiming.motifOpacity(progress: 0.99) == 0)
    }

    @Test func multiWordEnhancedLRCSegmentMapsToEachDisplayedWord() {
        let line = TimedLyricLine(
            timestamp: 10,
            text: "show me now",
            words: [
                TimedLyricWord(timestamp: 10, text: "show me"),
                TimedLyricWord(timestamp: 12, text: "now")
            ]
        )

        #expect(WordTimingResolver.position(in: line, lineWordCount: 3, nextLineTimestamp: 13, playbackTime: 11.1) >= 1)
        #expect(WordTimingResolver.position(in: line, lineWordCount: 3, nextLineTimestamp: 13, playbackTime: 12.2) >= 2)
    }
}
