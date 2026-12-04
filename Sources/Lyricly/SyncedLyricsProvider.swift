import Foundation

enum LyricTimingPrecision: String, Sendable, Codable { case line, word }

struct TimedLyricWord: Equatable, Sendable, Codable {
    let timestamp: TimeInterval
    let text: String
}

struct TimedLyricLine: Equatable, Identifiable, Sendable, Codable {
    let timestamp: TimeInterval
    let text: String
    let words: [TimedLyricWord]
    let endTimestamp: TimeInterval?

    init(timestamp: TimeInterval, text: String, words: [TimedLyricWord] = [], endTimestamp: TimeInterval? = nil) {
        self.timestamp = timestamp
        self.text = text
        self.words = words
        self.endTimestamp = endTimestamp
    }

    var id: String { "\(timestamp)-\(text)" }
}

struct TimedLyrics: Equatable, Sendable, Codable {
    let lines: [TimedLyricLine]
    let precision: LyricTimingPrecision
    let providerName: String
}

protocol TimedLyricsProviding: Sendable {
    func fetch(for track: SpotifyTrack) async throws -> TimedLyrics
}

enum LyricsLookupError: LocalizedError {
    case unavailable
    case malformed
    case network
    case server(Int)
    case rateLimited(TimeInterval)
    case responseTooLarge
    /// The catalogue knows this recording and marks it as having no words.
    case instrumental
    /// The words exist, but nobody has timed them to the recording yet.
    case untimedOnly

    var errorDescription: String? {
        switch self {
        case .instrumental: "This track is an instrumental."
        case .untimedOnly: "Lyrics exist for this song, but nobody has timed them to the music yet."
        case .unavailable: "No timed lyrics were found for this track."
        case .malformed: "The lyric timing data could not be read."
        case .network: "Timed lyrics could not be reached. Check your connection and retry."
        case .rateLimited: "The timed-lyrics service is busy. Retrying automatically…"
        case .server: "The timed-lyrics service is temporarily unavailable."
        case .responseTooLarge: "The timed-lyrics response was unexpectedly large."
        }
    }
}

/// Recovery is scoped to the current track task. Cancellation ends both the
/// request and its backoff; permanent catalog misses do not hammer the service.
enum LyricsRecovery {
    static func delay(for error: Error, attempt: Int) -> TimeInterval? {
        guard let error = error as? LyricsLookupError else { return nil }
        let backoff: [Double] = [2, 5, 15, 30, 60]
        let delay = backoff[min(max(0, attempt), backoff.count - 1)]
        switch error {
        case .network: return delay
        case .server(let status) where status == 408 || status == 429 || (500...599).contains(status): return delay
        case .rateLimited(let minimum): return max(delay, minimum.isFinite ? max(0, minimum) : 60)
        default: return nil
        }
    }

    static func fetch(for track: SpotifyTrack, provider: any TimedLyricsProviding,
                      sleep: @Sendable (TimeInterval) async throws -> Void = { seconds in
                          try await Task.sleep(for: .seconds(seconds))
                      },
                      onRetry: @Sendable (TimeInterval) async -> Void = { _ in }) async throws -> TimedLyrics {
        var attempt = 0
        while true {
            try Task.checkCancellation()
            do {
                let document = try await provider.fetch(for: track)
                try Task.checkCancellation()
                return document
            } catch {
                try Task.checkCancellation()
                guard let delay = delay(for: error, attempt: attempt) else { throw error }
                attempt = min(attempt + 1, 4)
                await onRetry(delay)
                try await sleep(delay)
            }
        }
    }
}

/// How a track reported by a streaming player is recognised in a lyric catalogue. Pure, so every rule
/// here is tested without a network.
enum LyricMatch {
    /// What a catalogue offers for one recording.
    struct Candidate: Equatable {
        var title: String
        var artist: String
        var duration: Double?
        var timed = false
        var wordTimed = false
        var instrumental = false
        var untimedText = false
    }

    /// Letters and digits only, case and accents folded, in any script.
    static func normalize(_ value: String) -> String {
        let folded = value.lowercased().folding(options: [.diacriticInsensitive, .widthInsensitive], locale: nil)
        let kept = folded.unicodeScalars.filter { CharacterSet.alphanumerics.contains($0) }
        return String(String.UnicodeScalarView(kept))
    }

    /// Edition notes a streaming catalogue appends to a title. They name the release, not the song.
    /// "Live", "Acoustic" and "Remix" are deliberately absent: those are different recordings.
    private static let editionNote = #"(remaster(ed)?|version|edit|mono|stereo|deluxe|anniversary|bonus|single|explicit|clean|from |feat\.?|featuring|ft\.|with |soundtrack|original|album|reissue|expanded|edition|digital)"#

    /// The song's own title: "Heroes - 2017 Remaster" and "Heroes (feat. X) [Single Version]" are both "Heroes".
    static func coreTitle(_ title: String) -> String {
        var result = title
        let patterns = [#"\s*[\(\[][^\)\]]*"# + editionNote + #"[^\)\]]*[\)\]]"#,
                        #"\s+[-–—]\s+[^-–—]*"# + editionNote + #".*$"#]
        for pattern in patterns {
            result = result.replacingOccurrences(of: pattern, with: "", options: [.regularExpression, .caseInsensitive])
        }
        let trimmed = result.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? title : trimmed
    }

    /// The first credited artist: "A, B & C" and "A feat. B" are both "A".
    static func leadArtist(_ artist: String) -> String {
        let parts = artist.replacingOccurrences(of: #"\s*(,|;| & | feat\.? | featuring | ft\. | x | with )\s*"#, with: "\u{1F}",
                                                options: [.regularExpression, .caseInsensitive])
            .components(separatedBy: "\u{1F}")
        let lead = (parts.first ?? artist).trimmingCharacters(in: .whitespacesAndNewlines)
        return lead.isEmpty ? artist : lead
    }

    /// True when a catalogue entry is the recording that is playing: same song, same lead artist, and the
    /// same length to within three seconds. Length is what separates a recording from its other versions,
    /// and a lyric timed to another version would be wrong on every line.
    static func accepts(_ candidate: Candidate, title: String, artist: String, duration: Double) -> Bool {
        let wanted = normalize(coreTitle(title)), offered = normalize(coreTitle(candidate.title))
        if wanted.isEmpty {
            // Titles made only of symbols ("÷", "!!!") have nothing left to fold; compare them as written.
            guard title.trimmingCharacters(in: .whitespaces).lowercased() == candidate.title.trimmingCharacters(in: .whitespaces).lowercased() else { return false }
        } else if wanted != offered { return false }
        let lead = normalize(leadArtist(artist)), theirs = normalize(candidate.artist)
        let theirLead = normalize(leadArtist(candidate.artist))
        guard !lead.isEmpty, !theirs.isEmpty, theirs.contains(lead) || (theirLead.count > 1 && normalize(artist).contains(theirLead)) else { return false }
        guard duration > 0, let theirDuration = candidate.duration else { return duration <= 0 }
        return abs(theirDuration - duration) <= 3
    }

    /// Of two readable lyrics for the same recording, the better one: the more of it that is credibly timed
    /// word by word (judged in fifths, so near-equals fall to the next rule), then the closer in length.
    static func prefers(wordShare first: Double, offBy firstGap: Double, overWordShare second: Double, offBy secondGap: Double) -> Bool {
        let a = Int((first * 5).rounded()), b = Int((second * 5).rounded())
        return a != b ? a > b : firstGap < secondGap
    }

    /// The share of a lyric's sung lines that are timed word by word: 1 for a fully word-timed lyric,
    /// 0 for a line-timed one. One-word lines say nothing either way.
    static func wordShare(of lyrics: TimedLyrics) -> Double {
        let sung = lyrics.lines.filter { $0.text.split(whereSeparator: \.isWhitespace).count >= 2 }
        guard !sung.isEmpty else { return 0 }
        return Double(sung.filter { !$0.words.isEmpty }.count) / Double(sung.count)
    }

    /// The name a listener gives their own lyric file for a song: "Artist - Title".
    static func fileStem(title: String, artist: String) -> String { normalize(leadArtist(artist)) + "-" + normalize(coreTitle(title)) }
}

/// Lyrics a listener supplies themselves. A `.lrc` file named "Artist - Title.lrc" in the Lyrics folder is
/// used before anything is looked up, so any song can be given lyrics, or better-timed ones.
enum LocalLyrics {
    static var folder: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Lyricly", isDirectory: true).appendingPathComponent("Lyrics", isDirectory: true)
    }

    static func find(for track: SpotifyTrack, in folder: URL = LocalLyrics.folder) -> TimedLyrics? {
        guard let files = try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil) else { return nil }
        let wanted = LyricMatch.fileStem(title: track.title, artist: track.artist)
        let titleOnly = LyricMatch.normalize(LyricMatch.coreTitle(track.title))
        var fallback: URL?
        for file in files where file.pathExtension.lowercased() == "lrc" {
            let stem = file.deletingPathExtension().lastPathComponent
            let pieces = stem.components(separatedBy: " - ")
            if pieces.count >= 2, LyricMatch.fileStem(title: pieces.dropFirst().joined(separator: " - "), artist: pieces[0]) == wanted {
                return read(file)
            }
            if LyricMatch.normalize(stem) == titleOnly { fallback = file }
        }
        return fallback.flatMap(read)
    }

    private static func read(_ file: URL) -> TimedLyrics? {
        guard let size = (try? file.resourceValues(forKeys: [.fileSizeKey]))?.fileSize, size <= 2_000_000,
              let text = try? String(contentsOf: file, encoding: .utf8) else { return nil }
        let lines = LRCParser.parse(text)
        guard lines.contains(where: { !$0.text.isEmpty }) else { return nil }
        return TimedLyrics(lines: lines, precision: lines.contains(where: WordTimingResolver.hasIndividualWordTiming) ? .word : .line,
                           providerName: "your Lyrics folder")
    }
}

/// Lyrics already found, kept on disk: a song played again appears at once and works offline, and the
/// catalogue is not asked the same question twice.
struct LyricsShelf: Sendable {
    struct Entry: Codable {
        enum Outcome: String, Codable { case found, instrumental, untimedOnly, missing }
        var outcome: Outcome
        var lyrics: TimedLyrics?
        var savedAt: Date
        /// Which reading of the catalogue made this answer. An answer from an older reading is asked again.
        var version: Int? = LyricsShelf.reading
    }

    /// Raised whenever lyrics are chosen or decoded differently, so nothing kept under the old rules is shown.
    /// 2: word times a voice could not have sung are no longer believed.
    static let reading = 2

    var folder: URL = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("xyz.lyricly.app", isDirectory: true).appendingPathComponent("Lyrics", isDirectory: true)

    /// How long an answer is trusted. The catalogue grows: a song without lyrics today may have them
    /// tomorrow, and a line-timed song may gain word timing, so only word-timed answers are kept for long.
    static func lifetime(of entry: Entry) -> TimeInterval {
        switch entry.outcome {
        case .found: entry.lyrics?.precision == .word ? 90 * 86_400 : 7 * 86_400
        case .instrumental: 30 * 86_400
        case .untimedOnly, .missing: 86_400
        }
    }

    private func file(for track: SpotifyTrack) -> URL {
        let name = "\(LyricMatch.fileStem(title: track.title, artist: track.artist))-\(Int(track.duration.isFinite ? max(0, min(track.duration, 86_400)) : 0))"
        // File names are limited; hash anything long, and anything that folded to nothing.
        let safe = name.utf8.count <= 120 && name.count > 3 ? name : String(name.utf8.reduce(UInt64(14_695_981_039_346_656_037)) { ($0 ^ UInt64($1)) &* 1_099_511_628_211 }, radix: 16)
        return folder.appendingPathComponent(safe).appendingPathExtension("json")
    }

    func entry(for track: SpotifyTrack, now: Date = Date()) -> Entry? {
        guard let data = try? Data(contentsOf: file(for: track)), data.count <= 2_000_000,
              let entry = try? JSONDecoder().decode(Entry.self, from: data), entry.version == Self.reading,
              now.timeIntervalSince(entry.savedAt) >= 0, now.timeIntervalSince(entry.savedAt) < Self.lifetime(of: entry) else { return nil }
        return entry
    }

    func save(_ entry: Entry, for track: SpotifyTrack) {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        if let data = try? JSONEncoder().encode(entry) { try? data.write(to: file(for: track), options: .atomic) }
    }

    func forget(_ track: SpotifyTrack) { try? FileManager.default.removeItem(at: file(for: track)) }
}

/// Finds timed lyrics for the playing track: the listener's own file first, then what is already on
/// the shelf, then LRCLIB's open catalogue.
/// LRCLIB is community-run. A commercial release should add a licensed catalogue ahead of it.
actor SyncedLyricsProvider: TimedLyricsProviding {
    private static let maximumResponseBytes = 2_000_000
    private struct Record: Decodable {
        let trackName: String?
        let artistName: String?
        let duration: Double?
        let instrumental: Bool?
        let hasWordSync: Bool?
        let plainLyrics: String?
        let syncedLyrics: String?
        let lyricsfile: String?

        var candidate: LyricMatch.Candidate {
            .init(title: trackName ?? "", artist: artistName ?? "", duration: duration,
                  timed: syncedLyrics?.isEmpty == false || lyricsfile?.isEmpty == false,
                  wordTimed: hasWordSync == true && lyricsfile?.isEmpty == false,
                  instrumental: instrumental == true, untimedText: plainLyrics?.isEmpty == false)
        }
    }
    private let session: URLSession
    private let shelf: LyricsShelf
    private let localFolder: URL

    init(shelf: LyricsShelf = LyricsShelf(), localFolder: URL = LocalLyrics.folder) {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 12
        configuration.timeoutIntervalForResource = 18
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        configuration.httpAdditionalHeaders = ["User-Agent": "Lyricly/0.1 (macOS)"]
        session = URLSession(configuration: configuration)
        self.shelf = shelf
        self.localFolder = localFolder
    }

    /// Looks again from the catalogue, ignoring what was kept. For "Look Again".
    func forget(_ track: SpotifyTrack) { shelf.forget(track) }

    func fetch(for track: SpotifyTrack) async throws -> TimedLyrics {
        try Task.checkCancellation()
        if let own = LocalLyrics.find(for: track, in: localFolder) { return own }
        if let kept = shelf.entry(for: track) {
            switch kept.outcome {
            case .found: if let lyrics = kept.lyrics { return lyrics }
            case .instrumental: throw LyricsLookupError.instrumental
            case .untimedOnly: throw LyricsLookupError.untimedOnly
            case .missing: throw LyricsLookupError.unavailable
            }
        }
        do {
            let lyrics = try await search(for: track)
            shelf.save(.init(outcome: .found, lyrics: lyrics, savedAt: Date()), for: track)
            return lyrics
        } catch let error as LyricsLookupError {
            // Only a definite answer is kept. A network fault says nothing about the song.
            switch error {
            case .instrumental: shelf.save(.init(outcome: .instrumental, lyrics: nil, savedAt: Date()), for: track)
            case .untimedOnly: shelf.save(.init(outcome: .untimedOnly, lyrics: nil, savedAt: Date()), for: track)
            case .unavailable: shelf.save(.init(outcome: .missing, lyrics: nil, savedAt: Date()), for: track)
            default: break
            }
            throw error
        }
    }

    /// Asks the catalogue in widening steps and stops at the first answer that is credibly timed word by
    /// word. A recording is often entered several times, once per album it appears on, and only some
    /// entries are timed word by word, so the exact album's entry is not always the best one for the same
    /// recording. An entry's own claim to word timing is not taken on trust: it is decoded and judged.
    private func search(for track: SpotifyTrack) async throws -> TimedLyrics {
        let core = LyricMatch.coreTitle(track.title), lead = LyricMatch.leadArtist(track.artist)
        var matches: [Record] = []
        var readable: [(lyrics: TimedLyrics, share: Double, offBy: Double)] = []
        var asked = Set<[String]>()
        /// The catalogue's own answer for this exact title, artist, album and length is taken at its word;
        /// anything found by searching has to be the same recording.
        func take(_ records: [Record], trusted: Bool) {
            for record in records where trusted || LyricMatch.accepts(record.candidate, title: track.title, artist: track.artist, duration: track.duration) {
                matches.append(record)
                guard record.candidate.timed,
                      let lyrics = try? LyricsDocumentDecoder.decode(lyricsfile: record.lyricsfile, syncedLyrics: record.syncedLyrics),
                      !lyrics.lines.isEmpty else { continue }
                readable.append((lyrics, LyricMatch.wordShare(of: lyrics), abs((record.duration ?? track.duration) - track.duration)))
            }
        }
        func settled() -> Bool { readable.contains { $0.share >= 0.8 } }

        // The exact question needs the song's length. A song that has none yet, or never will (a radio
        // stream), is not asked that way: the catalogue refuses a length of nothing, and the searches below
        // do not need one.
        if track.duration >= 1,
           let exact = try await record(path: "get", [("track_name", track.title), ("artist_name", track.artist),
                                                      ("album_name", track.album), ("duration", String(Int(track.duration)))]) {
            take([exact], trusted: true)
        }
        let steps: [[(String, String)]] = [
            [("track_name", track.title), ("artist_name", track.artist)],
            [("track_name", core), ("artist_name", lead)],
            [("q", "\(core) \(lead)")]
        ]
        // The catalogue returns at most twenty entries for a question, in no useful order, so a word-timed
        // entry can be missing from one answer and present in the next. Every step is tried until one is
        // found; the answer is then kept on the shelf, so this is paid once per song.
        for step in steps where !settled() {
            let signature = step.map { "\($0.0)=\($0.1)" }
            guard asked.insert(signature).inserted else { continue }
            try Task.checkCancellation()
            take(try await records(path: "search", step), trusted: false)
        }

        let best = readable.min { LyricMatch.prefers(wordShare: $0.share, offBy: $0.offBy, overWordShare: $1.share, offBy: $1.offBy) }
        if let best { return best.lyrics }
        if matches.contains(where: { $0.candidate.instrumental }) { throw LyricsLookupError.instrumental }
        if matches.contains(where: { $0.candidate.untimedText }) { throw LyricsLookupError.untimedOnly }
        throw LyricsLookupError.unavailable
    }

    private func url(_ path: String, _ items: [(String, String)]) -> URL {
        var components = URLComponents(string: "https://lrclib.net/api/\(path)")!
        components.queryItems = items.map { URLQueryItem(name: $0.0, value: $0.1) }
        return components.url!
    }

    private func record(path: String, _ items: [(String, String)]) async throws -> Record? {
        let (data, response) = try await request(url(path, items))
        guard let http = response as? HTTPURLResponse else { throw LyricsLookupError.network }
        // 400: the catalogue could not make sense of the question. That is "no exact entry", and the
        // searches still deserve their turn; it is not the catalogue being out of reach.
        if http.statusCode == 404 || http.statusCode == 400 { return nil }
        guard http.statusCode == 200 else { throw LyricsLookupError.server(http.statusCode) }
        return try? JSONDecoder().decode(Record.self, from: data)
    }

    private func records(path: String, _ items: [(String, String)]) async throws -> [Record] {
        let (data, response) = try await request(url(path, items))
        guard let http = response as? HTTPURLResponse else { throw LyricsLookupError.network }
        guard http.statusCode == 200 else { throw LyricsLookupError.server(http.statusCode) }
        return (try? JSONDecoder().decode([Record].self, from: data)) ?? []
    }

    private func request(_ url: URL) async throws -> (Data, URLResponse) {
        do {
            let result = try await session.data(from: url)
            guard result.0.count <= Self.maximumResponseBytes else { throw LyricsLookupError.responseTooLarge }
            if let http = result.1 as? HTTPURLResponse, http.statusCode == 429 {
                let header = http.value(forHTTPHeaderField: "Retry-After") ?? ""
                let formatter = DateFormatter()
                formatter.locale = Locale(identifier: "en_US_POSIX")
                formatter.timeZone = TimeZone(secondsFromGMT: 0)
                formatter.dateFormat = "EEE, dd MMM yyyy HH:mm:ss z"
                let delay = Double(header) ?? formatter.date(from: header)?.timeIntervalSinceNow ?? 60
                throw LyricsLookupError.rateLimited(delay)
            }
            return result
        } catch let error as LyricsLookupError {
            throw error
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            throw LyricsLookupError.network
        }
    }
}

enum LRCParser {
    private static let linePattern = #"\[(\d{1,2}):(\d{2}(?:\.\d{1,3})?)\]"#
    private static let wordPattern = #"<(\d{1,2}):(\d{2}(?:\.\d{1,3})?)>"#

    /// Parses ordinary LRC plus Enhanced LRC word timestamps when supplied.
    static func parse(_ lrc: String) -> [TimedLyricLine] {
        guard let lineRegex = try? NSRegularExpression(pattern: linePattern),
              let wordRegex = try? NSRegularExpression(pattern: wordPattern) else { return [] }
        var parsed: [TimedLyricLine] = []
        for sourceLine in lrc.components(separatedBy: .newlines) {
            let fullRange = NSRange(sourceLine.startIndex..., in: sourceLine)
            let lineMatches = lineRegex.matches(in: sourceLine, range: fullRange)
            guard !lineMatches.isEmpty else { continue }
            let payload = lineRegex.stringByReplacingMatches(in: sourceLine, range: fullRange, withTemplate: "")
            let payloadRange = NSRange(payload.startIndex..., in: payload)
            let wordMatches = wordRegex.matches(in: payload, range: payloadRange)
            let plainText = wordRegex.stringByReplacingMatches(in: payload, range: payloadRange, withTemplate: "")
                .trimmingCharacters(in: .whitespaces)
            let timedWords = parseWords(payload, matches: wordMatches)
            let firstTime = lineMatches.first.flatMap { timestamp(in: sourceLine, match: $0) } ?? 0
            for match in lineMatches {
                guard let time = timestamp(in: sourceLine, match: match) else { continue }
                let shifted = timedWords.map { TimedLyricWord(timestamp: $0.timestamp + (time - firstTime), text: $0.text) }
                parsed.append(TimedLyricLine(timestamp: time, text: plainText, words: shifted))
            }
        }
        // Stable ordering for equal timestamps. Keep explicit blank lines: they mark instrumental gaps.
        return parsed.enumerated().sorted {
            $0.element.timestamp == $1.element.timestamp ? $0.offset < $1.offset : $0.element.timestamp < $1.element.timestamp
        }.map(\.element)
    }

    private static func parseWords(_ payload: String, matches: [NSTextCheckingResult]) -> [TimedLyricWord] {
        guard !matches.isEmpty else { return [] }
        return matches.enumerated().compactMap { index, match in
            guard let time = timestamp(in: payload, match: match),
                  let matchRange = Range(match.range, in: payload) else { return nil }
            let start = matchRange.upperBound
            let end: String.Index
            if matches.indices.contains(index + 1), let nextRange = Range(matches[index + 1].range, in: payload) {
                end = nextRange.lowerBound
            } else {
                end = payload.endIndex
            }
            let text = payload[start..<end].trimmingCharacters(in: .whitespaces)
            guard !text.isEmpty else { return nil }
            return TimedLyricWord(timestamp: time, text: text)
        }
    }

    private static func timestamp(in source: String, match: NSTextCheckingResult) -> TimeInterval? {
        guard let minuteRange = Range(match.range(at: 1), in: source),
              let secondRange = Range(match.range(at: 2), in: source),
              let minutes = TimeInterval(source[minuteRange]),
              let seconds = TimeInterval(source[secondRange]), seconds < 60 else { return nil }
        return minutes * 60 + seconds
    }
}

enum WordTimingResolver {
    static func hasIndividualWordTiming(_ line: TimedLyricLine) -> Bool {
        let count = line.text.split(whereSeparator: \.isWhitespace).count
        guard count > 0, line.words.count == count,
              line.words.allSatisfy({ $0.timestamp.isFinite && $0.timestamp >= line.timestamp && $0.text.split(whereSeparator: \.isWhitespace).count == 1 }) else { return false }
        guard zip(line.words, line.text.split(whereSeparator: \.isWhitespace)).allSatisfy({ $0.text.trimmingCharacters(in: .whitespacesAndNewlines) == String($1) }) else { return false }
        return zip(line.words, line.words.dropFirst()).allSatisfy { $0.timestamp < $1.timestamp }
    }
    /// True when word times could have come from a voice. The fastest rap runs at about seven words a
    /// second; a line that averages over eleven, starts four words inside a quarter of a second, or has a
    /// quarter of its words begin within a twentieth of a second of the one before, was timed by a machine
    /// that lost its place. Shown as written, those words light together.
    static func isSingable(_ starts: [Double]) -> Bool {
        guard starts.count >= 2, let first = starts.first, let last = starts.last else { return true }
        let gaps = zip(starts, starts.dropFirst()).map { $1 - $0 }
        if gaps.count == 1 { return gaps[0] >= 0.05 }
        if (last - first) / Double(gaps.count) < 0.09 { return false }
        let rushed = Double(gaps.filter { $0 < 0.06 }.count) / Double(gaps.count)
        if rushed >= (gaps.count >= 4 ? 0.25 : 0.4) { return false }
        return !starts.indices.dropLast(3).contains { starts[$0 + 3] - starts[$0] < 0.25 }
    }

    /// How long a word takes to sing, relative to others in its line: one beat for each syllable, and a
    /// little for the word itself. Syllables are counted as vowel groups in Latin script; in scripts
    /// written by syllable or by character (Devanagari, Hangul, Japanese, Chinese) each letter is one.
    static func sungWeight(_ word: String) -> Double {
        var groups = 0, letters = 0, inVowel = false, latin = false
        for scalar in word.lowercased().folding(options: .diacriticInsensitive, locale: nil).unicodeScalars {
            guard CharacterSet.letters.contains(scalar) else { inVowel = false; continue }
            letters += 1
            if scalar.value < 0x250 { latin = true }
            let vowel = "aeiouy".unicodeScalars.contains(scalar)
            if vowel, !inVowel { groups += 1 }
            inVowel = vowel
        }
        let syllables = latin ? max(1, groups) : max(1, letters)
        return Double(min(syllables, 8)) + 0.6
    }

    /// Shared word boundaries for graphics and highlighting. The final value
    /// is the line end; line-only sources remain explicitly estimated.
    static func boundaries(in line: TimedLyricLine, lineWordCount: Int,
                           nextLineTimestamp: TimeInterval?, enhanced: Bool) -> [Double] {
        guard lineWordCount > 0, line.timestamp.isFinite else { return [] }
        let defaultEnd = enhanced ? (line.words.last?.timestamp ?? line.timestamp) + 0.8 : line.timestamp + 4
        let end = max(line.timestamp + 0.04, line.endTimestamp ?? nextLineTimestamp ?? defaultEnd)
        guard end.isFinite else { return [] }
        if !enhanced || line.words.isEmpty {
            // A line with one time for the whole of it. The words are paced by how long each takes to sing
            // rather than given equal shares, so "I" does not last as long as "everything".
            let words = line.text.split(whereSeparator: \.isWhitespace)
            let weights = words.count == lineWordCount ? words.map { sungWeight(String($0)) } : Array(repeating: 1, count: lineWordCount)
            let total = weights.reduce(0, +)
            var times = [line.timestamp], run = 0.0
            for weight in weights {
                run += weight
                times.append(line.timestamp + (end - line.timestamp) * run / total)
            }
            return times
        }
        var times: [Double] = []
        for (index, segment) in line.words.enumerated() {
            guard segment.timestamp.isFinite else { return [] }
            let count = max(1, segment.text.split(whereSeparator: \.isWhitespace).count)
            let segmentEnd = line.words.indices.contains(index + 1) ? line.words[index + 1].timestamp : end
            for offset in 0..<count {
                times.append(segment.timestamp + max(0.08, segmentEnd - segment.timestamp) * Double(offset) / Double(count))
            }
        }
        guard times.count == lineWordCount else {
            return boundaries(in: line, lineWordCount: lineWordCount, nextLineTimestamp: nextLineTimestamp, enhanced: false)
        }
        times.append(max(end, (times.last ?? end) + 0.08))
        guard zip(times, times.dropFirst()).allSatisfy({ $0.isFinite && $1.isFinite && $1 > $0 }) else { return [] }
        return times
    }

    static func position(
        in line: TimedLyricLine,
        lineWordCount: Int,
        nextLineTimestamp: TimeInterval?,
        playbackTime: TimeInterval
    ) -> Double {
        guard lineWordCount > 0, !line.words.isEmpty, playbackTime.isFinite else { return 0 }
        let timestamps = boundaries(in: line, lineWordCount: lineWordCount, nextLineTimestamp: nextLineTimestamp, enhanced: true)
        guard timestamps.count == lineWordCount + 1 else { return 0 }
        let active = min(lineWordCount - 1, timestamps.lastIndex(where: { $0 <= playbackTime }) ?? 0)
        let currentTime = timestamps[active]
        let nextTime = timestamps[active + 1]
        let fraction = max(0, min(0.999, (playbackTime - currentTime) / max(0.08, nextTime - currentTime)))
        return min(Double(lineWordCount) - 0.001, Double(active) + fraction)
    }
}
