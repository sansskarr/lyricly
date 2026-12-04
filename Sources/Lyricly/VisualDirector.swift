import Foundation

enum VisualComposition: CaseIterable {
    case monument
    case orbit
    case portal
    case constellation
    case echo
}

enum VisualMotion {
    case breathe
    case drift
    case pulse
    case orbit
    case fracture
}

/// A small visual vocabulary can express many lyrics through shape and motion.
/// It is deliberately independent of the material chosen in the dashboard.
enum VisualGesture: String, Codable {
    case flow, radiance, veil, ascent, rush, fracture, pulse, echo, ambient
}

struct VisualDirection {
    let symbol: String?
    let secondarySymbol: String?
    let isFocusMatched: Bool
    let composition: VisualComposition
    let motion: VisualMotion
    let intensity: Double
    let seed: UInt64
    let gesture: VisualGesture
}

/// A small, deterministic score for the renderer. Meaning controls the marks;
/// the selected material controls their surface. No media generation occurs on
/// the playback clock.
struct VisualSceneRecipe {
    let primary: VisualGesture
    let secondary: VisualGesture?
    let energy: Double
    let spread: Double
    let horizontalBias: Double
    let verticalBias: Double
    let seed: UInt64
}

/// Converts a lyric phrase into a stable art direction. It is deterministic so the
/// same line retains its visual identity when the playback clock refreshes.
enum VisualDirector {
    static func recipe(line: String, activeWord: String, semanticTags: String = "") -> VisualSceneRecipe {
        let direction = direction(line: line, activeWord: activeWord, semanticTags: semanticTags)
        let phrase = normalize(line)
        let options = matchedGestures(in: phrase)
        let tagParts = semanticTags.lowercased().split(separator: "|").map(String.init)
        let modelSecondary = tagParts.dropFirst().compactMap { VisualGesture(rawValue: $0) }.first
        let secondary = direction.gesture == .ambient ? nil : (options + [modelSecondary].compactMap { $0 })
            .first { $0 != direction.gesture && $0 != .ambient }
        let variation = Double(direction.seed % 101) / 100
        let energetic = containsAny(phrase, ["run", "rush", "dance", "burn", "fire", "break", "crash", "भाग", "नाच", "आग", "टूट"])
        let quiet = containsAny(phrase, ["quiet", "slow", "soft", "sleep", "still", "धीरे", "चुप", "नींद"])
        let energy = min(1, max(0.30, direction.intensity + (energetic ? 0.18 : 0) - (quiet ? 0.16 : 0)))
        let vertical: Double = switch direction.gesture {
        case .ascent, .radiance: -0.10
        case .flow, .rush: 0.07
        case .veil, .echo: -0.03
        default: 0
        }
        return VisualSceneRecipe(primary: direction.gesture,
                                 secondary: secondary,
                                 energy: energy,
                                 spread: 0.84 + variation * 0.30,
                                 horizontalBias: (variation - 0.5) * 0.10,
                                 verticalBias: vertical + (variation - 0.5) * 0.06,
                                 seed: direction.seed)
    }

    static func direction(line: String, activeWord: String, semanticTags: String = "") -> VisualDirection {
        let phrase = normalize(line)
        let word = normalize(activeWord)
        let enriched = phrase + " " + normalize(semanticTags)
        let seed = stableHash(phrase)
        let focusSemantic = semanticSymbols(in: word, focus: word)
        let phraseSemantic = semanticSymbols(in: enriched, focus: word)
        let semantic = focusSemantic + phraseSemantic.filter { !focusSemantic.contains($0) }
        let composition = chooseComposition(seed: seed, symbolCount: semantic.count)
        let motion = chooseMotion(phrase: enriched, focus: word, seed: seed)
        let intensity = emotionalIntensity(phrase: enriched)
        // The sung word leads when it carries an image. Otherwise the phrase
        // keeps its direction, so function words do not make the scene flicker.
        let explicitGesture = visualGesture(in: word, focus: "") == .ambient
            ? visualGesture(in: phrase, focus: "")
            : visualGesture(in: word, focus: "")
        let modelPrimary = semanticTags.lowercased().split(separator: "|").first.map(String.init) ?? ""
        let gesture = explicitGesture == .ambient
            ? (VisualGesture(rawValue: modelPrimary) ?? .ambient)
            : explicitGesture

        return VisualDirection(
            symbol: semantic.first,
            secondarySymbol: semantic.dropFirst().first,
            isFocusMatched: !focusSemantic.isEmpty,
            composition: composition,
            motion: motion,
            intensity: intensity,
            seed: seed,
            gesture: gesture
        )
    }

    private static func visualGesture(in phrase: String, focus: String) -> VisualGesture {
        matchedGestures(in: phrase + " " + focus).first ?? .ambient
    }

    private static func matchedGestures(in phrase: String) -> [VisualGesture] {
        let words = phrase.split { !$0.isLetter }.map(String.init)
        func has(_ stems: [String]) -> Bool {
            words.contains { word in stems.contains { stem in word == stem || (stem.count >= 3 && word.hasPrefix(stem)) } }
        }
        var result: [VisualGesture] = []
        if has(["rain", "river", "water", "ocean", "sea", "wave", "flow", "tears", "melt", "बारिश", "पानी", "नदी", "समुद्र", "लहर", "बरस", "baarish", "barish", "paani", "nadi", "leher"]) { result.append(.flow) }
        if has(["light", "sun", "shine", "bright", "glow", "spark", "fire", "flame", "रोशनी", "सूरज", "चमक", "आग", "roshni", "suraj", "aag"]) { result.append(.radiance) }
        if has(["night", "moon", "dark", "shadow", "midnight", "रात", "चाँद", "चांद", "अंधेरा", "raat", "chaand", "chand", "andhera"]) { result.append(.veil) }
        if has(["rise", "fly", "sky", "higher", "above", "upward", "उड़", "उड़", "आसमान", "ऊपर", "ud", "aasman", "upar"]) { result.append(.ascent) }
        if has(["run", "drive", "dance", "move", "rush", "road", "train", "भाग", "नाच", "चल", "सफ़र", "सफर", "bhaag", "naach", "safar"]) { result.append(.rush) }
        if has(["break", "broken", "crash", "shatter", "fight", "torn", "टूट", "बिखर", "toot", "bikhar"]) { result.append(.fracture) }
        if has(["heart", "love", "kiss", "feel", "touch", "breathe", "beat", "दिल", "प्यार", "मोहब्बत", "साँस", "सांस", "dil", "pyaar", "pyar", "mohabbat", "saans"]) { result.append(.pulse) }
        if has(["remember", "memory", "again", "yesterday", "forever", "echo", "dream", "याद", "फिर", "सपना", "यादों", "yaad", "phir", "sapna"]) { result.append(.echo) }
        return result
    }

    private static func semanticSymbols(in phrase: String, focus: String) -> [String] {
        let words = (focus + " " + phrase).split(whereSeparator: { $0.isWhitespace }).map(String.init)
        let groups: [([String], String)] = [
            (["love", "heart", "darling", "baby", "romance", "lover", "beloved", "affection"], "heart.fill"),
            (["night", "moon", "midnight", "dark", "evening", "shadow", "lunar"], "moon.fill"),
            (["light", "sun", "bright", "shine", "gold", "morning", "daylight", "glow"], "sun.max.fill"),
            (["rain", "storm", "thunder", "cloud", "drizzle", "pour", "weather"], "cloud.rain.fill"),
            (["sky", "star", "heaven", "space", "galaxy", "wish", "dream", "magic"], "sparkles"),
            (["home", "room", "door", "house", "bed", "kitchen", "window"], "house.fill"),
            (["road", "drive", "car", "ride", "highway", "street", "wheel", "traffic"], "car.fill"),
            (["fire", "burn", "heat", "flame", "smoke", "ash", "hot"], "flame.fill"),
            (["world", "earth", "planet", "global", "country", "land"], "globe.americas.fill"),
            (["time", "late", "forever", "again", "hour", "minute", "second", "yesterday", "tomorrow"], "clock.fill"),
            (["eye", "look", "see", "watch", "stare", "vision", "view", "gaze"], "eye.fill"),
            (["music", "song", "sing", "sound", "voice", "melody", "rhythm", "beat", "radio"], "waveform"),
            (["dance", "move", "body", "groove", "sway", "party"], "figure.dance"),
            (["run", "escape", "leave", "chase", "race", "fast"], "figure.run"),
            (["fly", "high", "free", "bird", "wing", "air", "float"], "bird.fill"),
            (["call", "phone", "talk", "ring", "message", "hello", "goodbye"], "phone.fill"),
            (["cold", "ice", "snow", "freeze", "winter", "frozen"], "snowflake"),
            (["ocean", "sea", "water", "wave", "river", "swim", "blue", "tide"], "water.waves"),
            (["cry", "tear", "sad", "sorrow", "lonely", "pain", "grief"], "drop.fill"),
            (["touch", "hold", "hand", "stay", "reach", "feel", "close"], "hand.raised.fill"),
            (["stop", "wait", "still", "pause", "quiet", "silence"], "pause.fill"),
            (["go", "start", "forward", "begin", "next", "ahead"], "arrow.right"),
            (["break", "broken", "hurt", "danger", "crash", "fight", "war", "wild"], "bolt.fill"),
            (["life", "alive", "breathe", "breath", "pulse", "blood", "soul"], "waveform.path.ecg"),
            (["kiss", "lips", "mouth"], "mouth.fill"),
            (["money", "cash", "rich", "diamond", "golden", "million"], "dollarsign.circle.fill"),
            (["drink", "wine", "glass", "bottle", "champagne"], "wineglass.fill"),
            (["flower", "rose", "garden", "bloom", "spring"], "camera.macro"),
            (["tree", "forest", "wood", "leaf", "green", "nature"], "leaf.fill"),
            (["city", "town", "building", "downtown"], "building.2.fill"),
            (["train", "station", "rail"], "tram.fill"),
            (["plane", "airport", "flight", "travel"], "airplane"),
            (["ship", "boat", "sail"], "sailboat.fill"),
            (["key", "lock", "secret", "unlock"], "key.fill"),
            (["king", "queen", "crown", "royal"], "crown.fill"),
            (["smile", "happy", "laugh", "joy", "fun"], "face.smiling.fill"),
            (["ghost", "haunt", "dead", "death", "grave"], "moon.stars.fill"),
            (["fall", "falling", "drop", "down"], "arrow.down"),
            (["rise", "rising", "up", "above"], "arrow.up")
        ]

        var result: [String] = []
        for (tokens, symbol) in groups where tokens.contains(where: { token in matches(token, in: words) }) {
            if !result.contains(symbol) { result.append(symbol) }
            if result.count == 2 { break }
        }
        return result
    }

    private static func matches(_ token: String, in words: [String]) -> Bool {
        words.contains { word in
            word == token || (token.count >= 4 && word.hasPrefix(token))
        }
    }

    private static func chooseComposition(seed: UInt64, symbolCount: Int) -> VisualComposition {
        if symbolCount > 1 { return seed.isMultiple(of: 2) ? .orbit : .constellation }
        let choices = VisualComposition.allCases
        return choices[Int(seed % UInt64(choices.count))]
    }

    private static func chooseMotion(phrase: String, focus: String, seed: UInt64) -> VisualMotion {
        let text = phrase + " " + focus
        if containsAny(text, ["break", "broken", "crash", "hurt", "danger"]) { return .fracture }
        if containsAny(text, ["dance", "move", "run", "drive", "fly"]) { return .drift }
        if containsAny(text, ["heart", "love", "beat", "alive"]) { return .pulse }
        if containsAny(text, ["world", "moon", "star", "again", "around"]) { return .orbit }
        return seed.isMultiple(of: 3) ? .drift : .breathe
    }

    private static func emotionalIntensity(phrase: String) -> Double {
        var value = 0.56
        if phrase.contains("!") { value += 0.18 }
        if containsAny(phrase, ["love", "fire", "never", "forever", "break", "alive"]) { value += 0.16 }
        if containsAny(phrase, ["soft", "slow", "quiet", "little", "still"]) { value -= 0.10 }
        return min(1, max(0.35, value))
    }

    private static func normalize(_ string: String) -> String {
        string.lowercased().components(separatedBy: .punctuationCharacters).joined(separator: " ")
    }

    private static func containsAny(_ text: String, _ tokens: [String]) -> Bool {
        tokens.contains(where: text.contains)
    }

    private static func stableHash(_ string: String) -> UInt64 {
        string.utf8.reduce(14_695_981_039_346_656_037) { ($0 ^ UInt64($1)) &* 1_099_511_628_211 }
    }
}

enum VisualTiming {
    /// A visual is a single accent inside a word, not a looping animation that
    /// survives until the next lyric. It enters, holds briefly, and fully exits.
    static func motifOpacity(progress: Double) -> Double {
        let progress = min(1, max(0, progress))
        if progress < 0.10 { return progress / 0.10 }
        if progress < 0.58 { return 1 }
        if progress < 0.80 { return 1 - ((progress - 0.58) / 0.22) }
        return 0
    }
}

enum VisualEvidence {
    static func appears(_ quote: String, in line: String) -> Bool {
        let cue = quote.trimmingCharacters(in: .whitespacesAndNewlines)
        return !cue.isEmpty && cue.count <= 36 &&
            line.range(of: cue, options: [.caseInsensitive, .diacriticInsensitive]) != nil
    }
}
