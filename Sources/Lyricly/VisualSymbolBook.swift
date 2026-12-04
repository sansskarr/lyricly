import SwiftUI
import AppKit

/// The curated bridge from what a lyric means to what the listener sees.
///
/// `VisualCueScore` decides *that* a word carries a subject (with phrase rules, idioms and
/// negation). This book decides *which* SF Symbol shows it, in one reviewed place:
/// one visual language (no emoji), filled variants where they exist, and nothing at all
/// when no symbol honestly reads as the word.
@MainActor enum VisualSymbolBook {
    /// Candidates per subject, best first. The first one this Mac can draw is used.
    /// An empty list withholds a symbol on purpose.
    private static let subjects: [VisualMotif: [String]] = [
        // Love and people
        .affection: ["heart.fill"], .devotion: ["heart.circle.fill", "heart.fill"], .longing: ["heart"], .desire: ["flame.fill"],
        .together: ["person.2.fill"], .reunion: ["person.2.fill"], .couple: ["person.2.fill"], .friend: ["person.2.fill"],
        .distance: ["arrow.left.and.right"], .stranger: ["person.fill.questionmark", "person.fill"], .crowd: ["person.3.fill"],
        .child: ["figure.child"], .mother: ["figure.and.child.holdinghands"], .father: ["figure.and.child.holdinghands"],
        .family: ["figure.2.and.child.holdinghands"], .goodbye: ["hand.wave.fill"], .hand: ["hand.raised.fill"],
        .touch: ["hand.tap.fill", "hand.point.up.left.fill"], .smile: ["face.smiling.inverse", "face.smiling"],
        .eye: ["eye.fill"], .voice: ["waveform"], .heartbeat: ["waveform.path.ecg"], .pulse: ["waveform.path.ecg"],
        .breath: ["wind"], .blood: ["drop.fill"], .tears: ["drop.fill"], .scar: ["bandage.fill"], .healing: ["bandage.fill"],
        .fingerprint: ["touchid"], .foot: ["shoeprints.fill"], .footprint: ["shoeprints.fill"], .pilgrim: ["figure.walk"],
        .dance: ["figure.dance"], .hero: ["shield.fill"], .soldier: ["shield.fill"], .guardian: ["shield.fill"],
        // Feeling
        .hope: ["sun.horizon.fill", "sunrise.fill"], .courage: ["shield.fill"], .resilience: ["shield.fill"],
        .surrender: ["flag.fill"], .patience: ["hourglass"], .anger: ["flame.fill"],
        .sadness: ["cloud.rain.fill"], .despair: ["cloud.rain.fill"], .confusion: ["questionmark"],
        .discovery: ["sparkle.magnifyingglass", "magnifyingglass"], .memory: ["clock.arrow.circlepath"],
        .dream: ["cloud.moon.fill", "moon.zzz.fill"], .sleep: ["moon.zzz.fill", "zzz"], .silence: ["speaker.slash.fill"],
        .freedom: ["bird.fill", "bird"], .peace: ["leaf.fill"], .chaos: ["tornado"], .ambition: ["arrow.up.right"],
        .gratitude: ["hands.and.sparkles.fill", "hands.clap.fill"], .celebration: ["party.popper.fill"], .infinity: ["infinity"],
        .fall: ["arrow.down"], .gravity: ["arrow.down"],
        // Feelings with no honest picture stay as type.
        .regret: [], .tension: [], .trust: [], .betrayal: [], .promise: [], .shame: [], .envy: [], .jealousy: [], .pride: [],
        .comfort: [], .forgiveness: [], .temptation: [], .obsession: [], .belonging: [], .blush: [], .face: [],
        .shoulder: [], .skin: [], .hair: [], .backbone: [], .bones: [], .fist: [],
        // Sky and weather
        .night: ["moon.stars.fill"], .crescent: ["moon.fill"], .light: ["sun.max.fill"], .midday: ["sun.max.fill"],
        .summer: ["sun.max.fill"], .sunrise: ["sunrise.fill"], .morning: ["sunrise.fill"], .tomorrow: ["sunrise.fill"],
        .sunset: ["sunset.fill"], .evening: ["sunset.fill"], .horizon: ["sun.horizon.fill"], .stars: ["star.fill"],
        .comet: ["star.fill"], .constellation: ["sparkles"], .stardust: ["sparkles"], .cosmos: ["sparkles"],
        .nebula: ["sparkles"], .aurora: ["sparkles"], .supernova: ["sparkles"], .zodiac: ["sparkles"], .spark: ["sparkles"],
        .eclipse: ["circle.lefthalf.filled"], .cloud: ["cloud.fill"], .rain: ["cloud.rain.fill"],
        .storm: ["cloud.bolt.rain.fill"], .lightning: ["bolt.fill"], .snow: ["snowflake"], .frost: ["snowflake"],
        .glacier: ["snowflake"], .midwinter: ["snowflake"], .wind: ["wind"], .mist: ["cloud.fog.fill"], .fog: ["cloud.fog.fill"],
        .hail: ["cloud.hail.fill"], .dew: ["drop.fill"], .rainbow: ["rainbow"], .smoke: ["smoke.fill"], .ash: ["smoke.fill"],
        .dust: ["smoke.fill"], .flame: ["flame.fill"], .ember: ["flame.fill"], .candle: ["flame.fill"],
        .lantern: ["lamp.table.fill"], .telescope: ["binoculars.fill"],
        // Land and water
        .ocean: ["water.waves"], .river: ["water.waves"], .waterfall: ["water.waves"], .lake: ["water.waves"],
        .pond: ["water.waves"], .oasis: ["water.waves"], .marsh: ["water.waves"], .beach: ["beach.umbrella.fill"],
        .coast: ["beach.umbrella.fill"], .island: ["beach.umbrella.fill"], .desert: ["sun.dust.fill"],
        .mountain: ["mountain.2.fill"], .cliff: ["mountain.2.fill"], .valley: ["mountain.2.fill"], .canyon: ["mountain.2.fill"],
        .cave: ["mountain.2.fill"], .volcano: ["mountain.2.fill"], .earth: ["globe.americas.fill"],
        .forest: ["tree.fill"], .roots: ["tree.fill"], .branch: ["leaf.fill"], .vine: ["leaf.fill"], .ivy: ["leaf.fill"],
        .moss: ["leaf.fill"], .fern: ["leaf.fill"], .seed: ["leaf.fill"], .autumn: ["leaf.fill"], .season: ["leaf.fill"],
        .meadow: ["leaf.fill"], .field: ["leaf.fill"], .prairie: ["leaf.fill"],
        // Flowers share one mark; the word itself carries which flower.
        .bloom: ["camera.macro"], .garden: ["camera.macro"], .petal: ["camera.macro"], .lily: ["camera.macro"],
        .lotus: ["camera.macro"], .daisy: ["camera.macro"], .tulip: ["camera.macro"], .sunflower: ["camera.macro"],
        .orchid: ["camera.macro"], .jasmine: ["camera.macro"], .lavender: ["camera.macro"], .spring: ["camera.macro"],
        // Creatures
        .flight: ["bird.fill", "bird"], .swan: ["bird.fill"], .eagle: ["bird.fill"], .owl: ["bird.fill"],
        .butterfly: ["butterfly.fill", "butterfly"], .fish: ["fish.fill"], .dolphin: ["fish.fill"], .whale: ["fish.fill"],
        .cat: ["cat.fill"], .dog: ["dog.fill"], .rabbit: ["hare.fill"], .wolf: ["pawprint.fill"], .lion: ["pawprint.fill"],
        .tiger: ["pawprint.fill"], .fox: ["pawprint.fill"], .deer: ["pawprint.fill"], .elephant: ["pawprint.fill"],
        .horse: ["pawprint.fill"],
        // Time
        .time: ["clock.fill"], .hourglass: ["hourglass"], .age: ["hourglass"], .yesterday: ["clock.arrow.circlepath"],
        .countdown: ["timer"], .deadline: ["timer"], .calendar: ["calendar"], .weekend: ["calendar"], .anniversary: ["gift.fill"],
        // Places and travel
        .home: ["house.fill"], .roof: ["house.fill"], .cabin: ["house.fill"], .city: ["building.2.fill"],
        .castle: ["building.columns.fill"], .palace: ["building.columns.fill"], .tower: ["building.columns.fill"],
        .temple: ["building.columns.fill"], .church: ["building.columns.fill"], .mosque: ["building.columns.fill"],
        .lighthouse: ["light.beacon.max.fill"], .door: ["door.left.hand.open"], .window: ["window.vertical.closed"],
        .stairs: ["stairs"], .journey: ["road.lanes"], .street: ["road.lanes"], .path: ["road.lanes"], .trail: ["road.lanes"],
        .crossroads: ["arrow.triangle.branch"], .compass: ["safari.fill"], .map: ["map.fill"], .plane: ["airplane"],
        .boat: ["sailboat.fill"], .harbor: ["sailboat.fill"], .dock: ["sailboat.fill"], .car: ["car.fill"],
        .train: ["tram.fill"], .railroad: ["tram.fill"], .bus: ["bus.fill"], .bicycle: ["bicycle"], .truck: ["truck.box.fill"],
        .suitcase: ["suitcase.fill"], .ticket: ["ticket.fill"], .wheel: ["steeringwheel"],
        // Things
        .key: ["key.fill"], .lock: ["lock.fill"], .locket: ["lock.fill"], .cage: ["lock.fill"], .chain: ["link"],
        .crown: ["crown.fill"], .diamond: ["diamond.fill"], .crystal: ["diamond.fill"], .money: ["banknote.fill"],
        .camera: ["camera.fill"], .book: ["book.fill"], .diary: ["book.closed.fill"], .letter: ["envelope.fill"],
        .scroll: ["scroll.fill"], .pen: ["pencil"], .ink: ["pencil"], .scissors: ["scissors"], .medal: ["medal.fill"],
        .ribbon: ["gift.fill"], .bow: ["gift.fill"], .mask: ["theatermasks.fill"],
        .balloon: ["balloon.fill"], .umbrella: ["umbrella.fill"], .drink: ["wineglass.fill"], .cup: ["cup.and.saucer.fill"],
        .teapot: ["cup.and.saucer.fill"], .plate: ["fork.knife"], .spoon: ["fork.knife"], .fork: ["fork.knife"],
        .bowl: ["fork.knife"], .chair: ["chair.fill"], .bed: ["bed.double.fill"],
        .pillow: ["bed.double.fill"], .blanket: ["bed.double.fill"], .couch: ["sofa.fill"], .lamp: ["lamp.table.fill"],
        .chandelier: ["chandelier.fill"],
        // Music
        .music: ["music.note"], .guitar: ["guitars.fill"], .piano: ["pianokeys"], .violin: ["music.note"], .cello: ["music.note"],
        .harp: ["music.note"], .trumpet: ["music.note"], .saxophone: ["music.note"], .flute: ["music.note"],
        .drum: ["music.quarternote.3", "music.note"], .microphone: ["mic.fill"], .headphones: ["headphones"],
        .speaker: ["hifispeaker.fill"], .radio: ["radio.fill"], .vinyl: ["record.circle.fill", "opticaldisc.fill"],
        .equalizer: ["slider.vertical.3"], .metronome: ["metronome.fill"], .concert: ["music.mic"],
        .connection: ["phone.fill"],
        // Subjects with no clear native mark stay as type.
        // Marks that exist but do not read as the word (a voicemail glyph for a cassette, a blob for a stamp).
        .shadow: [], .seal: [], .stamp: [], .table: [], .cassette: [],
        .mirror: [], .feather: [], .stone: [], .pearl: [], .fruit: [], .bridge: [], .anchor: [], .rope: [], .thread: [],
        .needle: [], .thorn: [], .cactus: [], .snake: [], .marble: [], .glass: [], .steel: [], .rust: [], .clay: [],
        .angel: [], .devil: [], .ghost: [], .statue: [], .wall: [], .fence: [], .balcony: [], .tunnel: [], .arch: [],
        .ruin: [], .courtyard: [], .submarine: [], .ring: [], .bracelet: [], .necklace: [], .knot: [], .curtain: [],
        .vase: [], .satellite: [], .solarSystem: [], .orbit: [], .blackHole: [], .rocket: [], .asteroid: [],
        .sandcastle: [], .ladder: ["ladder"], .motorcycle: ["motorcycle.fill", "motorcycle"]
    ]

    /// The exact sung word narrows a broad subject. "Alone" is one figure, not a measurement.
    private static let words: [String: [String]] = [
        "alone": ["person.fill"], "lonely": ["person.fill"], "solitude": ["person.fill"], "akela": ["person.fill"],
        "tanha": ["person.fill"], "अकेला": ["person.fill"], "तन्हा": ["person.fill"],
        "moon": ["moon.fill"], "moonlight": ["moon.fill"], "chaand": ["moon.fill"], "chand": ["moon.fill"], "चाँद": ["moon.fill"], "चांद": ["moon.fill"],
        "midnight": ["moon.stars.fill"], "star": ["star.fill"], "stars": ["star.fill"],
        "heaven": ["sparkles"], "heavens": ["sparkles"], "galaxy": ["sparkles"], "universe": ["sparkles"],
        "kiss": ["mouth.fill"], "kisses": ["mouth.fill"], "lips": ["mouth.fill"], "mouth": ["mouth.fill"],
        "whisper": ["waveform"], "whispers": ["waveform"],
        "message": ["message.fill"], "messages": ["message.fill"], "internet": ["network"], "online": ["network"],
        "signal": ["antenna.radiowaves.left.and.right"], "insta": ["camera.fill"],
        "water": ["drop.fill"], "paani": ["drop.fill"], "pani": ["drop.fill"], "पानी": ["drop.fill"],
        "waves": ["water.waves"], "tide": ["water.waves"],
        "tree": ["tree.fill"], "trees": ["tree.fill"], "leaf": ["leaf.fill"], "leaves": ["leaf.fill"],
        "ice": ["snowflake"], "frozen": ["snowflake"], "winter": ["snowflake"],
        "thunder": ["cloud.bolt.fill"], "electric": ["bolt.fill"], "electricity": ["bolt.fill"],
        "king": ["crown.fill"], "queen": ["crown.fill"], "world": ["globe.americas.fill"],
        "coffee": ["cup.and.saucer.fill"], "tea": ["cup.and.saucer.fill"], "chai": ["cup.and.saucer.fill"],
        "photo": ["photo.fill"], "photos": ["photo.fill"], "picture": ["photo.fill"], "pictures": ["photo.fill"],
        "photograph": ["photo.fill"], "photographs": ["photo.fill"],
        "laugh": ["face.smiling.inverse"], "laughter": ["face.smiling.inverse"],
        // Light that is not the sun: a lamp, a glow, a shine.
        "light": ["light.max", "sparkle"], "lights": ["light.max", "sparkle"], "shine": ["light.max", "sparkle"],
        "shining": ["light.max", "sparkle"], "roshni": ["light.max", "sparkle"], "रोशनी": ["light.max", "sparkle"],
        "उजाला": ["light.max", "sparkle"], "चमक": ["light.max", "sparkle"],
        "dark": ["moon.fill"], "darkness": ["moon.fill"], "andhera": ["moon.fill"], "अंधेरा": ["moon.fill"],
        "tonight": ["moon.stars.fill"],
        "run": ["figure.run"], "running": ["figure.run"], "ran": ["figure.run"], "runaway": ["figure.run"],
        "sky": ["cloud.fill"], "skies": ["cloud.fill"],
        "sing": ["music.mic", "music.note"], "sings": ["music.mic", "music.note"], "singing": ["music.mic", "music.note"],
        "sang": ["music.mic", "music.note"], "sung": ["music.mic", "music.note"]
    ]

    /// Romanised Hindi shares spellings with English. In a Hinglish line "sun" means "listen", not the star.
    private static let hinglishMarkers: Set<String> = ["ki", "ka", "ke", "hai", "hain", "tere", "teri", "tera", "mera", "meri", "mere",
        "tu", "tum", "zara", "se", "ko", "nahi", "nahin", "kya", "bhi", "dil", "le", "na", "ho", "main", "hum", "aur", "pyaar", "pyar"]
    private static let hinglishCollisions: Set<String> = ["sun", "main", "do", "to", "par", "bat", "din"]

    /// Words that end one thought and begin another; negation does not reach across them.
    private static let clauseBreaks: Set<String> = ["and", "but", "when", "while", "because", "so", "then", "till", "until", "if", "aur", "par", "और", "पर"]
    private static let negators: Set<String> = ["no", "not", "never", "don't", "dont", "doesn't", "didn't", "can't", "cant", "cannot",
        "won't", "wont", "ain't", "without", "nahi", "nahin", "na", "नहीं", "मत", "ना"]

    /// Is this word inside a negation? Looks back as far as five words, stopping at a new clause.
    static func isNegated(_ tokens: [String], at index: Int) -> Bool {
        var cursor = index - 1
        var steps = 0
        while cursor >= 0, steps < 5 {
            if clauseBreaks.contains(tokens[cursor]) { return false }
            if negators.contains(tokens[cursor]) { return true }
            cursor -= 1; steps += 1
        }
        return index + 1 < tokens.count && ["नहीं", "मत", "nahi", "nahin"].contains(tokens[index + 1])
    }

    /// A phrase cue is anchored where the phrase starts ("not afraid", "another chance", "fall in love").
    /// The symbol reads best beside the word that carries the meaning, usually the last content word.
    static func displayIndex(for cue: VisualCue, tokens: [String]) -> Int {
        let word = tokens[cue.anchor]
        guard VisualCueScore.aliasOwners[word]?.contains(cue.motif) != true else { return cue.anchor }
        let quiet: Set<String> = ["me", "you", "my", "your", "our", "us", "a", "an", "the", "to", "for", "of", "on", "in", "it", "is", "by", "i", "we", "up", "down", "away"]
        var best = cue.anchor
        for index in (cue.anchor + 1)..<min(tokens.count, cue.anchor + 3) where !quiet.contains(tokens[index]) { best = index }
        return best
    }

    /// How much a symbol deserves one of the few places in a line. Hearts first; bare arrows last.
    private static func weight(_ symbol: String) -> Int {
        if symbol.hasPrefix("heart") { return 10 }
        if symbol.hasPrefix("arrow") || symbol == "questionmark" { return 2 }
        if symbol.hasPrefix("person") || symbol == "infinity" { return 4 }
        return 6
    }

    static func available(_ candidates: [String]) -> String? {
        candidates.first { VisualWordArt.nativeImage($0) != nil }
    }

    /// The symbol for one cue, or nil when the honest answer is to leave the word as type.
    static func symbol(for cue: VisualCue, words tokens: [String]) -> String? {
        guard !cue.motif.isSignature, tokens.indices.contains(cue.anchor) else { return nil }
        let normalized = tokens.map(VisualCueScore.normalize)
        let word = normalized[cue.anchor]
        // "No more tears left to cry" must not show a tear. A phrase that itself begins with the
        // negation ("not afraid", "no fear") is the meaning, not a negated one.
        if !negators.contains(word), isNegated(normalized, at: cue.anchor) { return nil }
        // In a Hinglish line, an English-looking word is usually not the English word.
        if hinglishCollisions.contains(word), normalized.filter({ hinglishMarkers.contains($0) }).count >= 2 { return nil }
        let after = Array(normalized[min(normalized.count, cue.anchor + 1)..<min(normalized.count, cue.anchor + 4)])
        // "Falling in love", "falling for you", "falling apart" are not about falling.
        if cue.motif == .fall, let next = after.first, ["in", "for", "apart", "asleep", "behind", "into"].contains(next) { return nil }
        // "Calling out my name" is a voice, not a telephone.
        if cue.motif == .connection, ["call", "calls", "calling", "called"].contains(word),
           after.first == "out" || after.prefix(2).contains("name") { return available(["waveform"]) }
        // A broken heart is its own mark; anything else that is merely "broken" stays as type.
        let nearHeart = normalized[max(0, cue.anchor - 2)..<min(normalized.count, cue.anchor + 3)]
            .contains { ["heart", "hearts", "dil", "दिल"].contains($0) }
        if cue.motif == .fracture { return nearHeart ? available(["heart.slash.fill"]) : nil }
        if cue.broken && cue.motif == .affection { return available(["heart.slash.fill"]) }
        if let exact = Self.words[word], let name = available(exact) { return name }
        if let listed = subjects[cue.motif] { return available(listed) }
        // Anything not yet reviewed falls back to the earlier table, filled where a filled form exists.
        if case .symbol(let name)? = VisualWordArt.mark(for: cue, words: tokens) {
            return available([name.hasSuffix(".fill") ? name : name + ".fill", name])
        }
        return nil
    }

    /// Symbols for a line. Restraint is part of the design: a few per line, never on neighbouring words,
    /// never the same mark twice, and the strongest meanings first.
    static func symbols(in tokens: [String], semanticTags: String = "", limit: Int? = nil) -> [Int: String] {
        guard !tokens.isEmpty else { return [:] }
        // Asked for every frame by the styles that show symbols; the answer for a line never changes.
        let key = Asked(tokens: tokens, tags: semanticTags, limit: limit ?? -1)
        if let kept = chosen[key] { return kept }
        let result = choose(in: tokens, semanticTags: semanticTags, limit: limit)
        if chosen.count > 64 { chosen.removeAll(keepingCapacity: true) }
        chosen[key] = result
        return result
    }

    private struct Asked: Hashable { let tokens: [String]; let tags: String; let limit: Int }
    private static var chosen: [Asked: [Int: String]] = [:]

    private static func choose(in tokens: [String], semanticTags: String, limit: Int?) -> [Int: String] {
        let normalized = tokens.map(VisualCueScore.normalize)
        let most = limit ?? (tokens.count > 9 ? 3 : 2)
        var candidates: [(index: Int, symbol: String)] = []
        for cue in VisualCueScore.cues(words: tokens, range: tokens.indices, semanticTags: semanticTags) {
            guard let name = symbol(for: cue, words: tokens) else { continue }
            candidates.append((displayIndex(for: cue, tokens: normalized), name))
        }
        var result: [Int: String] = [:]
        for candidate in candidates.sorted(by: { weight($0.symbol) == weight($1.symbol) ? $0.index < $1.index : weight($0.symbol) > weight($1.symbol) }) {
            guard result.count < most, result[candidate.index] == nil,
                  !result.keys.contains(where: { abs($0 - candidate.index) < 2 }),
                  !result.values.contains(candidate.symbol) else { continue }
            result[candidate.index] = candidate.symbol
        }
        return result
    }
}

/// How a symbol performs its meaning. A heart beats, a sun rises, a flame flickers.
/// Every gesture is a pure function of the song clock and settles to rest.
enum SymbolGesture: String, CaseIterable {
    case beat, rise, flicker, spin, sway, twinkle, drip, wave, fly, ring, nod

    struct Pose: Equatable { var dx = 0.0, dy = 0.0, scale = 1.0, degrees = 0.0, opacity = 1.0 }

    static func gesture(for symbol: String) -> SymbolGesture {
        let name = symbol.replacingOccurrences(of: ".fill", with: "")
        func has(_ parts: String...) -> Bool { parts.contains { name.contains($0) } }
        if has("heart", "waveform.path.ecg") { return .beat }
        if has("sunrise", "sun.horizon", "sun.max", "balloon", "arrow.up") { return .rise }
        if has("flame", "bolt", "lamp", "light.beacon", "smoke") { return .flicker }
        if has("clock", "hourglass", "timer", "globe", "record.circle", "opticaldisc", "steeringwheel", "safari", "tornado") { return .spin }
        if has("leaf", "tree", "camera.macro", "sailboat", "wind", "umbrella", "figure.dance", "water.waves") { return .sway }
        if has("star", "sparkle", "moon", "diamond", "crown", "snowflake", "party.popper") { return .twinkle }
        if has("drop", "cloud.rain", "cloud.bolt", "cloud.hail", "arrow.down", "sunset") { return .drip }
        if has("hand", "flag", "figure.walk") { return .wave }
        if has("bird", "airplane", "butterfly", "paperplane") { return .fly }
        if has("music", "guitars", "pianokeys", "mic", "speaker", "radio", "phone", "message", "waveform", "headphones", "metronome") { return .ring }
        return .nod
    }

    /// `since` is seconds since the word began (negative before). `ambient` keeps a faint life afterwards.
    func pose(since: Double, ambient: Double, still: Bool) -> Pose {
        guard !still, since.isFinite, since >= 0 else { return Pose() }
        // One clear performance in the first second, then a much quieter idle.
        let strike = exp(-since * 2.4)
        let idle = 0.28
        switch self {
        case .beat:
            let phase = (since * 1.25).truncatingRemainder(dividingBy: 1)
            let thump = exp(-pow((phase - 0.08) / 0.07, 2)) + 0.6 * exp(-pow((phase - 0.30) / 0.08, 2))
            return Pose(scale: 1 + thump * (0.05 + 0.13 * strike))
        case .rise:
            return Pose(dy: 9 * strike - 1.5 * sin(ambient * 0.9) * idle, scale: 1 - 0.10 * strike)
        case .flicker:
            let jitter = sin(since * 31) * sin(since * 17.3)
            return Pose(scale: 1 + 0.05 * jitter * (idle + strike), degrees: 3 * jitter * (idle + strike), opacity: 1 - 0.22 * max(0, -jitter) * (idle + strike))
        case .spin:
            return Pose(degrees: -200 * strike * strike + sin(ambient * 0.8) * 4 * idle)
        case .sway:
            return Pose(dx: sin(since * 3.2) * 2.5 * (idle + strike), degrees: sin(since * 3.2) * 9 * (idle + strike))
        case .twinkle:
            let glint = 0.5 + 0.5 * sin(since * 6.5)
            return Pose(scale: 1 + 0.14 * strike * glint + 0.03 * glint * idle, degrees: 14 * strike)
        case .drip:
            return Pose(dy: -8 * strike + 1.5 * sin(ambient * 1.4) * idle, scale: 1 + 0.06 * strike)
        case .wave:
            return Pose(degrees: sin(since * 9) * 16 * strike)
        case .fly:
            return Pose(dx: -10 * strike, dy: 7 * strike - 2 * sin(ambient * 1.6) * idle, degrees: -9 * strike)
        case .ring:
            return Pose(scale: 1 + 0.07 * strike * abs(sin(since * 14)), degrees: sin(since * 14) * 7 * strike)
        case .nod:
            return Pose(scale: 1 + 0.11 * sin(.pi * min(1, since / 0.4)) * (since < 0.4 ? 1 : 0))
        }
    }
}
