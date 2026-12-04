import Foundation
import Testing
@testable import Lyricly

struct PlaybackReliabilityTests {
    let start = Date(timeIntervalSince1970: 1000)

    @Test func graphicWordBoundariesUseRealOrEstimatedTiming() {
        let plain = TimedLyricLine(timestamp: 10, text: "rain in my window")
        // One time for the whole line: the words share it by how long each takes to sing.
        let estimated = WordTimingResolver.boundaries(in: plain, lineWordCount: 4, nextLineTimestamp: 14, enhanced: false)
        #expect(estimated.count == 5 && estimated.first == 10 && estimated.last == 14)
        let shares = zip(estimated, estimated.dropFirst()).map { $1 - $0 }
        #expect(shares.allSatisfy { $0 > 0.5 } && shares[3] > shares[0] && abs(shares[0] - shares[1]) < 0.001)
        let enhanced = TimedLyricLine(timestamp: 10, text: "rain in my window", words: [
            .init(timestamp: 10, text: "rain"), .init(timestamp: 11, text: "in my"), .init(timestamp: 13, text: "window")
        ])
        #expect(WordTimingResolver.boundaries(in: enhanced, lineWordCount: 4, nextLineTimestamp: 14, enhanced: true) == [10, 11, 12, 13, 14])
        #expect(WordTimingResolver.boundaries(in: plain, lineWordCount: 0, nextLineTimestamp: 14, enhanced: false).isEmpty)
    }

    @Test func playbackFreezesAndCannotRunBeyondTrackOrSourceTimeout() {
        #expect(PlaybackPresentation.position(sample: 10, sampledAt: start, now: start.addingTimeInterval(2), playing: true, duration: 100) == 12)
        #expect(PlaybackPresentation.position(sample: 10, sampledAt: start, now: start.addingTimeInterval(2), playing: false, duration: 100) == 10)
        #expect(PlaybackPresentation.position(sample: 10, sampledAt: start, now: start.addingTimeInterval(50), playing: true, duration: 100) == 13)
        #expect(PlaybackPresentation.position(sample: 99, sampledAt: start, now: start.addingTimeInterval(2), playing: true, duration: 100) == 100)
        #expect(PlaybackPresentation.position(sample: .nan, sampledAt: start, now: start, playing: true, duration: 100) == 0)
        #expect(PlaybackPresentation.position(sample: -2, sampledAt: start, now: start, playing: false, duration: 100) == 0)
    }

    @Test func introGapOutroAndBackwardsSeekResolveWithoutHistory() {
        let lines = LRCParser.parse("[00:10]first\n[00:12]\n[00:20]second")
        #expect(lines.count == 3)
        #expect(PlaybackPresentation.isGap(lines: lines, time: 9, duration: 30))
        #expect(PlaybackPresentation.nextLyricStart(lines: lines, time: 9) == 10)
        #expect(!PlaybackPresentation.isGap(lines: lines, time: 10, duration: 30))
        #expect(PlaybackPresentation.isGap(lines: lines, time: 13, duration: 30))
        #expect(PlaybackPresentation.nextLyricStart(lines: lines, time: 13) == 20)
        #expect(PlaybackPresentation.nextLyricStart(lines: lines, time: 21) == nil)
        #expect(PlaybackPresentation.lineIndex(lines: lines, time: 21) == 2)
        #expect(PlaybackPresentation.lineIndex(lines: lines, time: 11) == 0)
        #expect(!PlaybackPresentation.isGap(lines: lines, time: 30, duration: 30))
        #expect(PlaybackPresentation.isGap(lines: [], time: 1, duration: 30))
        #expect(PlaybackPresentation.lineIndex(lines: lines, time: .nan) == nil)
        #expect(PlaybackPresentation.nextLyricStart(lines: lines, time: .nan) == nil)
    }

    @Test func finalWordHoldsAcrossOutroPauseAndCompletionButNotSeekOrNewTrack() {
        let lines = LRCParser.parse("[00:10]first line\n[00:12]\n[00:20]stay with me\n[00:24]\n[00:28]")
        #expect(PlaybackPresentation.finalLyricHoldIndex(lines: lines, time: 23, enhanced: false) == nil)
        for time in [24.0, 26, 30, 300] {
            #expect(PlaybackPresentation.finalLyricHoldIndex(lines: lines, time: time, enhanced: false) == 2)
            #expect(!PlaybackPresentation.isGap(lines: lines, time: time, duration: 30))
        }
        #expect(PlaybackPresentation.finalLyricHoldIndex(lines: lines, time: 13, enhanced: false) == nil)
        #expect(PlaybackPresentation.isGap(lines: lines, time: 13, duration: 30))
        #expect(PlaybackPresentation.finalLyricHoldIndex(lines: [], time: 300, enhanced: false) == nil)
        #expect(PlaybackPresentation.finalLyricHoldIndex(lines: lines, time: .nan, enhanced: false) == nil)
        let nextSong = LRCParser.parse("[00:08]new song")
        #expect(PlaybackPresentation.finalLyricHoldIndex(lines: nextSong, time: 0, enhanced: false) == nil)
        #expect(PlaybackPresentation.nextLyricStart(lines: nextSong, time: 0) == 8)
        let enhanced = LRCParser.parse("[00:20]<00:20>stay <00:22>with <00:23>me\n[00:25]")
        #expect(PlaybackPresentation.finalLyricHoldIndex(lines: enhanced, time: 24, enhanced: true) == nil)
        #expect(PlaybackPresentation.finalLyricHoldIndex(lines: enhanced, time: 25, enhanced: true) == 0)
    }

    @Test func countdownOnlyIntroducesTheTrack() {
        let lines=LRCParser.parse("[00:00]\n[00:10]first line\n[00:12]\n[00:27]second line\n[00:30]")
        for time in [0.0,5,9.9] { #expect(PlaybackPresentation.introLyricStart(lines:lines,time:time) == 10) }
        for time in [10.0,12,13,17,23,24,25,27,30,300] {
            #expect(PlaybackPresentation.introLyricStart(lines:lines,time:time) == nil)
        }
        // A seek into a gap must not masquerade as a fresh intro; seeking back restores it.
        #expect(PlaybackPresentation.introLyricStart(lines:lines,time:8) == 10)
        #expect(PlaybackPresentation.introLyricStart(lines:[],time:0) == nil)
        #expect(PlaybackPresentation.introLyricStart(lines:lines,time:.nan) == nil)
        #expect(PlaybackPresentation.introLyricStart(lines:lines,time:-1) == nil)
        let nextSong=LRCParser.parse("[00:06]new song")
        #expect(PlaybackPresentation.introLyricStart(lines:nextSong,time:0) == 6)
    }

    @Test func repeatedEnhancedLinesShiftWordTimes() {
        let lines = LRCParser.parse("[00:02][00:12]<00:02>hello <00:03>again")
        #expect(lines.count == 2)
        #expect(lines[1].words.map(\.timestamp) == [12, 13])
        #expect(WordTimingResolver.position(in: lines[1], lineWordCount: 2, nextLineTimestamp: 15, playbackTime: 13.5) > 1)
    }

    @Test func malformedTimesRejectedAndEqualTimesRemainStable() {
        #expect(LRCParser.parse("[00:99]bad").isEmpty)
        let lines = LRCParser.parse("[00:02]one\n[00:02]two\n[00:02]")
        #expect(lines.map(\.text) == ["one", "two", ""])
        #expect(PlaybackPresentation.isGap(lines: lines, time: 2, duration: 5))
    }


    @Test func nonLatinPhrasesPreserveClustersAndWordOrder() {
        for line in ["तुम मेरे साथ रहो", "दिल की बातें सुनो", "تم میرے ساتھ رہو", "君と夜を歩く", "dil ki baat सुनो"] {
            #expect(KineticPhrase.needsNativeShaping(line))
            let words = line.split(whereSeparator: \.isWhitespace).map(String.init)
            #expect(KineticPhrase.ranges(words).flatMap { Array(words[$0]) } == words)
        }
        #expect(!KineticPhrase.needsNativeShaping("dil ki baat suno"))
        #expect(!KineticPhrase.needsNativeShaping("café tonight"))
    }

    @Test func snapshotFreshnessAndBackwardCompatibleDecoding() throws {
        let oldJSON = """
        {"title":"Song","artist":"Artist","previousLine":"","currentLine":"Hello","nextLine":"","activeWordIndex":0,"isPlaying":true,"isAmbient":false}
        """
        var snapshot = try JSONDecoder().decode(LyricSnapshot.self, from: Data(oldJSON.utf8))
        #expect(snapshot.holdsFinalLyric == nil)
        #expect(!snapshot.isFresh(at: start))
        snapshot.generatedAt = start
        #expect(snapshot.isFresh(at: start.addingTimeInterval(4)))
        #expect(!snapshot.isFresh(at: start.addingTimeInterval(6)))
        #expect(!snapshot.isFresh(at: start.addingTimeInterval(-10)))
        snapshot.holdsFinalLyric = true
        snapshot.visualFamily = "light"
        snapshot.playbackID = "song|seek2|line3"
        #expect(try JSONDecoder().decode(LyricSnapshot.self, from: JSONEncoder().encode(snapshot)) == snapshot)
    }

    @Test func staleTransportCannotShadowCurrentScreenSaverState() throws {
        let json = """
        {"title":"Song","artist":"Artist","previousLine":"","currentLine":"Hello","nextLine":"","activeWordIndex":0,"isPlaying":true,"isAmbient":false,"scene":"ship","activeWordPosition":0.2}
        """
        var stale = try JSONDecoder().decode(LyricSnapshot.self, from: Data(json.utf8))
        stale.generatedAt = start.addingTimeInterval(-20)
        var older = stale
        older.generatedAt = start.addingTimeInterval(-1)
        let currentJSON = json.replacingOccurrences(of: "\"ship\"", with: "\"visual\"")
            .replacingOccurrences(of: ":0.2", with: ":0.8")
        var current = try JSONDecoder().decode(LyricSnapshot.self, from: Data(currentJSON.utf8))
        current.generatedAt = start
        current.visualTags = VisualSemanticBrief(line: "Hello", moments: []).encoded
        #expect(current.scene == "visual")
        #expect(current.activeWordPosition == 0.8)
        #expect(LyricSnapshot.freshest(in: [stale, current, older], at: start) == current)
        #expect(LyricSnapshot.freshest(in: [stale], at: start) == nil)
        #expect(LyricSnapshot.freshest(in: [], at: start) == nil)
        #expect(try JSONDecoder().decode(LyricSnapshot.self, from: JSONEncoder().encode(current)) == current)
    }
    @Test func snapshotClockUsesAbsoluteWordBoundaries() throws {
        let json = #"{"title":"Song","artist":"Artist","previousLine":"","currentLine":"stay with me","nextLine":"","activeWordIndex":0,"isPlaying":true,"isAmbient":false}"#
        var snapshot=try JSONDecoder().decode(LyricSnapshot.self,from:Data(json.utf8))
        snapshot.wordBoundaries=[10,10.2,11,12]
        #expect(snapshot.wordPosition(at:9) == 0)
        #expect(abs((snapshot.wordPosition(at:10.6) ?? -1)-1.5)<0.0001)
        #expect(snapshot.wordPosition(at:13) == 2.999)
        #expect(snapshot.wordPosition(at:.nan) == nil)
        snapshot.holdsFinalLyric=true
        #expect(snapshot.wordPosition(at:10.6) == 2.999)
        snapshot.holdsFinalLyric=false
        snapshot.wordBoundaries=[10,10,11,12]
        #expect(snapshot.wordPosition(at:10) == nil)
        snapshot.wordBoundaries=[10,11]
        #expect(snapshot.wordPosition(at:10) == nil)
    }

}
