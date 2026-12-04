import AppKit
import SwiftUI
import Testing
@testable import Lyricly

/// Source and Collage: the lyric rewritten as code, and the lyric cut into phrases.
@MainActor struct EditStyleTests {
    private func code(_ line: String) -> String {
        var rows: [Int: String] = [:]
        for piece in CodeLyric.pieces(line) { rows[piece.row, default: ""] += String(repeating: " ", count: piece.spaces) + piece.text }
        return rows.keys.sorted().map { rows[$0] ?? "" }.joined(separator: "\n")
    }

    @Test func aLyricReadsAsALineOfCode() {
        #expect(code("I know everything about you") == "i.know(everything.about(you));")
        #expect(code("Hold on") == "hold.on();")
        #expect(code("Stay") == "stay();")
        // Punctuation and capitals do not survive a compiler; other scripts do.
        #expect(code("Don't stop, BELIEVIN'!") == "dont.stop(believin);")
        #expect(code("तुम ही हो") == "तुम.ही(हो);")
        // A long line continues as a chained call on a second row, and only the last row ends the statement.
        #expect(code("we could run until the morning comes and never look back") == "we.could(run.until(the.morning))\n  .comes.and(never.look(back));")
    }

    @Test func everyWordTypesItsOwnPunctuation() {
        let pieces = CodeLyric.pieces("I know everything about you")
        // Each sung word owns the characters its time types, so nothing appears before its word is sung.
        #expect(Set(pieces.map(\.word)) == [0, 1, 2, 3, 4])
        #expect(pieces.filter { $0.word == 4 }.map(\.text) == ["you", "));"])
        #expect(pieces.first { $0.text == "i" }?.role == .me)
        #expect(pieces.first { $0.text == "you" }?.role == .you)
        #expect(pieces.first { $0.text == "know" }?.role == .call)
        #expect(pieces.first { $0.text == "everything" }?.role == .plain)
    }

    @Test func aBreakAndACardAreComments() {
        #expect(CodeLyric.isWaiting("\u{25CF} \u{25CF} \u{25CF}"))
        #expect(!CodeLyric.isWaiting("keep your heart"))
        #expect(CodeLyric.comment("\u{25CF} \u{25CF} \u{25CF}").map(\.text) == ["//", ".", ".", "."])
        #expect(CodeLyric.comment("Closer Than Yesterday").map(\.text) == ["//", "Closer", "Than", "Yesterday"])
        #expect(CodeLyric.lineNumber("Song|Artist|3|line-12") == 15)
        #expect(CodeLyric.lineNumber("Song|Artist|3|card-intro") == 3)
    }

    @Test func aLyricIsCutIntoPhrasesThatCoverEveryWordOnce() {
        for (seed, line) in ["love is in your head", "we could run until the morning comes and never look back", "stay", "\u{25CF} \u{25CF} \u{25CF}"].enumerated() {
            let chunks = CollageLyric.chunks(line, seed: seed + 3)
            let count = line.split(separator: " ").count
            #expect(chunks.flatMap { Array($0.words) } == Array(0..<count))
            // No phrase is lettered the same way as the one before it, and pages only go forward.
            #expect(zip(chunks, chunks.dropFirst()).allSatisfy { $0.treatment != $1.treatment && $0.page <= $1.page })
            #expect(chunks.allSatisfy { $0.text.count <= 3 })
            for page in Set(chunks.map(\.page)) { #expect(chunks.filter { $0.page == page }.count <= 3) }
        }
        // Short words keep company, and a small word is not left alone at the end of a phrase.
        #expect(CollageLyric.chunks("love is in your head", seed: 1).map { $0.text.joined(separator: " ") } == ["LOVE", "IS IN YOUR", "HEAD"])
        #expect(CollageLyric.chunks("until the morning", seed: 1).map { $0.text.joined(separator: " ") } == ["UNTIL", "THE MORNING"])
        #expect(CollageLyric.word("\"hello,\"") == "HELLO")
    }

    @Test func wordsArriveOnlyAsTheyAreSung() throws {
        // Before the line begins nothing of it is on screen; later frames add to it.
        for style in [SceneStyle.code, .collage, .poster, .refrain, .interface, .groove, .gather, .scrawl, .warp, .focus] {
            let before = try LayeredSceneTests.frame(style, time: 9.0)
            let early = try LayeredSceneTests.frame(style, time: 10.5)
            let late = try LayeredSceneTests.frame(style, time: 14.9)
            #expect(CustomisationAuditTests.changed(before, early) > 400)
            #expect(CustomisationAuditTests.changed(early, late) > 400)
        }
        #expect(SceneStyle.code.ownsItsRoom && SceneStyle.collage.ownsItsRoom)
        #expect(!SceneStyle.code.isImmersive && !SceneStyle.collage.isImmersive)
    }

    @Test func noTwoPhrasesInARowLookAlike() {
        // Poster's ink, Refrain's field and Interface's furniture are each chosen so the next is never the same.
        let line = "we could run until the morning comes and never look back"
        let bounds = (0...11).map { 10 + Double($0) }
        for count in [3, 5, 7] {
            var seen: [Int] = []
            for word in 0..<11 {
                let clock = SongClock(playbackTime: 10.5 + Double(word), boundaries: bounds, wordPosition: Double(word) + 0.5, activeWord: word)
                let moment = PhraseMoment(line: line, identity: "t|a|0|line-4", clock: clock)
                if seen.count == moment.index { seen.append(moment.turn(count, salt: 1)) }
                #expect(moment.turn(count, salt: 1) == seen[moment.index])
                #expect((0..<count).contains(moment.turn(count, salt: 1)))
            }
            #expect(seen.count >= 4)
            #expect(zip(seen, seen.dropFirst()).allSatisfy { $0 != $1 })
        }
        // Words keep the lyric's own capitals for the styles that write rather than shout, and a typed
        // apostrophe is set as the curled one.
        let clock = SongClock(playbackTime: 10.5, boundaries: bounds, wordPosition: 0.5, activeWord: 0)
        #expect(PhraseMoment(line: "Don't stop, tonight!", identity: "x|line-1", clock: clock).written == ["Don\u{2019}t", "stop", "tonight"])
    }
}
