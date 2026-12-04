import Testing
@testable import Lyricly

struct VisualScoreTests {
    @Test func phraseHandoffDoesNotKeepTwoLegibleSentencesOverlaid() {
        #expect(KineticPhrase.entrance(elapsed: 0) == 0)
        #expect(KineticPhrase.departure(elapsed: 0.18) == 0)
        #expect(KineticPhrase.entrance(elapsed: 1, word: 3) == 1)
        #expect(KineticPhrase.entrance(elapsed: .nan) == 0)
        for time in stride(from: 0.0, through: 0.7, by: 0.01) {
            #expect(KineticPhrase.entrance(elapsed: time) + KineticPhrase.departure(elapsed: time) <= 1)
        }
    }

    @Test func scoringRejectsUnboundedInputAndCacheDoesNotChangeResults() {
        #expect(score(Array(repeating: "heart", count: 257).joined(separator: " ")).isEmpty)
        #expect(score(String(repeating: "a", count: 16_001)).isEmpty)
        #expect(score("rain", tags: String(repeating: "a", count: 4096)).isEmpty)
        let expected = score("Night turns to rain outside my home")
        for index in 0..<100 { _ = score("\(index) night") }
        #expect(score("Night turns to rain outside my home") == expected)
    }

    @Test func catalogIsCompleteAndAliasesCannotSilentlyOverride() {
        #expect(VisualMotif.allCases.count == 384)
        #expect(VisualCueScore.catalogVersion == 10)
        #expect(VisualCueScore.aliasOwners.values.allSatisfy { $0.count == 1 })
        for motif in VisualMotif.allCases {
            for alias in motif.aliases.split(separator: " ") {
                #expect(score(String(alias)).first?.motif == motif)
            }
        }
    }

    @Test func idiomsDoNotShowLiteralObjects() {
        for line in ["On the other hand", "Give me a hand", "The key to everything", "Call it what you want", "A train of thought", "Book a room", "Sleep on it", "Stars of the show", "A chain of events"] {
            #expect(score(line).isEmpty, "Unexpected graphic for: \(line)")
        }
        #expect(score("A camera by the window").map(\.motif) == [.camera, .window])
        #expect(score("The key unlocks the door").map(\.motif) == [.key, .door])
    }

    @Test func playbackScoredCuesAgreeAcrossFreshViewsPauseAndSeek() {
        let cue = VisualCue(motif: .night, anchor: 1, end: 3.25, broken: false)
        let boundaries = [10.0, 11, 12, 13, 14]
        #expect(cue.state(at: 10.9, boundaries: boundaries) == nil)
        let state = cue.state(at: 11.5, boundaries: boundaries)
        #expect(state?.elapsed == 0.5)
        #expect(state?.progress == 0.5 / 2.25)
        // Opening another view or pausing doesn't introduce a new clock.
        #expect(cue.state(at: 11.5, boundaries: boundaries)?.progress == state?.progress)
        #expect(cue.state(at: 13.25, boundaries: boundaries) == nil)
        #expect(cue.state(at: 11.5, boundaries: boundaries) != nil)
        #expect(cue.state(at: .nan, boundaries: boundaries) == nil)
        #expect(cue.state(at: 11.5, boundaries: [10, 11, 11, 13, 14]) == nil)
        #expect(cue.state(at: 11.5, boundaries: []) == nil)
    }

    @Test func longHeldWordsExpireFromPlaybackAndFinishTheirMotion() {
        let cue = VisualCue(motif: .affection, anchor: 0, end: 1.94, broken: false)
        let boundaries = [0.0, 10, 20]
        #expect(cue.state(at: 2.4, boundaries: boundaries) == nil)
        #expect(cue.state(at: 7, boundaries: boundaries) == nil)
        let state = cue.state(at: 2.2, boundaries: boundaries)
        #expect((state?.progress ?? 0) > 0.9)
        #expect(cue.state(at: 0.5, boundaries: boundaries) != nil)
    }
    private func score(_ line: String, tags: String = "") -> [VisualCue] {
        let words = line.split(whereSeparator: \.isWhitespace).map(String.init)
        return VisualCueScore.cues(words: words, range: words.indices, semanticTags: tags)
    }

    @Test func differentIdeasGetOrderedNonOverlappingMoments() {
        let cues = score("Night turns to rain outside my home")
        #expect(cues.map(\.motif) == [.night, .rain, .home])
        #expect(cues.map(\.anchor) == [0, 3, 6])
        for position in stride(from: 0.0, to: 8.0, by: 0.05) {
            #expect(cues.filter { $0.progress(at: position) != nil }.count <= 1)
        }
        #expect(cues.filter { $0.progress(at: 3.5) != nil }.first?.motif == .rain)
        #expect(cues.allSatisfy { $0.progress(at: 8) == nil })
    }

    @Test func relationshipMeaningWorksWithoutSubjectKeywords() {
        #expect(score("You are miles away").first?.motif == .distance)
        #expect(score("We found each other").first?.motif == .together)
        #expect(score("Just let me go").first?.motif == .freedom)
        #expect(score("तेरे बिना अधूरा हूँ").first?.motif == .distance)
        #expect(score("tere bina jeena").first?.motif == .distance)
        #expect(score("I lost my phone").map(\.motif) == [.connection])
        #expect(score("every time I leave").isEmpty)
        #expect(score("I can feel you close").first?.motif == .together)
        #expect(score("The room held its breath").first?.motif == .silence)
        #expect(score("The lights went out").first?.motif == .light)
    }

    @Test func inferredCuesRequireExactEvidenceAndBelongToTheirLine() {
        let line = "You pulled me backwards"
        let brief = VisualSemanticBrief(line: line, moments: [.init(motif: .memory, evidence: "pulled me backwards")])
        #expect(score(line, tags: brief.encoded).first?.motif == .memory)
        #expect(score(line, tags: brief.encoded).first?.anchor == 1)
        #expect(score("A completely unrelated lyric", tags: brief.encoded).isEmpty)
        let fabricated = VisualSemanticBrief(line: line, moments: [.init(motif: .ocean, evidence: "sea")])
        #expect(score(line, tags: fabricated.encoded).isEmpty)
        #expect(score(line, tags: "{invalid-json").isEmpty)
        #expect(VisualSemanticMoment(motif: .rain, evidence: "rain").anchor(in: ["brain"]) == nil)
    }

    @Test func modelRelationshipOverridesLiteralWordsInItsEvidence() {
        let line = "A chain of memories"
        let brief = VisualSemanticBrief(line: line, moments: [.init(motif: .memory, evidence: "chain of memories")])
        #expect(score(line, tags: brief.encoded).map(\.motif) == [.memory])
    }

    @Test func repeatedAliasesDoNotRestartTheSameGraphic() {
        #expect(score("love loving lover").count == 1)
        #expect(score("My broken heart").count == 1)
        #expect(score("My broken heart").first?.broken == true)
        #expect(score("snowflake heartless brain").isEmpty)
        #expect(VisualCueScore.cues(words: ["rain"], range: 0..<2).isEmpty)
    }

    @Test func authoredExpansionDistinguishesNearbyMeanings() {
        #expect(score("Tears fall by the window").map(\.motif) == [.tears, .fall, .window])
        #expect(score("Dream of dancing in the rain").map(\.motif) == [.dream, .dance, .rain])
        #expect(score("The storm moves across the river").map(\.motif) == [.storm, .river])
        #expect(score("Smoke shadows touch the glass").map(\.motif) == [.smoke, .shadow, .touch])
        #expect(score("We rise and return").isEmpty)
        #expect(score("आँसू खिड़की पर").map(\.motif) == [.tears, .window])
        #expect(score("ख्वाबों की नदी").map(\.motif) == [.dream, .river])
    }

    @Test func commonFallPhrasesDoNotShowAPlummetingLeaf() {
        #expect(score("I fall in love").map(\.motif) == [.affection])
        #expect(score("We are falling apart").map(\.motif) == [.fracture])
        #expect(score("The leaves fall").map(\.motif) == [.forest, .fall])
        #expect(score("brainstorming by the window").map(\.motif) == [.window])
        #expect(score("Tear down the walls").map(\.motif) == [.wall])
    }
}
