import Foundation
import Testing
@testable import Lyricly

struct VisualLibraryTests {
    private func words(_ line: String) -> [String] { line.split(whereSeparator: \.isWhitespace).map(String.init) }
    private func perform(_ line: String) -> [VisualCue] {
        let w = words(line)
        return VisualPerformanceScore.cues(words: w, range: w.indices)
    }
    private func meaning(_ line: String) -> [VisualMotif] {
        let w = words(line)
        return VisualCueScore.cues(words: w, range: w.indices).map(\.motif)
    }

    @Test func everyFamilyHasArtworkAndFormalSignaturesClaimNoMeaning() {
        #expect(VisualMotif.allCases.count == 384)
        #expect(VisualPerformanceScore.signatures.count == 48)
        #expect(VisualMotif.allCases.filter { !$0.isSignature }.count == 336)
        #expect(Set(VisualMotif.allCases.map(\.family)) == Set(VisualLibraryFamily.allCases))
        for motif in VisualPerformanceScore.signatures {
            #expect(motif.aliases.isEmpty)
            #expect(!VisualSemanticMoment(motif: motif, evidence: "anything").hasGroundedMeaning)
        }
    }

    @Test func everyUnclassifiedPhraseHasAnAuthoredAccentAcrossScripts() {
        for line in ["anything at all", "oh oh oh", "la", "君と夜を歩く", "تمہیں کیا معلوم", "बस यूँ ही", "🎵 hello", "nothing else matters to me"] {
            #expect(!perform(line).isEmpty, "Missing performance: \(line)")
            for range in KineticPhrase.ranges(words(line)) {
                #expect(!VisualPerformanceScore.cues(words: words(line), range: range).isEmpty)
            }
        }
        for line in ["", "   ", "...", "()", "🎵"] { #expect(perform(line).isEmpty) }
        #expect(meaning("君と夜を歩く").isEmpty)
        #expect(perform("君と夜を歩く").allSatisfy { $0.motif.isSignature })
    }

    @Test func signaturesAreStableVariedAndNeverDisplaceEvidence() {
        let line = "one two three four five six seven eight nine ten eleven twelve"
        let score = perform(line)
        #expect(score == perform(line))
        #expect(Set(score.map(\.motif)).count == 3)
        #expect(Set((0..<500).flatMap { perform("unclassified refrain \($0)").map(\.motif) }).count == 48)
        let literal = perform("there is rain over the garden")
        #expect(literal.filter { !$0.motif.isSignature }.map(\.motif) == [.rain, .garden])
        #expect(literal.first?.anchor == 0)
        #expect(literal.first?.motif.isSignature == true)
        for position in stride(from: 0.0, to: 7.0, by: 0.02) {
            #expect(literal.filter { $0.progress(at: position) != nil }.count <= 1)
        }
    }

    @Test func newRelationshipsAndIdiomsHaveConsideredInterpretations() {
        #expect(meaning("Please take my hand") == [.together])
        #expect(meaning("You can count on me") == [.trust])
        #expect(meaning("I am not afraid") == [.courage])
        #expect(meaning("Piece by piece") == [.healing])
        #expect(meaning("I broke your promise") == [.betrayal])
        #expect(meaning("A shooting star") == [.comet])
        #expect(meaning("The setting sun") == [.sunset])
        #expect(meaning("तेरा इंतज़ार है") == [.patience])
        #expect(meaning("हार मत मान") == [.courage])
        for line in ["rock the boat", "head in the clouds", "heart of stone", "a needle in a haystack"] {
            #expect(meaning(line).isEmpty)
            #expect(perform(line).allSatisfy { $0.motif.isSignature })
            #expect(!perform(line).isEmpty)
        }
    }

    @Test func formalScoreUsesTheSameAbsoluteClockAndRejectsInvalidInputs() {
        let cue = perform("just another phrase").first!
        let boundaries = [10.0, 11, 12, 13]
        #expect(cue.state(at: 9.9, boundaries: boundaries) == nil)
        #expect(cue.state(at: 10.5, boundaries: boundaries)?.elapsed == 0.5)
        #expect(cue.state(at: 10.5, boundaries: boundaries)?.progress == cue.state(at: 10.5, boundaries: boundaries)?.progress)
        #expect(cue.state(at: 12.4, boundaries: boundaries) == nil)
        #expect(cue.state(at: 10.5, boundaries: boundaries) != nil)
        #expect(VisualPerformanceScore.cues(words: ["hello"], range: 0..<2).isEmpty)
        #expect(VisualPerformanceScore.cues(words: ["hello"], range: -1..<1).isEmpty)
        #expect(perform(Array(repeating: "hello", count: 257).joined(separator: " ")).isEmpty)
        #expect(perform(String(repeating: "x", count: 16_001)).isEmpty)
        #expect(VisualPerformanceScore.cues(words: ["hello"], range: 0..<1, semanticTags: String(repeating: "x", count: 4096)).isEmpty)
    }

    @Test func completeLongLinesRemainBoundedAndLegacyCuesStillDecode() throws {
        let line = Array(repeating: "something", count: 256).joined(separator: " ")
        let score = perform(line)
        #expect(score.count == 64)
        #expect(score.allSatisfy { $0.anchor >= 0 && $0.end <= 256 && $0.end > Double($0.anchor) })
        let legacy = Data(#"{"motif":"night","anchor":0,"end":1.94,"broken":false}"#.utf8)
        #expect(try JSONDecoder().decode(VisualCue.self, from: legacy).variation == nil)
        let cue = perform("any lyric").first!
        #expect(try JSONDecoder().decode(VisualCue.self, from: JSONEncoder().encode(cue)) == cue)
        for i in 0..<110 { _ = perform("unclassified sample \(i)") }
        #expect(perform(line) == score)
    }
}
