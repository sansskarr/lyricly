import Foundation
import Yams

/// Lyricsfile 1.0 is a draft, so unsupported versions and malformed structured
/// documents fall back to LRC. Never infer word precision from a flag alone.
enum LyricsDocumentDecoder {
    private struct Document: Decodable {
        let version: String
        let lines: [Line]?
    }
    private struct Line: Decodable {
        let text: String
        let start_ms: Int
        let end_ms: Int?
        let words: [Word]?
    }
    private struct Word: Decodable {
        let text: String
        let start_ms: Int
        let end_ms: Int?
    }

    /// Word-timed sources time what is sung, and a long word is often sung in pieces ("e" then "nough ").
    /// A piece that ends in white space closes a word, and the word starts when its first piece does.
    /// Without this, one split word made a whole line fall back to line timing.
    private static func words(from pieces: [Word], lineEnd: Int?) -> [TimedLyricWord] {
        var result: [TimedLyricWord] = []
        var text = "", start: Int?, end: Int?
        for (index, piece) in pieces.enumerated() {
            if start == nil { start = piece.start_ms }
            text += piece.text
            end = piece.end_ms ?? (pieces.indices.contains(index + 1) ? pieces[index + 1].start_ms : lineEnd)
            guard piece.text.last?.isWhitespace == true || index == pieces.count - 1 else { continue }
            let tokens = text.split(whereSeparator: \.isWhitespace).map(String.init)
            if let from = start {
                // A piece that carries several words shares its time between them.
                let span = max(0, Double((end ?? from) - from))
                for (offset, token) in tokens.enumerated() {
                    result.append(TimedLyricWord(timestamp: (Double(from) + span * Double(offset) / Double(tokens.count)) / 1000, text: token))
                }
            }
            text = ""; start = nil
        }
        return result
    }

    /// The line-timed lyric that came with a record, if it has one.
    private static func lineTimed(_ syncedLyrics: String?) -> TimedLyrics? {
        guard let syncedLyrics, !syncedLyrics.isEmpty else { return nil }
        let lines = LRCParser.parse(syncedLyrics)
        guard lines.contains(where: { !$0.text.isEmpty }) else { return nil }
        return TimedLyrics(lines: lines, precision: lines.contains(where: WordTimingResolver.hasIndividualWordTiming) ? .word : .line,
                           providerName: "LRCLIB")
    }

    /// How far a word-timed file's lines sit from the same lines in the record's line-timed lyric: the
    /// median, in seconds, over lines whose words match. Nil when too few lines can be compared.
    static func disagreement(between structured: [TimedLyricLine], and plain: [TimedLyricLine]) -> Double? {
        var times: [String: [Double]] = [:]
        for line in plain where !line.text.isEmpty { times[LyricMatch.normalize(line.text), default: []].append(line.timestamp) }
        let sung = structured.filter { !$0.text.isEmpty }
        let distances: [Double] = sung.compactMap { line in
            times[LyricMatch.normalize(line.text)]?.map { abs($0 - line.timestamp) }.min()
        }.sorted()
        guard distances.count >= 5, distances.count * 2 >= sung.count else { return nil }
        return distances[distances.count / 2]
    }

    static func decode(lyricsfile: String?, syncedLyrics: String?) throws -> TimedLyrics {
        if let lyricsfile, lyricsfile.utf8.count <= 2_000_000,
           let document = try? YAMLDecoder().decode(Document.self, from: lyricsfile),
           document.version == "1.0", let source = document.lines, source.count <= 10_000 {
            let valid = source.filter { line in
                (0...86_400_000).contains(line.start_ms) &&
                (line.end_ms.map { $0 >= line.start_ms && $0 <= 86_400_000 } ?? true)
            }
            // Reject partial documents rather than silently losing lyric lines.
            if valid.count == source.count, valid.contains(where: { !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) {
                let ordered = valid.enumerated().sorted {
                    $0.element.start_ms == $1.element.start_ms ? $0.offset < $1.offset : $0.element.start_ms < $1.element.start_ms
                }.map(\.element)
                var lines: [TimedLyricLine] = []
                var offered = 0, refused = 0
                for (index, line) in ordered.enumerated() {
                    let text = line.text.trimmingCharacters(in: .whitespacesAndNewlines)
                    let sourceWords = line.words ?? []
                    let validWords = sourceWords.count <= 1000 &&
                        sourceWords.map(\.text).joined().trimmingCharacters(in: .whitespacesAndNewlines) == text &&
                        sourceWords.allSatisfy { word in
                            word.start_ms >= line.start_ms && word.start_ms <= (line.end_ms ?? 86_400_000) &&
                            (word.end_ms.map { $0 >= word.start_ms && $0 <= (line.end_ms ?? 86_400_000) } ?? true)
                        }
                    var words = validWords ? Self.words(from: sourceWords, lineEnd: line.end_ms) : []
                    var end = line.end_ms
                    let candidate = TimedLyricLine(timestamp: Double(line.start_ms) / 1000, text: text,
                        words: words, endTimestamp: end.map { Double($0) / 1000 })
                    if !WordTimingResolver.hasIndividualWordTiming(candidate) { words = [] }
                    if words.count >= 2 {
                        offered += 1
                        // Some word-timed files were made by machine and pack a whole line into a fraction of
                        // a second. Shown as written, every word of the line lights at once. Such a line keeps
                        // its start and is paced like a line-timed one, and an end it could not have reached
                        // in that time is not believed either.
                        if !WordTimingResolver.isSingable(words.map(\.timestamp)) {
                            refused += 1
                            if let stated = end, Double(stated - line.start_ms) / 1000 < max(0.4, Double(words.count) * 0.12) { end = nil }
                            words = []
                        }
                    }
                    lines.append(TimedLyricLine(timestamp: candidate.timestamp, text: text, words: words,
                        endTimestamp: end.map { Double($0) / 1000 }))
                    // Explicit silence is evidence. Do not invent gaps from the
                    // length of the interval between otherwise unbounded lines.
                    if let end, end > line.start_ms,
                       index + 1 == ordered.count || end < ordered[index + 1].start_ms {
                        lines.append(.init(timestamp: Double(end) / 1000, text: ""))
                    }
                }
                // A file with two lines in five unsingable, or whose lines sit somewhere else than the same
                // record's line-timed lyric, is not trusted for its other lines or its line times either.
                let plain = lineTimed(syncedLyrics)
                let unreliable = offered >= 4 && refused * 5 > offered * 2
                let displaced = plain.flatMap { disagreement(between: lines, and: $0.lines) }.map { $0 > 1.5 } ?? false
                if let plain, unreliable || displaced { return plain }
                return TimedLyrics(lines: lines, precision: lines.contains(where: { !$0.words.isEmpty }) ? .word : .line,
                                   providerName: "LRCLIB")
            }
        }
        guard let syncedLyrics, !syncedLyrics.isEmpty else { throw LyricsLookupError.unavailable }
        guard let plain = lineTimed(syncedLyrics) else { throw LyricsLookupError.malformed }
        return plain
    }
}
