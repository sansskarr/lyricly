import Foundation
import Testing
@testable import Lyricly

/// How a playing track is recognised in a lyric catalogue, what is kept, and how words are paced.
/// None of this touches the network. `LYRICLY_LIVE_LYRICS=1` adds one check against the real catalogue.
struct LyricMatchingTests {
    typealias Candidate = LyricMatch.Candidate

    private func track(_ title: String, _ artist: String, _ duration: Double = 200, album: String = "Album") -> SpotifyTrack {
        SpotifyTrack(title: title, artist: artist, album: album, artworkURL: nil, position: 0, duration: duration, isPlaying: true)
    }

    @Test func editionNotesAreNotPartOfTheSong() {
        for (written, song) in [
            ("Heroes - 2017 Remaster", "Heroes"), ("Under Pressure - Remastered 2011", "Under Pressure"),
            ("Uptown Funk (feat. Bruno Mars)", "Uptown Funk"), ("Sunflower - Spider-Man: Into the Spider-Verse", "Sunflower - Spider-Man: Into the Spider-Verse"),
            ("Somebody That I Used To Know (feat. Kimbra) [Radio Edit]", "Somebody That I Used To Know"),
            ("Kesariya (From \"Brahmastra\")", "Kesariya"), ("Shallow - From A Star Is Born Soundtrack", "Shallow"),
            ("Bad Guy", "Bad Guy"), ("Stay (with Justin Bieber)", "Stay"), ("Let It Be - Single Version", "Let It Be"),
            ("तुम ही हो", "तुम ही हो"), ("アイドル", "アイドル")
        ] {
            #expect(LyricMatch.coreTitle(written) == song, "\(written)")
        }
        // A different recording keeps its name: its lyrics are timed differently.
        #expect(LyricMatch.coreTitle("Hallelujah (Live)") == "Hallelujah (Live)")
        #expect(LyricMatch.coreTitle("Layla - Acoustic") == "Layla - Acoustic")
        #expect(LyricMatch.coreTitle("Blinding Lights (Remix)") == "Blinding Lights (Remix)")
        // Nothing left is still a title.
        #expect(LyricMatch.coreTitle("(Remastered)") == "(Remastered)")
    }

    @Test func theLeadArtistIsTheFirstCredited() {
        #expect(LyricMatch.leadArtist("The Kid LAROI & Justin Bieber") == "The Kid LAROI")
        #expect(LyricMatch.leadArtist("Post Malone, Swae Lee") == "Post Malone")
        #expect(LyricMatch.leadArtist("Mark Ronson feat. Bruno Mars") == "Mark Ronson")
        #expect(LyricMatch.leadArtist("Simon & Garfunkel") == "Simon")
        #expect(LyricMatch.leadArtist("AC/DC") == "AC/DC")
        #expect(LyricMatch.leadArtist("Arijit Singh") == "Arijit Singh")
    }

    @Test func aRecordingIsRecognisedHoweverItIsCatalogued() {
        func accepts(_ title: String, _ artist: String, _ duration: Double?, for playing: SpotifyTrack) -> Bool {
            LyricMatch.accepts(Candidate(title: title, artist: artist, duration: duration, timed: true),
                               title: playing.title, artist: playing.artist, duration: playing.duration)
        }
        let funk = track("Uptown Funk (feat. Bruno Mars)", "Mark Ronson", 270)
        #expect(accepts("Uptown Funk", "Mark Ronson feat. Bruno Mars", 269, for: funk))
        #expect(accepts("Uptown Funk", "Mark Ronson, Bruno Mars", 271, for: funk))
        #expect(accepts("UPTOWN FUNK!", "mark ronson", 270, for: funk))
        // The same title by someone else, or another song by the same artist, is not it.
        #expect(!accepts("Uptown Funk", "Glee Cast", 270, for: funk))
        #expect(!accepts("Uptown Special", "Mark Ronson", 270, for: funk))
        // Another version of the song: its timings would be wrong on every line.
        #expect(!accepts("Uptown Funk", "Mark Ronson", 240, for: funk))
        #expect(!accepts("Uptown Funk (Live)", "Mark Ronson", 270, for: funk))
        #expect(!accepts("Uptown Funk", "Mark Ronson", nil, for: funk))
        // A group credited as a duo matches whichever way round the catalogue wrote it.
        #expect(accepts("The Sound of Silence", "Simon & Garfunkel", 185, for: track("The Sound of Silence", "Simon & Garfunkel", 185)))
        #expect(accepts("Stay", "The Kid LAROI", 142, for: track("STAY", "The Kid LAROI & Justin Bieber", 142)))
        // Accents, width and script.
        #expect(accepts("Titi Me Pregunto", "Bad Bunny", 243, for: track("Tití Me Preguntó", "Bad Bunny", 243)))
        #expect(accepts("तुम ही हो", "Arijit Singh", 262, for: track("तुम ही हो", "Arijit Singh", 262)))
        #expect(!accepts("तुम", "Arijit Singh", 262, for: track("तुम ही हो", "Arijit Singh", 262)))
        // A title of symbols has nothing to fold, so it is compared as written.
        #expect(accepts("÷", "Ed Sheeran", 100, for: track("÷", "Ed Sheeran", 100)))
        #expect(!accepts("+", "Ed Sheeran", 100, for: track("÷", "Ed Sheeran", 100)))
    }

    @Test func theMostWordTimedLyricIsPreferredThenTheClosestLength() {
        // Fully word-timed beats line-timed, whatever the lengths.
        #expect(LyricMatch.prefers(wordShare: 1, offBy: 2, overWordShare: 0, offBy: 0))
        #expect(!LyricMatch.prefers(wordShare: 0, offBy: 0, overWordShare: 1, offBy: 2))
        // A file that lost most of its word times to the singability check ranks below a clean one.
        #expect(LyricMatch.prefers(wordShare: 0.95, offBy: 2, overWordShare: 0.5, offBy: 0))
        // Near-equals are decided by length.
        #expect(LyricMatch.prefers(wordShare: 0.96, offBy: 1, overWordShare: 1, offBy: 2))
    }

    @Test func wordTimesNoVoiceCouldSingAreNotBelieved() {
        // As the catalogue has it for a real song: six words inside 132 milliseconds.
        #expect(!WordTimingResolver.isSingable([3.180, 3.217, 3.245, 3.269, 3.290, 3.312]))
        // Half the line crammed at its start, the rest plausible.
        #expect(!WordTimingResolver.isSingable([12.043, 12.057, 12.087, 12.112, 12.147, 12.214, 12.834, 13.090, 13.324, 13.879, 14.204]))
        // Fast rap, seven words a second, is still singing.
        #expect(WordTimingResolver.isSingable([1.00, 1.14, 1.29, 1.43, 1.57, 1.71, 1.86]))
        // One slip in a long line is tolerated.
        #expect(WordTimingResolver.isSingable([1.0, 1.4, 1.43, 1.9, 2.3, 2.8, 3.2]))
        // Four words begun inside a quarter of a second, in a line that is otherwise unhurried.
        #expect(!WordTimingResolver.isSingable([27.27, 27.33, 27.38, 27.40, 27.43, 27.47, 27.72, 27.82, 27.92, 28.04, 28.26]))
        #expect(!WordTimingResolver.isSingable([1.49, 1.82, 1.91, 1.98, 2.05, 2.15]))
        #expect(WordTimingResolver.isSingable([5.0]))
        #expect(!WordTimingResolver.isSingable([5.0, 5.02]))
    }

    private static func lyricsfile(_ lines: [(text: String, start: Int, end: Int, words: [Int])]) -> String {
        var file = "version: '1.0'\nlines:\n"
        for line in lines {
            file += "- text: \(line.text)\n  start_ms: \(line.start)\n  end_ms: \(line.end)\n  words:\n"
            let words = line.text.split(separator: " ")
            for (index, word) in words.enumerated() {
                file += "  - text: '\(word)\(index + 1 < words.count ? " " : "")'\n    start_ms: \(line.words[index])\n"
            }
        }
        return file
    }

    @Test func aCrammedLineKeepsItsStartAndIsPacedLikeALineTimedOne() throws {
        let file = Self.lyricsfile([
            ("show face some way just stay", 3180, 3324, [3180, 3217, 3245, 3269, 3290, 3312]),
            ("keep your heart open tonight", 8000, 11000, [8000, 8600, 9200, 9800, 10400])
        ])
        let lyrics = try LyricsDocumentDecoder.decode(lyricsfile: file, syncedLyrics: nil)
        let crammed = try #require(lyrics.lines.first)
        #expect(crammed.timestamp == 3.18)
        #expect(crammed.words.isEmpty)
        // Its stated end, 144 ms after it began, is not believed, and no silence is marked there.
        #expect(crammed.endTimestamp == nil)
        #expect(lyrics.lines.map(\.text) == ["show face some way just stay", "keep your heart open tonight", ""])
        #expect(lyrics.lines[1].words.count == 5)
        #expect(lyrics.precision == .word)
        // Shown, the crammed line now takes seconds, not a blink.
        let times = PlaybackPresentation.sungBoundaries(lines: lyrics.lines, index: 0, enhanced: true)
        #expect(times.count == 7)
        #expect((times.last ?? 0) - (times.first ?? 0) > 2)
    }

    @Test func aFileThatIsMostlyCrammedGivesWayToTheLineTimedLyric() throws {
        let crammed = (0..<6).map { index -> (text: String, start: Int, end: Int, words: [Int]) in
            let start = 1000 + index * 2000
            return ("one two three four \(index)", start, start + 150, [start, start + 20, start + 40, start + 60, start + 80])
        }
        let synced = (0..<6).map { String(format: "[00:%05.2f] one two three four %d", 1.5 + Double($0) * 3.2, $0) }.joined(separator: "\n")
        let lyrics = try LyricsDocumentDecoder.decode(lyricsfile: Self.lyricsfile(crammed), syncedLyrics: synced)
        #expect(lyrics.precision == .line)
        #expect(lyrics.lines.first?.timestamp == 1.5)
        // With nothing else to turn to, the file's line starts are still used, paced.
        let alone = try LyricsDocumentDecoder.decode(lyricsfile: Self.lyricsfile(crammed), syncedLyrics: nil)
        #expect(alone.precision == .line)
        #expect(alone.lines.first?.timestamp == 1.0)
    }

    @Test func aWordTimedFileThatSitsElsewhereThanItsOwnLineTimesIsNotUsed() throws {
        // Plausible word times, but every line seconds away from where the same record's line-timed lyric puts it.
        let drifting = (0..<6).map { index -> (text: String, start: Int, end: Int, words: [Int]) in
            let start = 1000 + index * 2000
            return ("one two three four \(index)", start, start + 1900, (0..<5).map { start + $0 * 350 })
        }
        let synced = (0..<6).map { String(format: "[00:%05.2f] one two three four %d", 1.0 + Double($0) * 4.0, $0) }.joined(separator: "\n")
        let lyrics = try LyricsDocumentDecoder.decode(lyricsfile: Self.lyricsfile(drifting), syncedLyrics: synced)
        #expect(lyrics.precision == .line)
        #expect(lyrics.lines.last(where: { !$0.text.isEmpty })?.timestamp == 21.0)
        // The same file beside line times that agree with it is used as it is.
        let agreeing = (0..<6).map { String(format: "[00:%05.2f] one two three four %d", 1.0 + Double($0) * 2.0, $0) }.joined(separator: "\n")
        #expect(try LyricsDocumentDecoder.decode(lyricsfile: Self.lyricsfile(drifting), syncedLyrics: agreeing).precision == .word)
        #expect(LyricMatch.wordShare(of: try LyricsDocumentDecoder.decode(lyricsfile: Self.lyricsfile(drifting), syncedLyrics: agreeing)) == 1)
    }

    @Test func anAnswerKeptUnderAnOlderReadingIsAskedAgain() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("lyricly-shelf-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let shelf = LyricsShelf(folder: folder)
        let song = track("Song", "Artist", 200)
        let lyrics = TimedLyrics(lines: [.init(timestamp: 1, text: "la la")], precision: .line, providerName: "LRCLIB")
        shelf.save(.init(outcome: .found, lyrics: lyrics, savedAt: Date()), for: song)
        #expect(shelf.entry(for: song)?.lyrics == lyrics)
        shelf.save(.init(outcome: .found, lyrics: lyrics, savedAt: Date(), version: nil), for: song)
        #expect(shelf.entry(for: song) == nil)
    }

    @Test func aWordSungInPiecesIsStillOneWord() throws {
        // As the catalogue writes it: "enough" timed as "e" then "nough ".
        let file = """
        version: "1.0"
        lines:
        - text: "long enough "
          start_ms: 1000
          end_ms: 3000
          words:
          - text: "long "
            start_ms: 1000
            end_ms: 1600
          - text: e
            start_ms: 1600
            end_ms: 1900
          - text: "nough "
            start_ms: 1900
            end_ms: 3000
        - text: "of the night"
          start_ms: 4000
          end_ms: 6000
          words:
          - text: "of the "
            start_ms: 4000
            end_ms: 5000
          - text: "night"
            start_ms: 5000
            end_ms: 6000
        """
        let lyrics = try LyricsDocumentDecoder.decode(lyricsfile: file, syncedLyrics: nil)
        #expect(lyrics.precision == .word)
        let sung = lyrics.lines.filter { !$0.text.isEmpty }
        #expect(sung[0].words.map(\.text) == ["long", "enough"])
        #expect(sung[0].words.map(\.timestamp) == [1.0, 1.6])
        #expect(WordTimingResolver.hasIndividualWordTiming(sung[0]))
        // A piece carrying two words shares its time between them.
        #expect(sung[1].words.map(\.text) == ["of", "the", "night"])
        #expect(sung[1].words.map(\.timestamp) == [4.0, 4.5, 5.0])
        #expect(WordTimingResolver.hasIndividualWordTiming(sung[1]))
    }

    @Test func lineTimedWordsArePacedBySyllables() {
        #expect(WordTimingResolver.sungWeight("I") < WordTimingResolver.sungWeight("everything"))
        #expect(WordTimingResolver.sungWeight("strength") == WordTimingResolver.sungWeight("a"))
        #expect(WordTimingResolver.sungWeight("दिल") > WordTimingResolver.sungWeight("I"))
        #expect(WordTimingResolver.sungWeight("…") == WordTimingResolver.sungWeight("a"))
        let line = TimedLyricLine(timestamp: 10, text: "I remember everything")
        let times = WordTimingResolver.boundaries(in: line, lineWordCount: 3, nextLineTimestamp: 14, enhanced: false)
        #expect(times.count == 4 && times.first == 10 && times.last == 14)
        #expect(zip(times, times.dropFirst()).allSatisfy { $1 > $0 })
        // The short word gets the shortest share, the long one the longest.
        let spans = zip(times, times.dropFirst()).map { $1 - $0 }
        #expect(spans[0] < spans[1] && spans[1] < spans[2])
        // A count that does not match the text falls back to equal shares instead of guessing.
        let equal = WordTimingResolver.boundaries(in: line, lineWordCount: 4, nextLineTimestamp: 14, enhanced: false)
        #expect(equal == [10, 11, 12, 13, 14])
    }

    @Test func theShelfKeepsAnswersForAsLongAsTheyAreWorthKeeping() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("lyricly-shelf-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let shelf = LyricsShelf(folder: folder)
        let song = track("Heroes - 2017 Remaster", "David Bowie", 371)
        #expect(shelf.entry(for: song) == nil)
        let words = TimedLyrics(lines: [.init(timestamp: 1, text: "we can be", words: [.init(timestamp: 1, text: "we")])], precision: .word, providerName: "LRCLIB")
        shelf.save(.init(outcome: .found, lyrics: words, savedAt: Date()), for: song)
        #expect(shelf.entry(for: song)?.lyrics == words)
        // The same recording under another edition note finds the same shelf entry; another length does not.
        #expect(shelf.entry(for: track("Heroes (Remastered)", "David Bowie", 371))?.lyrics == words)
        #expect(shelf.entry(for: track("Heroes", "David Bowie", 213)) == nil)
        // Word-timed answers are kept for months, line-timed for a week, a miss for a day.
        let now = Date()
        #expect(shelf.entry(for: song, now: now.addingTimeInterval(60 * 86_400)) != nil)
        #expect(shelf.entry(for: song, now: now.addingTimeInterval(100 * 86_400)) == nil)
        let lines = TimedLyrics(lines: [.init(timestamp: 1, text: "we can be")], precision: .line, providerName: "LRCLIB")
        shelf.save(.init(outcome: .found, lyrics: lines, savedAt: now), for: song)
        #expect(shelf.entry(for: song, now: now.addingTimeInterval(6 * 86_400)) != nil)
        #expect(shelf.entry(for: song, now: now.addingTimeInterval(8 * 86_400)) == nil)
        shelf.save(.init(outcome: .missing, lyrics: nil, savedAt: now), for: song)
        #expect(shelf.entry(for: song, now: now.addingTimeInterval(3_600))?.outcome == .missing)
        #expect(shelf.entry(for: song, now: now.addingTimeInterval(2 * 86_400)) == nil)
        shelf.forget(song)
        #expect(shelf.entry(for: song) == nil)
        // A title that folds to nothing, or is very long, still gets a usable file.
        let odd = track("÷", "Ed Sheeran", 100), long = track(String(repeating: "word ", count: 80), "Artist", 100)
        for strange in [odd, long] {
            shelf.save(.init(outcome: .instrumental, lyrics: nil, savedAt: now), for: strange)
            #expect(shelf.entry(for: strange)?.outcome == .instrumental)
        }
    }

    @Test func aListenersOwnFileComesFirst() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("lyricly-own-\(UUID().uuidString)")
        let own = root.appendingPathComponent("Lyrics"), shelfFolder = root.appendingPathComponent("Shelf")
        try FileManager.default.createDirectory(at: own, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        try "[00:01.00]<00:01.00>mine <00:01.50>alone\n[00:04.00]second line".write(
            to: own.appendingPathComponent("David Bowie - Heroes.lrc"), atomically: true, encoding: .utf8)
        try "not lyrics at all".write(to: own.appendingPathComponent("David Bowie - Starman.lrc"), atomically: true, encoding: .utf8)
        try "[00:02.00]by title only".write(to: own.appendingPathComponent("Changes.lrc"), atomically: true, encoding: .utf8)

        let found = try #require(LocalLyrics.find(for: track("Heroes - 2017 Remaster", "David Bowie, Queen", 371), in: own))
        #expect(found.precision == .word && found.lines.first?.text == "mine alone")
        #expect(LocalLyrics.find(for: track("Changes", "David Bowie"), in: own)?.lines.first?.text == "by title only")
        #expect(LocalLyrics.find(for: track("Starman", "David Bowie"), in: own) == nil)
        #expect(LocalLyrics.find(for: track("Heroes", "Someone Else"), in: own) == nil)
        #expect(LocalLyrics.find(for: track("Heroes", "David Bowie"), in: root.appendingPathComponent("missing")) == nil)

        // The provider answers from the folder without asking anyone, even with a miss on the shelf.
        let shelf = LyricsShelf(folder: shelfFolder)
        let song = track("Heroes", "David Bowie", 371)
        shelf.save(.init(outcome: .missing, lyrics: nil, savedAt: Date()), for: song)
        let provider = SyncedLyricsProvider(shelf: shelf, localFolder: own)
        #expect(try await provider.fetch(for: song).providerName == "your Lyrics folder")
        // And what is on the shelf is answered from the shelf.
        let kept = track("Kept Song", "Kept Artist", 180)
        shelf.save(.init(outcome: .instrumental, lyrics: nil, savedAt: Date()), for: kept)
        await #expect(throws: LyricsLookupError.self) { try await provider.fetch(for: kept) }
    }

    @Test func onlyFaultsThatMayPassAreRetried() {
        #expect(LyricsRecovery.delay(for: LyricsLookupError.instrumental, attempt: 0) == nil)
        #expect(LyricsRecovery.delay(for: LyricsLookupError.untimedOnly, attempt: 0) == nil)
        #expect(LyricsRecovery.delay(for: LyricsLookupError.unavailable, attempt: 0) == nil)
        #expect(LyricsRecovery.delay(for: LyricsLookupError.network, attempt: 0) != nil)
    }

    /// The whole benchmark list against the real catalogue, through the real decoder. Off unless asked for:
    /// `LYRICLY_LYRIC_BENCH=1 swift test --filter theBenchmarkList`. Takes a few minutes.
    @Test func theBenchmarkList() async throws {
        guard ProcessInfo.processInfo.environment["LYRICLY_LYRIC_BENCH"] == "1" else { return }
        struct Song: Decodable { let title: String?; let artist: String?; let album: String?; let duration: Double? }
        let file = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/lyric-benchmark-songs.json")
        let songs = try JSONDecoder().decode([Song].self, from: Data(contentsOf: file))
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("lyricly-bench-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let provider = SyncedLyricsProvider(shelf: LyricsShelf(folder: folder), localFolder: folder.appendingPathComponent("none"))
        var timed = 0, word = 0, lines = 0, wordLines = 0, asked = 0
        var missing: [String] = []
        for song in songs {
            guard let title = song.title, let artist = song.artist, let duration = song.duration else { continue }
            asked += 1
            do {
                let lyrics = try await LyricsRecovery.fetch(for: track(title, artist, duration, album: song.album ?? ""), provider: provider)
                timed += 1
                if lyrics.precision == .word { word += 1 }
                let sung = lyrics.lines.filter { !$0.text.isEmpty }
                lines += sung.count
                wordLines += sung.filter(WordTimingResolver.hasIndividualWordTiming).count
            } catch { missing.append("\(title) (\(error.localizedDescription))") }
        }
        print("BENCH songs \(asked)  timed \(timed)  word-timed \(word)  sung lines \(lines)  of which word-timed \(wordLines)")
        print("BENCH missing: \(missing)")
        #expect(timed > asked * 8 / 10)
    }

    /// The real catalogue, for a song known to be timed word by word. Off unless asked for.
    @Test func theLiveCatalogueAnswers() async throws {
        guard ProcessInfo.processInfo.environment["LYRICLY_LIVE_LYRICS"] == "1" else { return }
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("lyricly-live-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let provider = SyncedLyricsProvider(shelf: LyricsShelf(folder: folder), localFolder: folder.appendingPathComponent("none"))
        for (title, artist, album, duration) in [("Bohemian Rhapsody", "Queen", "A Night at the Opera", 354.0),
                                                  ("Uptown Funk (feat. Bruno Mars)", "Mark Ronson", "Uptown Special", 270.0),
                                                  ("Blinding Lights", "The Weeknd", "After Hours", 200.0)] {
            let lyrics = try await provider.fetch(for: track(title, artist, duration, album: album))
            let wordLines = lyrics.lines.filter(WordTimingResolver.hasIndividualWordTiming).count
            let sung = lyrics.lines.filter { !$0.text.isEmpty }.count
            print("\(title): \(lyrics.precision.rawValue), \(wordLines) of \(sung) lines timed word by word")
            #expect(sung > 10)
        }
    }
}
