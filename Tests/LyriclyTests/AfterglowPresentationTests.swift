import AppKit
import SwiftUI
import Testing
@testable import Lyricly

@MainActor struct AfterglowPresentationTests {
    @Test func instrumentalGapFinishesItsLightWithoutRevealingTheNextLyric() throws {
        let departing = AfterglowLine(ordinal: 0, text: "let the room breathe", boundaries: [1,2,3,4,5])
        let upcoming = AfterglowLine(ordinal: 1, text: "stay a little longer", boundaries: [10,11,12,13,14])
        let lines = [departing, upcoming]
        #expect(try frame(lines, time: 5.4) != frame([], time: 5.4))
        #expect(try frame(lines, time: 8) == frame([], time: 8))
        #expect(try frame([upcoming], time: 8) == frame([], time: 8))
        #expect(try frame(lines, time: 5.4, still: true) == frame([], time: 5.4, still: true))
        let paused = try frame(lines, time: 5.4)
        _ = try frame(lines, time: 8)
        #expect(try frame(lines, time: 5.4) == paused)
    }

    private func frame(_ lines: [AfterglowLine], time: Double, still: Bool = false) throws -> Data {
        let settings=StudioSettings()
        let phrases=AfterglowScore.phrases(lines:lines)
        let paintings=phrases.map {
            AfterglowPainting(words:$0.words,typography:.modern,density:.balanced,
                              scale:1,palette:.roseNoir,settings:settings)
        }
        // Verify exact playback pixels using the production painter. SwiftUI's
        // asynchronous backdrop compositor is covered by native smoke renders.
        var pixels=Data(count:1280*720*4)
        try pixels.withUnsafeMutableBytes { bytes in
            let context=try #require(CGContext(data:bytes.baseAddress,width:1280,height:720,
                bitsPerComponent:8,bytesPerRow:1280*4,space:CGColorSpaceCreateDeviceRGB(),
                bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue))
            AfterglowPainting.drawFrame(phrases:phrases,paintings:paintings,in:context,time:time,motion:still ? 0 : 1)
        }
        return pixels
    }
}
