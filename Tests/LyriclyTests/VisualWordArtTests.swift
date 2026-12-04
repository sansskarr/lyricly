import AppKit
import SwiftUI
import Testing
@testable import Lyricly

@MainActor struct VisualWordArtTests {
    private func mark(_ motif:VisualMotif,_ word:String,broken:Bool=false)->VisualWordArt.Mark? {
        VisualWordArt.mark(for:VisualCue(motif:motif,anchor:0,end:1.94,broken:broken),words:[word])
    }
    @Test func everyNativeMarkExists() {
        for (motif,name) in VisualWordArt.symbols {
            #expect(VisualWordArt.nativeImage(name) != nil,"Missing \(motif): \(name)")
        }
        for (word,mark) in VisualWordArt.precise {
            if case .symbol(let name)=mark { #expect(VisualWordArt.nativeImage(name) != nil,"Missing \(word): \(name)") }
        }
    }
    @Test func evidenceWordPreservesTheObject() {
        #expect(mark(.light,"sun") == .symbol("sun.max"))
        #expect(mark(.light,"light") == .symbol("lightbulb"))
        #expect(mark(.ocean,"water") == .symbol("drop"))
        #expect(mark(.ocean,"ocean") == .symbol("water.waves"))
        #expect(mark(.bloom,"rose") == .emoji("🌹"))
        #expect(mark(.bloom,"flower") == .emoji("🌸"))
        #expect(mark(.connection,"internet") == .symbol("network"))
        #expect(mark(.connection,"phone") == .symbol("phone"))
        #expect(mark(.forest,"leaf") == .symbol("leaf"))
        #expect(mark(.forest,"tree") == .symbol("tree"))
    }
    @Test func unsupportedMeaningsNeverGetAnInventedObject() {
        for motif in VisualPerformanceScore.signatures { #expect(mark(motif,"anything") == nil) }
        #expect(mark(.fracture,"broken") == nil)
        #expect(mark(.confusion,"confused") == nil)
        #expect(mark(.jealousy,"jealous") == nil)
        #expect(mark(.affection,"heart",broken:true) == .emoji("💔"))
    }
    @Test func everyExactObjectReachesTheShippingSelector() {
        var owners=Set<String>()
        for entry in VisualLiteralLexicon.entries {
            for raw in entry.words.split(separator:" ") {
                let word=String(raw)
                #expect(owners.insert(word).inserted,"Duplicate exact word: \(word)")
                let cues=VisualCueScore.cues(words:[word],range:0..<1)
                #expect(cues.first?.motif == entry.motif,"Wrong meaning: \(word)")
                if let cue=cues.first {
                    let expected=entry.symbol.map(VisualWordArt.Mark.symbol) ?? entry.emoji.map(VisualWordArt.Mark.emoji)
                    #expect(VisualWordArt.mark(for:cue,words:[word]) == expected,"Wrong picture: \(word)")
                }
            }
        }
    }

    @Test func artworkStaysForTheWholeDisplayedLyric() throws {
        for reading in [false,true] {
            for motion in [0.0,1.0] {
                for position in [0.0,2.3,3.9,12.0] {
                    var settings=StudioSettings()
                    if reading { settings.composition = .reading }
                    let scene=SculptureScene(previous:"",current:"keep your heart open",next:"",
                        activeWord:min(3,Int(position)),wordPosition:position,playing:false,
                        typography:.modern,density:.balanced,wordBoundaries:[0,1,2,3,4],
                        playbackTime:position,palette:.roseNoir,settings:settings,motionAmount:motion)
                        .frame(width:720,height:405).background(Color.black)
                    let renderer=ImageRenderer(content:scene)
                    let image=try #require(renderer.cgImage)
                    var pixels=[UInt8](repeating:0,count:image.width*image.height*4)
                    let count=try pixels.withUnsafeMutableBytes { bytes in
                        let context=try #require(CGContext(data:bytes.baseAddress,width:image.width,height:image.height,
                            bitsPerComponent:8,bytesPerRow:image.width*4,space:CGColorSpaceCreateDeviceRGB(),
                            bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue))
                        context.draw(image,in:CGRect(x:0,y:0,width:image.width,height:image.height))
                        var rosePixels=0
                        for offset in stride(from:0,to:bytes.count,by:4) {
                            // The heart is saturated rose; lyric glyphs are neutral cream.
                            let red=Int(bytes[offset])
                            let green=Int(bytes[offset+1])
                            let blue=Int(bytes[offset+2])
                            if red>150 && red>green*2 && blue>40 { rosePixels += 1 }
                        }
                        return rosePixels
                    }
                    #expect(count>500,"Heart missing: reading=\(reading), motion=\(motion), position=\(position)")
                }
            }
        }
    }

    @Test func literalSelectionKeepsTheExistingMeaningAndClock() {
        let words=["Keep","your","heart","open"]
        let cues=VisualCueScore.cues(words:words,range:words.indices)
        #expect(cues.count == 1)
        let cue=cues[0]
        #expect(VisualWordArt.mark(for:cue,words:words) == .symbol("heart.fill"))
        #expect(cue.state(at:1,boundaries:[0,1,2,3,4]) == nil)
        #expect(cue.state(at:2.3,boundaries:[0,1,2,3,4]) != nil)
        #expect(cue.state(at:4.5,boundaries:[0,1,2,3,4]) == nil)
        let noMeaning=["anything","at","all"]
        #expect(VisualCueScore.cues(words:noMeaning,range:noMeaning.indices).isEmpty)
    }
    @Test func phraseMeaningWinsOverLiteralTokenAndObjectsRemainDistinct() {
        func selected(_ line: String) -> [VisualWordArt.Mark] {
            let words=line.split(separator:" ").map(String.init)
            return VisualCueScore.cues(words:words,range:words.indices).compactMap { VisualWordArt.mark(for:$0,words:words) }
        }
        #expect(selected("sun flower") == [.emoji("🌻")])
        #expect(selected("water fall") != [.symbol("drop")])
        #expect(selected("tea and coffee").count == 2)
        #expect(selected("sun and light") == [.symbol("sun.max"),.symbol("lightbulb")])
        #expect(!selected("broken clock but my heart is open").contains(.emoji("💔")))
        #expect(selected("my heart is broken") == [.emoji("💔")])
    }
    @Test func actionsBelongToDirectingWords() {
        let words=["the","sun","will","rise"]
        let cue=VisualCueScore.cues(words:words,range:words.indices).first
        #expect(VisualAction.direction(tokens:["wheel","turns","to","the","left"],after:1) == -1)
        #expect(VisualAction.direction(tokens:["wheel","turns","right","and","left"],after:1) == 1)
        #expect(cue?.action == .rise)
        #expect(cue?.actionAnchor == 3)
        let tears=["tears","fall","by","the","window"]
        let falling=VisualCueScore.cues(words:tears,range:tears.indices).first
        #expect(falling?.action == .descend)
        #expect(falling?.actionAnchor == 1)
        #expect(VisualAction.resolve(tokens:["the","leaves","are","green"],anchor:1,lower:0,upper:4) == nil)
        #expect(VisualAction.resolve(tokens:["sun","never","rises"],anchor:0,lower:0,upper:3) == nil)
    }

}
