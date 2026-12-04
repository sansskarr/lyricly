import Foundation

/// A small, absolute-time lyric window travels to the saver. No view-local
/// history, wall clock, or generated asset is needed to reconstruct a frame.
struct AfterglowLine: Codable, Equatable, Sendable {
    let ordinal: Int
    let text: String
    let boundaries: [Double]
    var final: Bool = false

    var words: [String] { text.split(whereSeparator: \.isWhitespace).map(String.init) }
    var isValid: Bool {
        ordinal >= 0 && ordinal <= 1_000_000 && !words.isEmpty && words.count <= 256 && text.utf16.count <= 8192 &&
        boundaries.count == words.count + 1 &&
        zip(boundaries, boundaries.dropFirst()).allSatisfy { $0.isFinite && $1.isFinite && $0 >= 0 && $1 > $0 }
    }
}

enum AfterglowGesture: Int, CaseIterable, Sendable {
    case drift, sweep, unfurl, orbit, split, cascade, recoil, wave
}

struct AfterglowPoint: Equatable, Sendable { let x: Double; let y: Double }

/// Stable surprise: select once from phrase identity, rather than re-rolling
/// every frame or cycling through a predictable ordinal modulo sequence.
struct AfterglowFlight: Equatable, Sendable {
    let gesture: AfterglowGesture
    let direction: Double
    let vertical: Double
    let pace: Double
    let breadth: Double
    let curl: Double
    let shutter: Double

    init(seed: UInt64) {
        func random(_ salt: UInt64) -> Double {
            let value = Self.mix(seed &+ salt)
            return Double(value >> 11) / Double(UInt64(1) << 53)
        }
        gesture = AfterglowGesture.allCases[Int(Self.mix(seed) % UInt64(AfterglowGesture.allCases.count))]
        direction = random(1) < 0.5 ? -1 : 1
        vertical = random(2) < 0.32 ? -1 : 1
        pace = 0.85 + random(3) * 0.35
        breadth = 0.8 + random(4) * 0.4
        curl = 0.8 + random(5) * 0.45
        shutter = 0.65 + random(6) * 0.3
    }

    static func mix(_ input: UInt64) -> UInt64 {
        var value = input &+ 0x9E3779B97F4A7C15
        value = (value ^ (value >> 30)) &* 0xBF58476D1CE4E5B9
        value = (value ^ (value >> 27)) &* 0x94D049BB133111EB
        return value ^ (value >> 31)
    }

    func position(origin: AfterglowPoint, centre: AfterglowPoint, age: Double,
                  lane: Double, hero: Bool, motion: Double) -> AfterglowPoint {
        let duration: Double
        switch gesture {
        case .sweep: duration = 0.85
        case .recoil: duration = 1.2
        case .orbit, .unfurl: duration = 1.65
        default: duration = 1.35
        }
        let p = AfterglowScore.smooth(age * pace / (duration * (hero ? 1.12 : 1)))
        let rx = origin.x - centre.x, ry = origin.y - centre.y
        let collapse = AfterglowScore.smooth(age * pace / 0.65) * 0.94
        let fan = sin(lane * .pi) * 18 * p
        var dx = 0.0, dy = 0.0, localX = rx, localY = ry * (1 - collapse)
        switch gesture {
        case .drift:
            dx = direction * 330 * p
            dy = vertical * (150 * p + 85 * sin(p * .pi))
            localX *= 1 + p * 0.38
        case .sweep:
            dx = direction * 640 * p
            dy = vertical * (60 * p + 90 * sin(p * .pi))
            localX *= 1 + p * 0.65
        case .unfurl:
            let angle = direction * p * 1.1 * curl
            localX = rx * cos(angle) - ry * sin(angle)
            localY = (rx * sin(angle) + ry * cos(angle)) * (1 - p * 0.55)
            dx = direction * (200 * sin(p * .pi) + 120 * p)
            dy = 290 * p
        case .orbit:
            let angle = direction * p * .pi * 1.8 * curl
            localX = (rx * cos(angle) - ry * sin(angle)) * (1 - p * 0.65)
            localY = (rx * sin(angle) + ry * cos(angle)) * (1 - p * 0.65)
            dx = direction * 130 * p + 100 * sin(angle) * sin(p * .pi)
            dy = vertical * 100 * p + 110 * (1 - cos(angle)) * sin(p * .pi)
        case .split:
            let wing = rx < 0 ? -1.0 : 1.0
            dx = wing * (400 * p + 80 * sin(p * .pi))
            dy = vertical * (130 * p + 110 * sin(p * .pi))
            localX *= 1 - p * 0.35
        case .cascade:
            dx = direction * 95 * p + 40 * sin(p * 4 + lane * .pi) * p
            dy = -440 * p * p
            localX *= 1 - p * 0.2
            localY = ry * (1 - p * 0.4)
        case .recoil:
            let gather = AfterglowScore.smooth(p / 0.35)
            let launch = AfterglowScore.ease((p - 0.28) / 0.72)
            localX *= 1 - gather * 0.7
            localY = ry * (1 - gather * 0.7)
            dx = direction * 580 * launch
            dy = vertical * 230 * launch
        case .wave:
            dx = direction * 460 * p
            dy = vertical * (90 * p + 110 * sin(p * .pi * 2) * curl)
            localX *= 1 + 0.3 * p
            localY += 30 * sin(rx / 160 + p * 5) * p
        }
        let strength = AfterglowScore.clamp(motion)
        return AfterglowPoint(
            x: origin.x + (dx * breadth + localX - rx) * strength,
            y: origin.y + (dy + localY - ry + fan) * strength)
    }
}

struct AfterglowPhrase: Equatable, Sendable {
    let lineOrdinal: Int
    let ordinal: Int
    let words: [String]
    let boundaries: [Double]
    let final: Bool
    var start: Double { boundaries[0] }
    var end: Double { boundaries[boundaries.count - 1] }
    var flight: AfterglowFlight {
        // Explicit hashing stays identical across processes and Swift releases.
        var seed = UInt64(14695981039346656037)
        for byte in words.joined(separator: " ").utf8 { seed = (seed ^ UInt64(byte)) &* 1099511628211 }
        seed = AfterglowFlight.mix(seed ^ UInt64(ordinal) ^ start.bitPattern)
        return AfterglowFlight(seed: seed)
    }
    var gesture: AfterglowGesture { flight.gesture }
    var direction: Double { flight.direction }
    var centre: Double { 640 }
    var lifetime: Double {
        if final { return 2.55 }
        switch gesture {
        case .drift, .cascade: return 1.9
        case .sweep: return 1.75
        case .unfurl, .orbit: return 2.4
        case .split, .wave: return 2.15
        case .recoil: return 2.2
        }
    }
    /// Depart only after the phrase's last timestamp, never before a sung word
    /// has finished. Short phrases use a shorter stagger to avoid a backlog.
    func departure(unit: Int) -> Double {
        end + min(0.12, Double(unit) * min(0.025, max(0, (end - start) / Double(max(1, words.count)) * 0.08)))
    }
    func entrance(at time: Double, unit: Int = 0) -> Double {
        AfterglowScore.ease((time - start - Double(unit) * min(0.025, (end - start) / 24)) / min(0.48, max(0.12, (end - start) * 0.3)))
    }
    func sharpOpacity(at time: Double, unit: Int = 0) -> Double {
        entrance(at: time, unit: unit) * (1 - AfterglowScore.smooth((time - departure(unit: unit)) / 0.18))
    }
}

enum AfterglowScore {
    static let maximumTail = 2.75
    static func clamp(_ value: Double) -> Double { value.isFinite ? min(1, max(0, value)) : 0 }
    static func ease(_ value: Double) -> Double { 1 - pow(1 - clamp(value), 4) }
    static func smooth(_ value: Double) -> Double { let p = clamp(value); return p * p * (3 - 2 * p) }

    static func phrases(lines: [AfterglowLine], fullLine: Bool = false) -> [AfterglowPhrase] {
        lines.prefix(6).filter(\.isValid).flatMap { line in
            let words = line.words
            // Complete native-script runs remain together for joining, bidi
            // and conjunct shaping. Long runs wrap natively in the painter.
            let native = words.joined().unicodeScalars.contains { CharacterSet.letters.contains($0) && $0.value > 0x024F }
            var ranges: [Range<Int>] = []
            if fullLine || native || words.count <= 7 {
                ranges = [words.indices]
            } else {
                var start = 0
                for index in words.indices {
                    let count = index - start + 1
                    let punctuated = words[index].last.map { ",;:!?)]".contains($0) } ?? false
                    if count >= 6 || (count >= 3 && punctuated) {
                        ranges.append(start..<(index + 1)); start = index + 1
                    }
                }
                if start < words.count { ranges.append(start..<words.count) }
            }
            return ranges.enumerated().map { index, range in
                AfterglowPhrase(lineOrdinal: line.ordinal, ordinal: line.ordinal * 43 + index,
                    words: Array(words[range]), boundaries: Array(line.boundaries[range.lowerBound...range.upperBound]),
                    final: line.final && range.upperBound == words.count)
            }
        }
    }

    static func visible(_ phrases: [AfterglowPhrase], at time: Double) -> [AfterglowPhrase] {
        guard time.isFinite, time >= 0 else { return [] }
        // A dense passage must not pile up indefinitely. Keep the two most
        // recent departures plus the active phrase. No future lyric reveal.
        return Array(phrases.filter { time >= $0.start && time < $0.end + maximumTail }.suffix(3))
    }
}
