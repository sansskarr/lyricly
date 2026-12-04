import Foundation

/// Pure playback decisions: seek-safe and testable without Spotify or a running UI.
enum PlaybackPresentation {
    static func position(sample: Double, sampledAt: Date, now: Date, playing: Bool, duration: Double) -> Double {
        guard sample.isFinite else { return 0 }
        let elapsed = playing ? max(0, now.timeIntervalSince(sampledAt)) : 0
        // Never run indefinitely if the playback source stops responding.
        let value = max(0, sample + min(3, elapsed))
        return duration.isFinite && duration > 0 ? min(value, duration) : value
    }

    /// How much of a clock correction is still to be applied.
    ///
    /// Spotify is asked for its position every second or so, and each answer is off by a few hundredths of
    /// a second either way. Taking each answer at once made everything on screen twitch at every reading;
    /// the difference is instead eased in over the following second, so the clock never steps.
    static func slewRemaining(_ correction: Double, age: Double, over span: Double = 1.0) -> Double {
        guard correction.isFinite, age.isFinite, span > 0, age < span else { return 0 }
        let u = max(0, age / span)
        return correction * (1 - u * u * (3 - 2 * u))
    }

    /// Ship's wall: the lines around `time` with a clock for every word, the breaks between verses included.
    ///
    /// Ship scrolls one unbroken column of words. Handed only the line being sung, it had to rebuild the
    /// column at every line change; handed the stretch of song around now, it never does.
    static func wallWindow(lines: [TimedLyricLine], time: Double, enhanced: Bool) -> [AfterglowLine] {
        guard time.isFinite else { return [] }
        let sung = lines.indices.filter { !isBlank(lines[$0].text) && lines[$0].timestamp.isFinite }
        guard let first = sung.first, time >= lines[first].timestamp else { return [] }
        let place = sung.lastIndex { lines[$0].timestamp <= time } ?? 0
        var window: [AfterglowLine] = []
        for position in max(0, place - 5)...min(sung.count - 1, place + 2) {
            let index = sung[position]
            let boundaries = sungBoundaries(lines: lines, index: index, enhanced: enhanced)
            window.append(AfterglowLine(ordinal: index, text: lines[index].text, boundaries: boundaries))
            guard position + 1 < sung.count, let end = boundaries.last else { continue }
            // The same marks, at the same times, that `frame` shows while the song plays without words.
            let nextStart = lines[sung[position + 1]].timestamp
            guard nextStart - end >= minimumInterlude else { continue }
            let from = end + lineHold
            let span = max(0.3, nextStart - from)
            let cycles = max(1, Int((span / waitingCycle).rounded()))
            let length = span / Double(cycles)
            for turn in 0..<cycles {
                let begin = from + Double(turn) * length
                guard begin + length > time - 20, begin < time + 12 else { continue }
                window.append(AfterglowLine(ordinal: index, text: waitingLine,
                    boundaries: [begin, begin + length / 3, begin + 2 * length / 3, begin + length]))
            }
        }
        return window.filter(\.isValid)
    }

    static func lineIndex(lines: [TimedLyricLine], time: Double) -> Int? {
        guard time.isFinite else { return nil }
        return lines.lastIndex { $0.timestamp <= time }
    }

    /// Derived from this track's score, so seeking or changing tracks cannot
    /// accidentally preserve a lyric from an earlier playback state.
    static func finalLyricHoldIndex(lines: [TimedLyricLine], time: Double, enhanced: Bool) -> Int? {
        guard time.isFinite,
              let index = lines.lastIndex(where: { !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) else { return nil }
        let line = lines[index]
        let count = line.text.split(whereSeparator: \.isWhitespace).count
        let next = lines.indices.contains(index + 1) ? lines[index + 1].timestamp : nil
        let boundaries = WordTimingResolver.boundaries(in: line, lineWordCount: count,
            nextLineTimestamp: next, enhanced: enhanced)
        guard let end = boundaries.last, time >= end else { return nil }
        return index
    }

    static func isGap(lines: [TimedLyricLine], time: Double, duration: Double, enhanced: Bool = false) -> Bool {
        guard let index = lineIndex(lines: lines, time: time) else { return true }
        if finalLyricHoldIndex(lines: lines, time: time, enhanced: enhanced) != nil { return false }
        return lines[index].text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// The next *sung* line, skipping explicit blank timestamps. This is used
    /// only to explain a real instrumental gap, never to display lyrics early.
    static func nextLyricStart(lines: [TimedLyricLine], time: Double) -> Double? {
        guard time.isFinite else { return nil }
        return lines.first {
            $0.timestamp > time && !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }?.timestamp
    }

    /// Countdown is an introduction to this track, never an interruption between verses.
    static func introLyricStart(lines: [TimedLyricLine], time: Double) -> Double? {
        guard time.isFinite, time >= 0,
              let first = lines.first(where: { !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }),
              time < first.timestamp else { return nil }
        return first.timestamp
    }

    static func afterglowWindow(lines: [TimedLyricLine], time: Double, enhanced: Bool) -> [AfterglowLine] {
        guard !lines.isEmpty, time.isFinite, time >= 0 else { return [] }
        let index = lineIndex(lines: lines, time: time) ?? 0
        let finalIndex = lines.lastIndex { !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        return (max(0, index - 3)...min(lines.count - 1, index + 1)).compactMap { ordinal in
            let line = lines[ordinal]
            let count = line.text.split(whereSeparator: \.isWhitespace).count
            guard count > 0 else { return nil }
            let nextStart = lines.indices.contains(ordinal + 1) ? lines[ordinal + 1].timestamp : nil
            return AfterglowLine(ordinal: ordinal, text: line.text,
                boundaries: WordTimingResolver.boundaries(in: line, lineWordCount: count,
                    nextLineTimestamp: nextStart, enhanced: enhanced), final: ordinal == finalIndex)
        }
    }
}

/// What a style is given to perform at one moment of a song.
///
/// A style is never handed an empty line. Before the first lyric, between verses, after the last
/// lyric and when a track has no timed lyrics at all, it still receives words and a clock, so its
/// own mechanism keeps working: the sign strikes, the flaps turn, the keys go down.
struct PresentationFrame: Equatable {
    enum Kind: String, Equatable {
        /// A lyric is being sung, or has just been sung and is still held.
        case singing
        /// Before the first lyric.
        case intro
        /// An instrumental stretch between lyrics.
        case interlude
        /// After the last lyric has been held.
        case outro
        /// The track has no timed lyrics.
        case untimed
    }
    var kind: Kind
    var previous: String
    var current: String
    var next: String
    /// Absolute song times: one per word, plus the end. A word whose time has passed is sung.
    var boundaries: [Double]
    /// Changes whenever the presented line changes, including each turn of a waiting cycle.
    var identity: String
    /// The word position at the moment the frame was made.
    var position: Double
    /// True while the words on screen are the song's own lyric.
    var isLyric: Bool { kind == .singing }
}

extension PlaybackPresentation {
    /// Three marks a style performs one after another while the music plays without words.
    static let waitingLine = "\u{25CF} \u{25CF} \u{25CF}"
    /// One turn of the waiting marks. The last turn always ends exactly as the next lyric begins.
    static let waitingCycle = 3.6
    /// A break shorter than this simply holds the line just sung.
    static let minimumInterlude = 5.0
    /// How long a finished line is held before a break begins.
    static let lineHold = 1.2
    /// How long the final lyric is held before the song's own card returns.
    static let finalHold = 6.0

    /// True when a presentation identity names a sung lyric, not the waiting marks or the song's card.
    /// Symbols, which interpret meaning, belong only to lyrics.
    static func isLyricIdentity(_ identity: String) -> Bool { StyleKit.isLyricIdentity(identity) }

    private static func wordCount(_ text: String) -> Int { text.split(whereSeparator: \.isWhitespace).count }
    private static func isBlank(_ text: String) -> Bool { text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    /// Ship and Fisheye keep their own opening countdown, their held final word and their no-lyrics card.
    /// Everything between, the sung lines and the breaks, they take from `frame` like every other style.
    static func legacyStyleTakes(_ kind: PresentationFrame.Kind, lyricsAvailable: Bool, holdingFinalLyric: Bool) -> Bool {
        guard lyricsAvailable else { return false }
        switch kind {
        case .interlude: return true
        case .singing: return !holdingFinalLyric
        case .intro, .outro, .untimed: return false
        }
    }

    /// Where the song is within a line: whole words sung, plus the fraction of the word in progress.
    static func wordPosition(boundaries: [Double], time: Double) -> Double {
        guard boundaries.count >= 2, time.isFinite else { return 0 }
        let count = boundaries.count - 1
        if time <= boundaries[0] { return 0 }
        if time >= boundaries[count] { return Double(count) - 0.001 }
        let index = min(count - 1, boundaries.lastIndex { $0 <= time } ?? 0)
        let span = boundaries[index + 1] - boundaries[index]
        return min(Double(count) - 0.001, Double(index) + (span > 0 ? (time - boundaries[index]) / span : 0))
    }

    /// Word times for a sung line, with its end kept honest.
    ///
    /// Lyric files rarely say where a line ends. Taken literally, the last word before an
    /// instrumental break lasts the whole break, and a line-timed lyric crawls across it.
    /// When the next timestamp is far away the line is given a natural length instead.
    static func sungBoundaries(lines: [TimedLyricLine], index: Int, enhanced: Bool) -> [Double] {
        guard lines.indices.contains(index) else { return [] }
        let line = lines[index]
        let count = wordCount(line.text)
        guard count > 0 else { return [] }
        let following = lines.indices.contains(index + 1) ? lines[index + 1].timestamp : nil
        var end = following
        if line.endTimestamp == nil, let following {
            let natural: Double
            if enhanced, let last = line.words.last, last.timestamp.isFinite {
                natural = last.timestamp + 2.5
            } else {
                natural = line.timestamp + max(3.0, Double(count) * 0.9 + 2.0)
            }
            if following - natural > 4 { end = natural }
        }
        let times = WordTimingResolver.boundaries(in: line, lineWordCount: count, nextLineTimestamp: end, enhanced: enhanced)
        if times.count == count + 1 { return times }
        // A malformed line still gets an even, finite clock rather than no clock at all.
        let finish = max(line.timestamp + 0.4, end ?? line.timestamp + 4)
        return (0...count).map { line.timestamp + (finish - line.timestamp) * Double($0) / Double(count) }
    }

    /// The single decision about what is on screen at `time`. Pure, seek-safe and never empty.
    static func frame(lines: [TimedLyricLine], time: Double, enhanced: Bool, title: String, artist: String) -> PresentationFrame {
        /// The song's own card: its title, every word already lit, nothing pretending to be sung.
        func card(_ kind: PresentationFrame.Kind, previous: String = "", next: String = "") -> PresentationFrame {
            let text = isBlank(title) ? "\u{266A}" : title
            let count = wordCount(text)
            let settled = (0...count).map { -1_000_000 + Double($0) }
            return PresentationFrame(kind: kind, previous: previous, current: text, next: next, boundaries: settled,
                                     identity: "card-\(kind.rawValue)", position: Double(count) - 0.001)
        }
        /// The waiting marks, turning in whole cycles so the last one lands on the next lyric.
        func waiting(_ kind: PresentationFrame.Kind, from start: Double, to end: Double, previous: String, next: String, tag: String) -> PresentationFrame {
            let span = max(0.3, end - start)
            let cycles = max(1, Int((span / waitingCycle).rounded()))
            let length = span / Double(cycles)
            let turn = min(cycles - 1, max(0, Int((time - start) / length)))
            let begin = start + Double(turn) * length
            let marks = [begin, begin + length / 3, begin + 2 * length / 3, begin + length]
            return PresentationFrame(kind: kind, previous: previous, current: waitingLine, next: next, boundaries: marks,
                                     identity: "\(tag)-\(turn)", position: wordPosition(boundaries: marks, time: time))
        }

        guard time.isFinite else { return card(.untimed, next: artist) }
        let sung = lines.indices.filter { !isBlank(lines[$0].text) && lines[$0].timestamp.isFinite }
        guard let first = sung.first else { return card(.untimed, next: artist) }

        // How the song comes in: its own card, then the marks count the first lyric in.
        let firstStart = lines[first].timestamp
        if time < firstStart {
            if firstStart - time > waitingCycle { return card(.intro, next: lines[first].text) }
            return waiting(.intro, from: max(0, firstStart - waitingCycle), to: firstStart, previous: "", next: lines[first].text, tag: "intro")
        }

        let place = sung.lastIndex { lines[$0].timestamp <= time } ?? 0
        let index = sung[place]
        let boundaries = sungBoundaries(lines: lines, index: index, enhanced: enhanced)
        let end = boundaries.last ?? lines[index].timestamp
        let before = place > 0 ? lines[sung[place - 1]].text : ""
        let upcoming = place + 1 < sung.count ? sung[place + 1] : nil
        let singing = PresentationFrame(kind: .singing, previous: before, current: lines[index].text,
                                        next: upcoming.map { lines[$0].text } ?? "", boundaries: boundaries,
                                        identity: "line-\(index)", position: wordPosition(boundaries: boundaries, time: time))

        if let upcoming {
            // A break in the song: hold the line a moment, then wait in the style's own way.
            let nextStart = lines[upcoming].timestamp
            let waitStart = end + lineHold
            guard nextStart - end >= minimumInterlude, time >= waitStart else { return singing }
            return waiting(.interlude, from: waitStart, to: nextStart, previous: lines[index].text, next: lines[upcoming].text, tag: "gap-\(index)")
        }
        // How the song goes out: the last lyric is held, then the card returns until the track ends.
        return time >= end + finalHold ? card(.outro, previous: lines[index].text) : singing
    }
}

/// Where the music is coming from, as the window needs to know it.
enum MusicSource: Equatable {
    /// Not following Spotify: the built-in demo song plays.
    case demo
    /// Asked to follow Spotify; the first answer has not come back yet.
    case connecting
    /// Following Spotify, but nothing is playing there. Lyricly keeps checking and carries on by itself.
    case waiting
    /// Following Spotify, but it cannot be read until the listener installs or allows something.
    case needsAttention
    /// A song from Spotify is on screen.
    case live

    static func resolve(linked: Bool, connected: Bool, problem: SpotifyPlaybackError?) -> MusicSource {
        guard linked else { return .demo }
        if let problem { return problem.needsAttention ? .needsAttention : .waiting }
        return connected ? .live : .connecting
    }
}
