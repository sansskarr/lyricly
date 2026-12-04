import Foundation
import Testing
@testable import Lyricly

struct VisualExpansionTests {
    @Test func allArtworkHasBoundedOpticalCorrections() {
        #expect(Set(VisualArtworkOptics.profiles.keys) == Set(VisualMotif.allCases))
        for profile in VisualArtworkOptics.profiles.values {
            #expect(profile.scale.isFinite && (0.86...1.15).contains(profile.scale))
            #expect(profile.x.isFinite && abs(profile.x) <= 13)
            #expect(profile.y.isFinite && abs(profile.y) <= 13)
        }
    }
    private func score(_ line: String) -> [VisualCue] {
        let words = line.split(whereSeparator: \.isWhitespace).map(String.init)
        return VisualCueScore.cues(words: words, range: words.indices)
    }
    private struct Probe: Decodable {
        let id: String
        let line: String
        let expected: [String]
    }

    @Test func authoredCorpusKeepsMeaningAndIdiomsGrounded() throws {
        let url = Bundle.module.url(forResource: "VisualCoverage", withExtension: "json")!
        let probes = try JSONDecoder().decode([Probe].self, from: Data(contentsOf: url))
        #expect(probes.count >= 900)
        for probe in probes {
            #expect(score(probe.line).map { $0.motif.rawValue } == probe.expected, "\(probe.id): \(probe.line)")
        }
    }
    @Test func everyExpandedStudyHasItsOwnFiniteGeometry() {
        #expect(VisualExpandedCatalog.entries.count == 256)
        for study in VisualArtworkStudy.allCases {
            let entries = VisualExpandedCatalog.entries.values.filter { $0.study == study }
            let count = study == .formal ? 32 : 16
            #expect(entries.count == count)
            #expect(Set(entries.map(\.form)) == Set(1...count))
        }
        for (motif, entry) in VisualExpandedCatalog.entries {
            #expect(motif.family == entry.family)
            #expect(motif.aliases == entry.aliases)
        }
        #expect(VisualMotif.solarSystem.title == "Solar System")
        #expect(VisualMotif.signatureCrescentWeave.title == "Crescent Weave")
    }
    @Test func longestEvidenceWinsAndRepeatedPhrasesRemainInReadingOrder() {
        #expect(score("never give up").map(\.motif) == [.resilience])
        #expect(score("made for each other").map(\.motif) == [.devotion])
        #expect(score("take my breath away").map(\.motif) == [.desire])
        let cues = score("miss you in the rain then miss you")
        #expect(cues.map(\.motif) == [.distance, .rain, .distance])
        #expect(cues.map(\.anchor) == [0,4,6])
        let words = "miss you in the rain then miss you".split(separator: " ").map(String.init)
        #expect(VisualCueScore.cues(words: words, range: 6..<8).first?.anchor == 6)
        for position in stride(from: 0.0, to: 8, by: 0.04) {
            #expect(cues.filter { $0.progress(at: position) != nil }.count <= 1)
        }
    }
    @Test func contextualActionsRespectNegationAndNeighbouringSubjects() {
        let probes: [(String, VisualAction)] = [
            ("the flower rises",.rise), ("the flower falls",.descend),
            ("the train arrives",.arrive), ("the train departs",.depart),
            ("the feather drifts",.drift), ("the wheel spins",.turn),
            ("my heart beats",.pulse), ("the flower opens",.unfold),
            ("the crystal shatters",.fracture), ("the clouds gather",.converge),
            ("the clouds scatter",.separate), ("the wolf rests",.settle)
        ]
        #expect(probes.count == VisualAction.allCases.count)
        for (line, action) in probes { #expect(score(line).first?.action == action, "\(line)") }
        for line in ["the flower never falls", "the flower doesn't open", "the flower will not rise", "फूल नहीं गिरते", "फूल गिरते नहीं"] {
            #expect(score(line).first?.action == nil, "\(line)")
        }
        #expect(score("the bird rises while the ocean rests").map(\.action) == [.rise,.settle])
        #expect(score("फूल गिरते नहीं").map(\.motif) == [.bloom])
        #expect(score("my heart is not broken").map(\.motif) == [.affection])
        #expect(score("my heart is not broken").first?.broken == false)
    }
    @Test func contextualCueSurvivesSnapshotCodingAndKeepsAbsoluteClock() throws {
        let cue = score("the flower opens").first!
        #expect(cue.action == .unfold)
        #expect(try JSONDecoder().decode(VisualCue.self, from: JSONEncoder().encode(cue)) == cue)
        let legacy = Data(#"{"motif":"night","anchor":0,"end":1.94,"broken":false}"#.utf8)
        #expect(try JSONDecoder().decode(VisualCue.self, from: legacy).action == nil)
        let boundaries = [0.0,0.8,1.6,2.4]
        #expect(abs((cue.state(at: 1, boundaries: boundaries)?.elapsed ?? 0) - 0.2) < 0.0001)
        #expect(cue.state(at: 2.4, boundaries: boundaries) == nil)
    }
}
