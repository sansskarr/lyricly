import AppKit
import SwiftUI
import Testing
@testable import Lyricly

@MainActor struct WordHighlightTests {
    @Test func highlightPreferencesRemainBackwardCompatible() throws {
        let legacy=try JSONDecoder().decode(StudioSettings.self,from:Data("{}".utf8))
        #expect(legacy.wordHighlight == .sweep)
        for mode in StudioWordHighlight.allCases {
            var settings=StudioSettings(); settings.wordHighlight=mode
            #expect(try JSONDecoder().decode(StudioSettings.self,from:JSONEncoder().encode(settings)) == settings)
        }
        let unknown=try JSONDecoder().decode(StudioSettings.self,from:Data(#"{"wordHighlight":"future"}"#.utf8))
        #expect(unknown.wordHighlight == .sweep)
    }

    @Test func highlightsChangePixelsAndNoneKeepsWordsUniform() throws {
        let frames=try StudioWordHighlight.allCases.map { try frame($0,active:1) }
        #expect(Set(frames).count == 4)
        // The scene above keeps time with every word; with highlighting off, the lyric itself must not change.
        #expect(try lyricBand(frame(.none,active:0)) == lyricBand(frame(.none,active:2)))
        #expect(try frame(.colour,active:0) != frame(.colour,active:2))
    }

    /// Rows 300..<380 of the 720 × 405 frame: the lyric, below every scene.
    private func lyricBand(_ pixels: Data) -> Data { pixels.subdata(in:(300*720*4)..<(380*720*4)) }

    private func frame(_ highlight: StudioWordHighlight,active:Int) throws -> Data {
        var settings=StudioSettings(); settings.wordHighlight=highlight
        let view=SculptureScene(previous:"",current:"keep it simple",next:"",activeWord:active,
            wordPosition:Double(active)+0.5,playing:false,typography:.modern,density:.balanced,
            wordBoundaries:[0,1,2,3],playbackTime:2.5,palette:.roseNoir,settings:settings)
            .frame(width:720,height:405).background(Color.black)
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
}
