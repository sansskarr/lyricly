import AppKit
import Testing
@testable import Lyricly

/// Following Spotify or Apple Music: what each app answers, and what Lyricly makes of it.
@MainActor @Suite(.serialized) struct MusicServiceTests {
    private let sep = "\u{1F}"

    @Test func eachAppIsNamedAndAddressedCorrectly() {
        #expect(MusicService.spotify.name == "Spotify" && MusicService.spotify.appName == "Spotify")
        #expect(MusicService.appleMusic.name == "Apple Music" && MusicService.appleMusic.appName == "Music")
        #expect(MusicService.spotify.bundleID == "com.spotify.client")
        #expect(MusicService.appleMusic.bundleID == "com.apple.Music")
        #expect(MusicService.spotify.other == .appleMusic && MusicService.appleMusic.other == .spotify)
        // The Music app comes with macOS.
        #expect(MusicService.appleMusic.isInstalled)
        // Troubles are named for the app they happened with.
        #expect(SpotifyPlaybackError.notRunning.description(for: .appleMusic).contains("Apple Music"))
        #expect(SpotifyPlaybackError.notPermitted.description(for: .spotify).contains("Spotify"))
        #expect(!SpotifyPlaybackError.notPermitted.description(for: .appleMusic).contains("Spotify"))
    }

    @Test func bothQuestionsAreValidAppleScript() {
        // Compiled against each app's own dictionary. Compiling sends nothing and launches nothing.
        for service in MusicService.allCases where service.isInstalled {
            var error: NSDictionary?
            let script = NSAppleScript(source: SpotifyPlaybackProvider.script(for: service))
            #expect(script?.compileAndReturnError(&error) == true, "\(service.name): \(String(describing: error))")
            for command in [SpotifyPlaybackProvider.Command.playPause, .next, .previous] {
                var problem: NSDictionary?
                let order = NSAppleScript(source: "tell application \"\(service.appName)\" to \(command.rawValue)")
                #expect(order?.compileAndReturnError(&problem) == true, "\(service.name) \(command.rawValue): \(String(describing: problem))")
            }
        }
    }

    @Test func spotifyAnswersAreRead() throws {
        // Spotify gives the length in milliseconds and a link to the cover.
        let answer = ["Clay Pigeons", "Michael Cera", "True That", "https://i.scdn.co/image/abc", "42.5", "187000", "playing"].joined(separator: sep)
        let track = try SpotifyPlaybackProvider.parse(answer, from: .spotify).get()
        #expect(track.title == "Clay Pigeons" && track.artist == "Michael Cera" && track.album == "True That")
        #expect(track.position == 42.5 && track.duration == 187 && track.isPlaying)
        #expect(track.artworkURL?.absoluteString == "https://i.scdn.co/image/abc")
    }

    @Test func appleMusicAnswersAreRead() throws {
        // Music gives the length in seconds and no cover; a region that writes decimals with a comma still reads right.
        let answer = ["Clay Pigeons", "Michael Cera", "True That", "", "42,5", "187,04", "paused"].joined(separator: sep)
        let track = try SpotifyPlaybackProvider.parse(answer, from: .appleMusic).get()
        #expect(track.position == 42.5 && abs(track.duration - 187.04) < 1e-9 && !track.isPlaying)
        #expect(track.artworkURL == nil)
        // A cover found separately is carried on the track.
        let cover = URL(fileURLWithPath: "/Users/Shared/Lyricly/covers/abc")
        #expect(try SpotifyPlaybackProvider.parse(answer, from: .appleMusic, artwork: cover).get().artworkURL == cover)
        // A radio stream has no length: zero, not a failure.
        let stream = ["Morning Show", "", "", "", "0", "0", "playing"].joined(separator: sep)
        #expect(try SpotifyPlaybackProvider.parse(stream, from: .appleMusic).get().duration == 0)
    }

    @Test func nothingPlayingAndNonsenseAreToldApart() {
        #expect(SpotifyPlaybackProvider.parse("__LYRICLY_NOT_RUNNING__", from: .appleMusic) == .failure(.notRunning))
        #expect(SpotifyPlaybackProvider.parse("__LYRICLY_STOPPED__", from: .spotify) == .failure(.notRunning))
        guard case .failure(.unreadable(let message)) = SpotifyPlaybackProvider.parse("only\(sep)three\(sep)fields", from: .appleMusic) else {
            Issue.record("a short answer was accepted"); return
        }
        #expect(message.contains("Apple Music"))
    }

    /// What Apple's catalogue search returned for this song on 4 December 2026, trimmed to the fields used.
    static let catalogue = Data("""
    {"resultCount":3,"results":[
     {"trackName":"Bohemian Rhapsody (Live At Wembley Stadium / July 1986)","artistName":"Queen","collectionName":"Live at Wembley Stadium","artworkUrl100":"https://is1-ssl.mzstatic.com/image/thumb/Music211/v4/0b/37/48/live.jpg/100x100bb.jpg"},
     {"trackName":"Bohemian Rhapsody","artistName":"Queen","collectionName":"The Platinum Collection","artworkUrl100":"https://is1-ssl.mzstatic.com/image/thumb/Music221/v4/15/c7/55/platinum.jpg/100x100bb.jpg"},
     {"trackName":"Bohemian Rhapsody","artistName":"Queen","collectionName":"A Night At The Opera (Deluxe Edition)","artworkUrl100":"https://is1-ssl.mzstatic.com/image/thumb/Music211/v4/8b/0a/ea/opera.jpg/100x100bb.jpg"}
    ]}
    """.utf8)

    @Test func theRightCoverIsChosenFromTheCatalogue() {
        // The album the listener is playing wins, at full size.
        let opera = CoverLookup.pick(from: Self.catalogue, title: "Bohemian Rhapsody", artist: "Queen", album: "A Night at the Opera")
        #expect(opera?.absoluteString == "https://is1-ssl.mzstatic.com/image/thumb/Music211/v4/8b/0a/ea/opera.jpg/600x600bb.jpg")
        // With no album to go by, the studio recording is preferred to the live one with the longer title.
        let any = CoverLookup.pick(from: Self.catalogue, title: "Bohemian Rhapsody", artist: "Queen", album: "")
        #expect(any?.absoluteString.contains("platinum") == true)
        // Another artist's song of the same name is not this song.
        #expect(CoverLookup.pick(from: Self.catalogue, title: "Bohemian Rhapsody", artist: "Panic! At The Disco", album: "") == nil)
        #expect(CoverLookup.pick(from: Self.catalogue, title: "Somebody to Love", artist: "Queen", album: "") == nil)
        #expect(CoverLookup.pick(from: Data("not json".utf8), title: "Bohemian Rhapsody", artist: "Queen", album: "") == nil)
        // The question carries the artist and the title and nothing else about the listener.
        let request = CoverLookup.request(title: "Bohemian Rhapsody - Remastered 2011", artist: "Queen")
        #expect(request?.host == "itunes.apple.com")
        #expect(request?.query?.contains("term=Queen%20Bohemian%20Rhapsody") == true)
        // One file a song.
        #expect(CoverLookup.key(title: "A", artist: "B", album: "C") == CoverLookup.key(title: "a", artist: "b", album: "c"))
        #expect(CoverLookup.key(title: "A", artist: "B", album: "C") != CoverLookup.key(title: "A2", artist: "B", album: "C"))
    }

    @Test func aStyleOnlyShownIsNotSaved() {
        let defaults = UserDefaults.standard
        let saved = defaults.object(forKey: "studioScene")
        defer { defaults.set(saved, forKey: "studioScene") }
        let player = LyricPlayer()
        player.scene = .neon
        #expect(defaults.string(forKey: "studioScene") == "neon")
        // The tour's styles going by: on screen, not in the listener's settings.
        player.preview(.paper)
        #expect(player.scene == .paper)
        #expect(defaults.string(forKey: "studioScene") == "neon")
        // A pick is saved as before.
        player.scene = .karaoke
        #expect(defaults.string(forKey: "studioScene") == "karaoke")
    }

    @Test func eachUserOfTheMacHasTheirOwnHandOffFolder() {
        #expect(HandOff.folder.path == "/Users/Shared/Lyricly-\(getuid())")
        #expect(CoverLookup.folder.path == "/Users/Shared/Lyricly-\(getuid())/covers")
    }

    /// `LYRICLY_LENGTH_PROBE=1`: a song with no length, as a radio stream has none, through the real
    /// catalogue. It used to be refused outright; now the searches run and find it.
    @Test func aSongWithNoLengthStillFindsLyrics() async throws {
        guard ProcessInfo.processInfo.environment["LYRICLY_LENGTH_PROBE"] != nil else { return }
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("lyricly-length-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let provider = SyncedLyricsProvider(shelf: LyricsShelf(folder: folder), localFolder: folder.appendingPathComponent("own"))
        let track = SpotifyTrack(title: "Bohemian Rhapsody", artist: "Queen", album: "", artworkURL: nil, position: 0, duration: 0, isPlaying: true)
        let lyrics = try await provider.fetch(for: track)
        print("length probe: \(lyrics.lines.filter { !$0.text.isEmpty }.count) sung lines, \(lyrics.precision)")
        #expect(lyrics.lines.contains { !$0.text.isEmpty })
    }

    @Test func theListenerChoosesTheirMusicApp() {
        // Only with the Music app closed: then nothing is sent to it, and no permission is asked of the test.
        guard !MusicService.appleMusic.isRunning else { return }
        let defaults = UserDefaults.standard
        let saved = (defaults.object(forKey: "musicService"), defaults.object(forKey: "spotifyLinked"))
        defer {
            defaults.set(saved.0, forKey: "musicService")
            defaults.set(saved.1, forKey: "spotifyLinked")
        }
        let player = LyricPlayer()
        player.disconnectSpotify()
        player.connect(.appleMusic)
        #expect(player.service == .appleMusic && player.spotifyLinked)
        #expect(defaults.string(forKey: "musicService") == "appleMusic")
        // Asking for the one already followed changes nothing; the menu's switch lets go of it.
        player.connect(.appleMusic)
        #expect(player.spotifyLinked)
        player.toggle(.appleMusic)
        #expect(!player.spotifyLinked && player.service == .appleMusic)
        #expect(player.sourceState == .demo)
    }
}
