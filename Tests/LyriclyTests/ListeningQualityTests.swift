import AppKit
import SwiftUI
import Testing
@testable import Lyricly

@MainActor struct ListeningQualityTests {
    @Test func structuredWordsAndExplicitSilenceArePreserved() throws {
        let source = """
        version: '1.0'
        lines:
          - text: 'stay with me'
            start_ms: 2000
            end_ms: 5500
            words:
              - {text: 'stay ', start_ms: 2000, end_ms: 2900}
              - {text: 'with ', start_ms: 3000, end_ms: 3800}
              - {text: 'me', start_ms: 4000, end_ms: 5500}
          - text: 'come home'
            start_ms: 10000
        """
        let document = try LyricsDocumentDecoder.decode(lyricsfile:source,syncedLyrics:nil)
        #expect(document.precision == .word)
        #expect(document.lines.map(\.timestamp) == [2,5.5,10])
        #expect(document.lines[0].words.map(\.timestamp) == [2,3,4])
        #expect(document.lines[0].endTimestamp == 5.5)
        #expect(document.lines[1].text.isEmpty)
        #expect(PlaybackPresentation.isGap(lines:document.lines,time:7,duration:20,enhanced:true))
        #expect(WordTimingResolver.boundaries(in:document.lines[0],lineWordCount:3,nextLineTimestamp:10,enhanced:true) == [2,3,4,5.5])
    }

    @Test func unsupportedYamlFallsBackWithoutLosingLyrics() throws {
        for source in ["version: '2.0'\nlines: []", "lines: [", "version: '1.0'\nlines:\n - {text: invalid, start_ms: -1}"] {
            let document = try LyricsDocumentDecoder.decode(lyricsfile:source,syncedLyrics:"[00:02]stay with me")
            #expect(document.precision == .line)
            #expect(document.lines.first?.text == "stay with me")
        }
        let source = """
        version: '1.0'
        lines:
          - text: 'stay with me'
            start_ms: 2000
            words:
              - {text: 'wrong ', start_ms: 2000}
              - {text: 'with ', start_ms: 3000}
              - {text: 'me', start_ms: 4000}
        """
        let document=try LyricsDocumentDecoder.decode(lyricsfile:source,syncedLyrics:nil)
        #expect(document.precision == .line)
        #expect(document.lines[0].words.isEmpty)
        #expect(document.lines[0].text == "stay with me")
    }

    @Test func onlyIndividualValidatedWordsEnableWordEffects() {
        let valid = TimedLyricLine(timestamp: 2, text: "stay with me", words: [
            .init(timestamp: 2,text: "stay"),.init(timestamp: 3,text: "with"),.init(timestamp: 4,text: "me")])
        #expect(WordTimingResolver.hasIndividualWordTiming(valid))
        #expect(!WordTimingResolver.hasIndividualWordTiming(.init(timestamp: 2,text: "stay with me")))
        #expect(!WordTimingResolver.hasIndividualWordTiming(.init(timestamp: 2,text: "stay with me",words: [
            .init(timestamp:2,text:"stay with"),.init(timestamp:4,text:"me")])))
        #expect(!WordTimingResolver.hasIndividualWordTiming(.init(timestamp: 2,text: "stay with me",words: [
            .init(timestamp:2,text:"stay"),.init(timestamp:2,text:"with"),.init(timestamp:4,text:"me")])))
        #expect(!WordTimingResolver.hasIndividualWordTiming(.init(timestamp: 2,text: "stay with me",words: [
            .init(timestamp:2,text:"with"),.init(timestamp:3,text:"stay"),.init(timestamp:4,text:"me")])))
    }

    @Test func seeksAndTrackChangesDoNotCarryOldLyrics() {
        #expect(KineticPhrase.carriesTransition(from:"Song|Artist|1|3",to:"Song|Artist|1|4"))
        #expect(!KineticPhrase.carriesTransition(from:"Song|Artist|1|3",to:"Song|Artist|2|3"))
        #expect(!KineticPhrase.carriesTransition(from:"Song|Artist|1|3",to:"Other|Artist|1|3"))
    }

    @Test func sameSubjectReceivesEvidenceBoundActions() {
        for (line, action) in [("keep your heart open",VisualAction.unfold),
                               ("you broke my heart",.fracture),("my heart is racing",.pulse)] {
            let words=line.split(separator:" ").map(String.init)
            let anchor=words.firstIndex(of:"heart")!
            #expect(VisualAction.resolve(tokens:words,anchor:anchor,lower:0,upper:words.count) == action)
        }
        #expect(VisualAction.resolve(tokens:["my","heart","is","not","racing"],anchor:1,lower:0,upper:5) == nil)
    }

    @Test func lineTimedVisualDoesNotPretendToSingIndividualWords() throws {
        func frame(_ word: Int, wordTimed: Bool) throws -> Data {
            var settings=StudioSettings(); settings.atmosphereStrength=0
            let view=LyricSceneRenderer(style:.visual,palette:.roseNoir,atmosphere:.still,
                previous:"",current:"keep your heart open",next:"",activeWord:word,
                wordPosition:Double(word)+0.5,phase:0,typography:.modern,density:.balanced,typeScale:1,
                trackTitle:"",trackArtist:"",trackProgress:0,trackIsPlaying:false,trackAlbum:"",trackArtworkURL:nil,
                // The song position and the sung word always agree in playback; keep the fixture honest.
                isLarge:false,backdropPulse:0,trackPosition:Double(word)+0.5,wordBoundaries:[0,1,2,3,4],
                frameDate:Date(timeIntervalSince1970:100),settings:settings,supportsWordTiming:wordTimed)
                .frame(width:720,height:405)
            let image=try #require(ImageRenderer(content:view).cgImage)
            var pixels=Data(count:image.width*image.height*4)
            try pixels.withUnsafeMutableBytes { bytes in
                let context=try #require(CGContext(data:bytes.baseAddress,width:image.width,height:image.height,
                    bitsPerComponent:8,bytesPerRow:image.width*4,space:CGColorSpaceCreateDeviceRGB(),
                    bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue))
                context.draw(image,in:CGRect(x:0,y:0,width:image.width,height:image.height))
            }
            return pixels
        }
        /// How many pixels differ visibly between two frames.
        func changed(_ a: Data, _ b: Data) -> Int {
            var count=0
            for i in stride(from:0,to:min(a.count,b.count),by:4)
                where abs(Int(a[i])-Int(b[i]))+abs(Int(a[i+1])-Int(b[i+1]))+abs(Int(a[i+2])-Int(b[i+2])) > 6 { count+=1 }
            return count
        }
        // Not byte-for-byte: macOS finishes preparing a symbol in the background, and around a hundred of its
        // edge pixels can shift between two otherwise identical draws. A sung word moves thousands.
        let still=changed(try frame(0,wordTimed:false),try frame(3,wordTimed:false))
        let sung=changed(try frame(0,wordTimed:true),try frame(3,wordTimed:true))
        print("line-timed pixels changed: \(still)   word-timed: \(sung)")
        #expect(still < 400)
        #expect(sung > 4_000)
    }

    @Test func renderAuthoredCollection() throws {
        let marks: [VisualWordArt.Mark] = [.symbol("heart.fill"),.emoji("💔"),.symbol("moon"),
            .symbol("sun.max"),.symbol("drop"),.symbol("water.waves"),.symbol("cloud.rain"),.symbol("flame"),.symbol("sparkles")]
        #expect(Set(marks.compactMap(VisualWordArt.authoredSubject)).count == 9)
        guard let path=ProcessInfo.processInfo.environment["LYRICLY_COMPOSITION_QA"] else { return }
        let view=Canvas { context, _ in
            for (index,mark) in marks.enumerated() {
                let x=CGFloat(index%3)*260, y=CGFloat(index/3)*260
                VisualWordArt.draw(mark,in:context,rect:CGRect(x:x+65,y:y+30,width:130,height:150),color:Color(red:0.95,green:0.45,blue:0.57))
                context.draw(Text(VisualWordArt.authoredSubject(mark) ?? "").font(.system(size:16)).foregroundStyle(.white),at:CGPoint(x:x+130,y:y+215))
            }
        }.frame(width:780,height:780).background(Color(red:0.04,green:0.035,blue:0.05))
        let image=try #require(ImageRenderer(content:view).cgImage)
        let data=try #require(NSBitmapImageRep(cgImage:image).representation(using:.png,properties:[:]))
        try FileManager.default.createDirectory(atPath:path,withIntermediateDirectories:true)
        try data.write(to:URL(fileURLWithPath:path).appendingPathComponent("authored-collection.png"))
    }
}
