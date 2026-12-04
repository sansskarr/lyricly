import Foundation
import Testing
@testable import Lyricly

struct AfterglowTests {
    @Test func departureSelectionVariesWithoutARepeatingRotation() {
        let phrases = (0..<128).map { ordinal in
            AfterglowScore.phrases(lines: [AfterglowLine(ordinal: ordinal, text: "follow the light",
                boundaries: [0, 0.8, 1.6, 2.4])])[0]
        }
        #expect(Set(phrases.map(\.gesture.rawValue)).count == AfterglowGesture.allCases.count)
        #expect(Set(phrases.map(\.direction)).count == 2)
        #expect(!zip(phrases, phrases.dropFirst(8)).allSatisfy { $0.gesture == $1.gesture })
        let changed = AfterglowScore.phrases(lines: [AfterglowLine(ordinal: 0, text: "a different phrase", boundaries: [0, 0.8, 1.6, 2.4])])[0]
        #expect(changed.flight != phrases[0].flight)
        for phrase in phrases { #expect(phrase.flight == phrase.flight) }
    }

    @Test func everyDepartureHasADistinctBoundedPathAndMotionOffIsStill() {
        let origin = AfterglowPoint(x: 780, y: 310), centre = AfterglowPoint(x: 640, y: 360)
        var paths: [[AfterglowPoint]] = []
        for gesture in AfterglowGesture.allCases {
            let flight = (0..<256).map { AfterglowFlight(seed: UInt64($0)) }.first { $0.gesture == gesture }!
            let path = (0...12).map { flight.position(origin: origin, centre: centre, age: Double($0) / 6, lane: 0.4, hero: false, motion: 1) }
            #expect(path.first == origin)
            #expect(path.allSatisfy { $0.x.isFinite && $0.y.isFinite && abs($0.x) < 2500 && abs($0.y) < 1500 })
            #expect(!paths.contains(path))
            paths.append(path)
            #expect(flight.position(origin: origin, centre: centre, age: 0.9, lane: 0.4, hero: false, motion: 0) == origin)
        }
    }

    /// "mercury" is a stored preference value only: Y2K, then Afterglow, now Marquee.
    /// A listener who had that slot selected keeps a working style instead of a reset.
    @Test func oldSceneSelectionNowOpensMarquee() throws {
        #expect(SceneStyle(rawValue: "mercury")?.name == "Marquee")
        #expect(try JSONDecoder().decode(SceneStyle.self, from: Data(#""mercury""#.utf8)) == .mercury)
    }

    @Test func preservesAllWordsAndBoundariesAcrossPhrasePaging() {
        for text in ["Somewhere between the midnight radio and the morning light we found our way back home",
                     "तेरे दिल की बातें सुनूँ", "تم میرے ساتھ رہو", "Let it go (stay with me)"] {
            let words = text.split(whereSeparator: \.isWhitespace).map(String.init)
            let line = AfterglowLine(ordinal: 2, text: text, boundaries: (0...words.count).map { 4 + Double($0) * 0.4 })
            for reading in [false, true] {
                let phrases = AfterglowScore.phrases(lines: [line], fullLine: reading)
                #expect(phrases.flatMap(\.words) == words)
                #expect(phrases.first?.start == 4)
                #expect(phrases.last?.end == line.boundaries.last)
                #expect(zip(phrases, phrases.dropFirst()).allSatisfy { $0.end == $1.start })
            }
        }
    }

    @Test func absoluteClockDoesNotRevealEarlyOrKeepExpiredWords() {
        let lines = [AfterglowLine(ordinal: 0, text: "stay close", boundaries: [2, 3, 4]),
                     AfterglowLine(ordinal: 1, text: "like light", boundaries: [4, 5, 6], final: true)]
        let phrases = AfterglowScore.phrases(lines: lines)
        #expect(AfterglowScore.visible(phrases, at: 1.99).isEmpty)
        #expect(AfterglowScore.visible(phrases, at: 3.9).count == 1)
        #expect(AfterglowScore.visible(phrases, at: 4.1).count == 2)
        #expect(phrases[0].sharpOpacity(at: 4.5) == 0)
        #expect(AfterglowScore.visible(phrases, at: 8.8).isEmpty)
        let before = AfterglowScore.visible(phrases, at: 4.3)
        _ = AfterglowScore.visible(phrases, at: 8.8)
        #expect(AfterglowScore.visible(phrases, at: 4.3) == before)
        #expect(phrases[1].final)
        #expect(phrases[1].lifetime == 2.55)
    }

    @Test func departureNeverCutsOffTheLastSungWordAndStaggerIsBounded() {
        let phrase = AfterglowScore.phrases(lines: [AfterglowLine(ordinal: 0, text: "stay close", boundaries: [2, 3, 7])])[0]
        #expect(phrase.sharpOpacity(at: 6.9, unit: 1) == 1)
        #expect(phrase.departure(unit: 1) >= 7)
        #expect(phrase.departure(unit: 255) <= 7.12)
    }

    @Test func invalidTimingCannotEnterTheRenderer() {
        let invalid = [
            AfterglowLine(ordinal: 0, text: "stay close", boundaries: [0, 0, 2]),
            AfterglowLine(ordinal: 0, text: "stay close", boundaries: [0, .nan, 2]),
            AfterglowLine(ordinal: 0, text: "stay close", boundaries: [-1, 0, 2]),
            AfterglowLine(ordinal: Int.max, text: "stay close", boundaries: [0, 1, 2]),
            AfterglowLine(ordinal: 0, text: "stay close", boundaries: [0, 1]),
            AfterglowLine(ordinal: 0, text: "", boundaries: [0, 1])
        ]
        #expect(AfterglowScore.phrases(lines: invalid).isEmpty)
        #expect(AfterglowScore.visible([], at: .infinity).isEmpty)
    }

    @Test func densePassageHasFiniteVisualHistory() {
        let lines = (0..<6).map { AfterglowLine(ordinal: $0, text: "go", boundaries: [Double($0) * 0.2, Double($0 + 1) * 0.2]) }
        #expect(AfterglowScore.visible(AfterglowScore.phrases(lines: lines), at: 1.1).count == 3)
    }

    @Test func saverWindowContainsPastLightButNotInventedGapLyrics() {
        let lines = LRCParser.parse("[00:02.00]stay close\n[00:04.00]\n[00:08.00]like light\n[00:10.00]")
        let window = PlaybackPresentation.afterglowWindow(lines: lines, time: 4.1, enhanced: false)
        #expect(window.map(\.text) == ["stay close", "like light"])
        #expect(window[0].boundaries.last == 4)
        #expect(window[1].boundaries.first == 8)
        #expect(window[1].final)
        #expect(AfterglowScore.visible(AfterglowScore.phrases(lines: window), at: 7).isEmpty)
        // "stay close": the line's two seconds are shared by syllables, so the longer word gets the longer share.
        let shared = PlaybackPresentation.afterglowWindow(lines: lines, time: 3, enhanced: false).first?.boundaries ?? []
        #expect(shared.count == 3 && shared.first == 2 && shared.last == 4)
        #expect(shared.count == 3 && shared[1] > 2.5 && shared[1] < 3)
    }

    @Test func snapshotTransportsAnIdenticalDeterministicScore() throws {
        let json = #"{"title":"Song","artist":"Artist","previousLine":"","currentLine":"stay close","nextLine":"","activeWordIndex":1,"isPlaying":false,"isAmbient":false}"#
        var snapshot = try JSONDecoder().decode(LyricSnapshot.self, from: Data(json.utf8))
        #expect(snapshot.afterglowLines == nil)
        snapshot.afterglowLines = [AfterglowLine(ordinal: 0, text: "stay close", boundaries: [2, 3, 4], final: true)]
        let transported = try JSONDecoder().decode(LyricSnapshot.self, from: JSONEncoder().encode(snapshot))
        #expect(transported.afterglowLines == snapshot.afterglowLines)
        #expect(AfterglowScore.phrases(lines: transported.afterglowLines!) == AfterglowScore.phrases(lines: snapshot.afterglowLines!))
        #expect(AfterglowScore.phrases(lines: transported.afterglowLines!).map(\.flight) == AfterglowScore.phrases(lines: snapshot.afterglowLines!).map(\.flight))
    }
}
