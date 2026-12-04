import Foundation
import AppKit

/// The music apps Lyricly can follow. Both are read the same way: the desktop app is asked, through
/// macOS Automation, what it is playing. No account, no web API, no stored credentials.
enum MusicService: String, CaseIterable, Identifiable, Codable, Sendable {
    case spotify, appleMusic

    var id: String { rawValue }

    /// What a listener calls it.
    var name: String { self == .spotify ? "Spotify" : "Apple Music" }

    /// What AppleScript calls it.
    var appName: String { self == .spotify ? "Spotify" : "Music" }

    var bundleID: String { self == .spotify ? "com.spotify.client" : "com.apple.Music" }

    var other: MusicService { self == .spotify ? .appleMusic : .spotify }

    var isInstalled: Bool { NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) != nil }

    var isRunning: Bool { !NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).isEmpty }

    /// The one to offer first: the app that is open now, otherwise the one that is installed.
    static var likeliest: MusicService {
        if MusicService.spotify.isRunning != MusicService.appleMusic.isRunning { return MusicService.spotify.isRunning ? .spotify : .appleMusic }
        return MusicService.spotify.isInstalled ? .spotify : .appleMusic
    }
}

struct SpotifyTrack: Equatable, Sendable {
    let title: String
    let artist: String
    let album: String
    let artworkURL: URL?
    let position: TimeInterval
    let duration: TimeInterval
    let isPlaying: Bool
    /// The moment `position` was true. Asking the music app takes tens of milliseconds, sometimes hundreds; a
    /// position stamped only when the answer arrived would make every lyric late by that much.
    var sampledAt = Date()

    static func == (a: SpotifyTrack, b: SpotifyTrack) -> Bool {
        a.title == b.title && a.artist == b.artist && a.album == b.album && a.artworkURL == b.artworkURL
            && a.position == b.position && a.duration == b.duration && a.isPlaying == b.isPlaying
    }
}

enum SpotifyPlaybackError: LocalizedError, Equatable {
    case notInstalled
    case notRunning
    case notPermitted
    case unreadable(String)

    var errorDescription: String? { description(for: .spotify) }

    /// The same four troubles, named for the app they happened with.
    func description(for service: MusicService) -> String {
        switch self {
        case .notInstalled: "\(service.name) isn't installed on this Mac. Lyricly follows the \(service.name) desktop app."
        case .notRunning: "Play a song in \(service.name) and Lyricly picks it up."
        case .notPermitted: "macOS is not letting Lyricly read \(service.name). Allow it under Privacy & Security, Automation."
        case .unreadable(let message): message
        }
    }

    /// True when waiting will not help: something has to be installed or allowed first.
    var needsAttention: Bool { self != .notRunning }
}

/// Reads the local Spotify or Music app through macOS Automation.
/// It uses no web API for playback and stores no credentials. The only commands it ever sends are the
/// three a listener presses in Lyricly's own Now Playing card.
final class SpotifyPlaybackProvider: @unchecked Sendable {
    private static let separator = "\u{1F}"

    /// Every AppleScript runs here, one at a time. AppleScript is not safe to run from two threads at
    /// once, and the reading of the song, the fetching of its cover and a press of Play can all fall due together.
    private static let scripts = DispatchQueue(label: "xyz.lyricly.applescript", qos: .userInitiated)

    private static func onScriptQueue<Value: Sendable>(_ work: @escaping @Sendable () -> Value) async -> Value {
        await withCheckedContinuation { continuation in
            scripts.async { continuation.resume(returning: work()) }
        }
    }

    /// A piece of text as an AppleScript string literal.
    static func quoted(_ text: String) -> String {
        "\"" + text.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"") + "\""
    }

    /// Apple events can occasionally take hundreds of milliseconds (or longer)
    /// while the music app is changing tracks. Never execute them on SwiftUI's main
    /// actor or the entire app becomes unable to receive clicks.
    func readCurrentTrack(from service: MusicService = .spotify) async -> Result<SpotifyTrack, SpotifyPlaybackError> {
        await Self.onScriptQueue { Self.readCurrentTrackSynchronously(from: service) }
    }

    /// What a listener can ask of their music app from Lyricly's own controls.
    enum Command: String, Sendable { case playPause = "playpause", next = "next track", previous = "previous track" }

    /// Passes one of the three on. The music app is never launched for it: closed, nothing happens.
    func send(_ command: Command, to service: MusicService = .spotify) async {
        await Self.onScriptQueue {
            guard service.isRunning else { return }
            var error: NSDictionary?
            _ = NSAppleScript(source: "tell application \"\(service.appName)\" to \(command.rawValue)")?.executeAndReturnError(&error)
        }
    }

    /// The question put to the music app. Spotify hands over a link to the cover; Music does not, so its
    /// cover is fetched separately, once a song. A radio stream in Music may have no length or position.
    static func script(for service: MusicService) -> String {
        switch service {
        case .spotify:
            """
            if application "Spotify" is not running then return "__LYRICLY_NOT_RUNNING__"
            tell application "Spotify"
                with timeout of 5 seconds
                if player state is stopped then return "__LYRICLY_STOPPED__"
                set currentItem to current track
                set trackName to name of currentItem
                set trackArtist to artist of currentItem
                set trackAlbum to album of currentItem
                set trackArtwork to artwork url of currentItem
                if trackArtwork is missing value then set trackArtwork to ""
                set trackPosition to player position
                set trackDuration to duration of currentItem
                set trackState to player state
                return trackName & (character id 31) & trackArtist & (character id 31) & trackAlbum & (character id 31) & trackArtwork & (character id 31) & trackPosition & (character id 31) & trackDuration & (character id 31) & trackState
                end timeout
            end tell
            """
        case .appleMusic:
            """
            if application "Music" is not running then return "__LYRICLY_NOT_RUNNING__"
            tell application "Music"
                with timeout of 5 seconds
                if player state is stopped then return "__LYRICLY_STOPPED__"
                set currentItem to current track
                set trackName to name of currentItem
                set trackArtist to artist of currentItem
                set trackAlbum to album of currentItem
                set trackPosition to 0
                try
                    set trackPosition to player position
                end try
                if trackPosition is missing value then set trackPosition to 0
                set trackDuration to 0
                try
                    set trackDuration to duration of currentItem
                end try
                if trackDuration is missing value then set trackDuration to 0
                set trackState to player state
                return trackName & (character id 31) & trackArtist & (character id 31) & trackAlbum & (character id 31) & "" & (character id 31) & trackPosition & (character id 31) & trackDuration & (character id 31) & trackState
                end timeout
            end tell
            """
        }
    }

    /// AppleScript writes numbers the way the Mac's region does, so a position can arrive as "12,5".
    static func seconds(_ text: String) -> TimeInterval {
        TimeInterval(text.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")) ?? 0
    }

    /// Makes a track of the music app's answer.
    static func parse(_ output: String, from service: MusicService, sampledAt: Date = Date(), artwork: URL? = nil) -> Result<SpotifyTrack, SpotifyPlaybackError> {
        if output == "__LYRICLY_NOT_RUNNING__" || output == "__LYRICLY_STOPPED__" { return .failure(.notRunning) }
        let fields = output.components(separatedBy: separator)
        guard fields.count == 7 else {
            return .failure(.unreadable("\(service.name) returned an unexpected track response."))
        }
        // Spotify's AppleScript dictionary reports the playhead in seconds but a track's length in
        // milliseconds; Music reports both in seconds. One unit from here on.
        let reported = seconds(fields[5])
        let duration = service == .spotify ? reported / 1_000 : reported
        return .success(SpotifyTrack(
            title: fields[0],
            artist: fields[1],
            album: fields[2],
            artworkURL: URL(string: fields[3]).flatMap { $0.scheme == nil ? nil : $0 } ?? artwork,
            position: seconds(fields[4]),
            duration: duration,
            isPlaying: fields[6].lowercased() == "playing",
            sampledAt: sampledAt
        ))
    }

    private static func readCurrentTrackSynchronously(from service: MusicService) -> Result<SpotifyTrack, SpotifyPlaybackError> {
        // Ask macOS, not the music app: no Apple event is sent, and the app is never launched, while it is closed.
        guard service.isInstalled else { return .failure(.notInstalled) }
        guard service.isRunning else { return .failure(.notRunning) }

        var error: NSDictionary?
        let asked = Date()
        let answer = NSAppleScript(source: script(for: service))?.executeAndReturnError(&error)
        // The app reads its clock somewhere between the question and the answer; the middle halves the error.
        let sampledAt = asked.addingTimeInterval(Date().timeIntervalSince(asked) / 2)
        guard let descriptor = answer,
              let output = descriptor.stringValue else {
            // -1743: the listener declined, or has not yet answered, the Automation request.
            if (error?[NSAppleScript.errorNumber] as? Int) == -1743 { return .failure(.notPermitted) }
            let detail = error?[NSAppleScript.errorMessage] as? String ?? "\(service.name) could not be read. Try again in a moment."
            return .failure(.unreadable(detail))
        }
        return parse(output, from: service, sampledAt: sampledAt)
    }

    // MARK: Covers for Apple Music

    /// The cover of the song Music is playing, as the Music app itself holds it: asked for once a song and
    /// kept as a file. Songs streamed from the catalogue often have none here; `CoverLookup` covers those.
    func localArtwork(title: String, artist: String, album: String) async -> URL? {
        await Self.onScriptQueue { () -> URL? in
            guard MusicService.appleMusic.isRunning else { return nil }
            var error: NSDictionary?
            guard let data = NSAppleScript(source: Self.artworkScript(title: title))?.executeAndReturnError(&error).data, data.count > 256,
                  NSImage(data: data) != nil else { return nil }
            return CoverLookup.store(data, for: CoverLookup.key(title: title, artist: artist, album: album))
        }
    }

    /// Asks for the cover only if Music is still on the song it is wanted for: by the time the question
    /// is put, the listener may have skipped on, and the next song's cover is not this song's.
    static func artworkScript(title: String) -> String {
        """
        if application "Music" is not running then return missing value
        tell application "Music"
            with timeout of 5 seconds
            if player state is stopped then return missing value
            if name of current track is not \(quoted(title)) then return missing value
            if (count of artworks of current track) is 0 then return missing value
            return raw data of artwork 1 of current track
            end timeout
        end tell
        """
    }
}

/// Finding a cover for a song the Music app has no picture of.
///
/// Apple's public catalogue search is asked by artist and title. That sends those two things to Apple,
/// and only for Apple Music listeners, whose listening Apple already knows; the tour and the source panel say so.
enum CoverLookup {
    struct Answer: Decodable {
        struct Song: Decodable {
            let trackName: String?
            let artistName: String?
            let collectionName: String?
            let artworkUrl100: String?
        }
        let results: [Song]
    }

    static func key(title: String, artist: String, album: String) -> String {
        let text = "\(artist)|\(album)|\(title)".lowercased()
        // A stable name for the file: FNV-1a over the song's identity.
        var hash: UInt64 = 0xcbf29ce484222325
        for byte in text.utf8 { hash = (hash ^ UInt64(byte)) &* 0x100000001b3 }
        return String(hash, radix: 16)
    }

    /// Beside the screen saver's hand-off file, because the screen saver has to be able to read the cover too.
    static var folder: URL { URL(fileURLWithPath: "/Users/Shared/Lyricly/covers", isDirectory: true) }

    static func store(_ data: Data, for key: String) -> URL? {
        let url = folder.appendingPathComponent(key)
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try data.write(to: url, options: .atomic)
            prune()
            return url
        } catch { return nil }
    }

    /// Only the covers of the last few dozen songs are kept.
    private static func prune(keeping limit: Int = 40) {
        let manager = FileManager.default
        guard let files = try? manager.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.contentModificationDateKey]),
              files.count > limit else { return }
        let dated = files.map { ($0, (try? $0.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast) }
        for (url, _) in dated.sorted(by: { $0.1 > $1.1 }).dropFirst(limit) { try? manager.removeItem(at: url) }
    }

    static func request(title: String, artist: String) -> URL? {
        var components = URLComponents(string: "https://itunes.apple.com/search")
        components?.queryItems = [
            URLQueryItem(name: "term", value: "\(LyricMatch.leadArtist(artist)) \(LyricMatch.coreTitle(title))"),
            URLQueryItem(name: "media", value: "music"),
            URLQueryItem(name: "entity", value: "song"),
            URLQueryItem(name: "limit", value: "8")
        ]
        return components?.url
    }

    /// The best of the catalogue's answers: the same song by the same artist, from the same album if there is one.
    static func pick(from data: Data, title: String, artist: String, album: String) -> URL? {
        guard let answer = try? JSONDecoder().decode(Answer.self, from: data) else { return nil }
        func plain(_ text: String?) -> String {
            (text ?? "").lowercased().folding(options: .diacriticInsensitive, locale: nil).filter { $0.isLetter || $0.isNumber }
        }
        let wantTitle = plain(LyricMatch.coreTitle(title)), wantArtist = plain(LyricMatch.leadArtist(artist)), wantAlbum = plain(album)
        guard !wantTitle.isEmpty else { return nil }
        let scored = answer.results.compactMap { song -> (Int, String)? in
            guard let art = song.artworkUrl100 else { return nil }
            let gotTitle = plain(LyricMatch.coreTitle(song.trackName ?? "")), gotArtist = plain(song.artistName)
            guard gotTitle == wantTitle || gotTitle.hasPrefix(wantTitle) || wantTitle.hasPrefix(gotTitle), !gotTitle.isEmpty else { return nil }
            guard wantArtist.isEmpty || gotArtist.contains(wantArtist) || wantArtist.contains(gotArtist), !gotArtist.isEmpty else { return nil }
            var score = gotTitle == wantTitle ? 2 : 1
            if !wantAlbum.isEmpty, plain(song.collectionName).hasPrefix(wantAlbum) || wantAlbum.hasPrefix(plain(song.collectionName)) { score += 2 }
            return (score, art)
        }
        guard let best = scored.max(by: { $0.0 < $1.0 })?.1 else { return nil }
        // The catalogue offers a thumbnail; the same address with a larger size is the full cover.
        return URL(string: best.replacingOccurrences(of: "100x100bb", with: "600x600bb"))
    }

    static func find(title: String, artist: String, album: String) async -> URL? {
        guard let url = request(title: title, artist: artist) else { return nil }
        var request = URLRequest(url: url, timeoutInterval: 8)
        request.setValue("Lyricly", forHTTPHeaderField: "User-Agent")
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        return pick(from: data, title: title, artist: artist, album: album)
    }
}
