import Foundation
import os

enum VisualLibraryFamily: String, CaseIterable, Identifiable {
    case relationships = "Feelings & relationships"
    case nature = "Nature & sky"
    case human = "Human moments"
    case places = "Places & journeys"
    case objects = "Objects & keepsakes"
    case music = "Music & celebration"
    case signatures = "Lyric signatures"
    var id: String { rawValue }
}

extension VisualMotif {
    var family: VisualLibraryFamily {
        switch self {
        case .affection, .fracture, .memory, .together, .distance, .freedom, .hope, .tension, .silence, .infinity,
             .longing, .devotion, .trust, .betrayal, .healing, .courage, .surrender, .desire, .regret, .patience,
             .promise, .gratitude, .anger, .sadness, .confusion, .discovery: .relationships
        case .flight, .rain, .ocean, .night, .light, .flame, .bloom, .mountain, .forest, .earth, .stars,
             .snow, .wind, .lightning, .butterfly, .feather, .storm, .river, .smoke, .shadow, .fall,
             .sunrise, .sunset, .desert, .island, .garden, .seed, .roots, .rainbow, .eclipse, .comet,
             .cloud, .horizon, .stone, .pearl, .fruit, .wolf: .nature
        case .eye, .hand, .smile, .voice, .sleep, .tears, .dream, .touch: .human
        case .journey, .home, .city, .door, .compass, .plane, .boat, .car, .train, .window, .bridge, .stairs, .ladder: .places
        case .time, .connection, .crown, .diamond, .money, .key, .chain, .camera, .book, .letter, .mirror,
             .cage, .anchor, .rope, .thread, .needle, .mask, .candle, .lantern, .balloon, .umbrella, .hourglass: .objects
        case .music, .dance, .drink, .celebration, .guitar, .vinyl: .music
        case .signatureAperture, .signatureRosette, .signatureBraid, .signatureFold, .signaturePrism,
             .signatureRipple, .signatureSpiral, .signatureLattice, .signatureBalance, .signatureRibbon,
             .signatureOrbitals, .signatureMonolith, .signatureFacets, .signaturePendulum, .signatureFan,
             .signatureHelix: .signatures
        default: VisualExpandedCatalog.entries[self]!.family
        }
    }

    var isSignature: Bool { family == .signatures }
    var title: String {
        let name = isSignature ? String(rawValue.dropFirst(9)) : rawValue
        return name.replacingOccurrences(of: "([a-z])([A-Z])", with: "$1 $2", options: .regularExpression).capitalized
    }

    /// Explicit whole-token vocabulary; formal signatures have no claimed meaning.
    var libraryAliases: String {
        switch self {
        case .longing: "longing yearn yearning crave craving tadap tadapna तड़प तड़प तड़पना"
        case .devotion: "devotion devoted faithful loyalty loyal wafa वफ़ा वफा वफ़ादार"
        case .trust: "trust trusted trusting belief believe believing bharosa yakeen भरोसा यकीन विश्वास"
        case .betrayal: "betrayal betrayed betraying deceive deceived dhokha धोखा बेवफ़ा बेवफा"
        case .healing: "heal heals healed healing recover recovery marham मरहम भरना"
        case .courage: "courage courageous brave bravery fearless himmat हिम्मत साहस"
        case .surrender: "surrender surrendered surrendering samarpan समर्पण"
        case .desire: "desire desires desired passion passionate lust chaahat chahat चाहत इच्छा"
        case .regret: "regret regrets regretting remorse sorry pachtava पछतावा अफ़सोस अफसोस"
        case .patience: "patience patient wait waiting await intezaar intazaar sabr इंतज़ार इंतजार सब्र"
        case .promise: "promise promises promised vow vows vaada wada वादा कसम"
        case .gratitude: "gratitude grateful thankful thanks shukriya शुक्रिया आभार"
        case .anger: "anger angry rage raging fury furious gussa गुस्सा क्रोध"
        case .sadness: "sad sadness sorrow grief grieving udaas उदास उदासी ग़म गम"
        case .confusion: "confusion confused uncertain uncertainty uljhan उलझन"
        case .discovery: "discover discovered discovery finding khoj खोजें खोजा"
        case .sunrise: "sunrise dawn daybreak savera सवेरा भोर"
        case .sunset: "sunset dusk twilight sandhya संध्या ढलना"
        case .desert: "desert deserts dunes dune sand sands registan रेगिस्तान रेत"
        case .island: "island islands isle isles dweep द्वीप"
        case .garden: "garden gardens orchard orchards bagicha बगीचा बाग़ बाग"
        case .seed: "seed seeds sprout sprouts beej बीज अंकुर"
        case .roots: "root roots rooted जड़ जड़ जड़ें जड़ें"
        case .rainbow: "rainbow rainbows indradhanush इंद्रधनुष"
        case .eclipse: "eclipse eclipses eclipsed grahan ग्रहण"
        case .comet: "comet comets meteor meteors धूमकेतु उल्का"
        case .cloud: "cloud clouds cloudy baadal badal बादल बादलों sky skies aasman aasmaan आसमान"
        case .horizon: "horizon horizons kshitij क्षितिज"
        case .stone: "stone stones pebble pebbles rock rocks patthar पत्थर"
        case .pearl: "pearl pearls moti मोती"
        case .fruit: "fruit fruits apple apples cherry cherries phal फल"
        case .wolf: "wolf wolves bhediya भेड़िया"
        case .bridge: "bridge bridges pul पुल"
        case .stairs: "stairs staircase stairway staircases सीढ़ियाँ सीढ़ी सीढियां"
        case .ladder: "ladder ladders निसैनी"
        case .cage: "cage cages caged pinjra पिंजरा पिंजरे"
        case .anchor: "anchor anchors anchored लंगर"
        case .rope: "rope ropes rassi रस्सी"
        case .thread: "thread threads dhaga धागा धागे"
        case .needle: "needle needles sui सुई"
        case .mask: "mask masks masked mukhauta मुखौटा नक़ाब नकाब"
        case .candle: "candle candles mombatti मोमबत्ती"
        case .lantern: "lantern lanterns दीपक लालटेन"
        case .balloon: "balloon balloons gubbara गुब्बारा गुब्बारे"
        case .umbrella: "umbrella umbrellas chhatri छतरी छाता"
        case .guitar: "guitar guitars गिटार"
        case .vinyl: "vinyl turntable turntables gramophone रिकॉर्ड"
        case .hourglass: "hourglass hourglasses sandglass रेतघड़ी"
        default: ""
        }
    }
}

/// Exact objects share the semantic score, while keeping their own native artwork.
/// This internal registry is bundled; no customer-facing asset browser is needed.
enum VisualLiteralLexicon {
    struct Entry {
        let motif: VisualMotif
        let words: String
        let symbol: String?
        let emoji: String?
        init(_ motif:VisualMotif,_ words:String,symbol:String?=nil,emoji:String?=nil) {
            self.motif=motif; self.words=words; self.symbol=symbol; self.emoji=emoji
        }
    }
    static let entries:[Entry] = [
        .init(.fruit,"banana bananas केला केले",emoji:"🍌"),
        .init(.fruit,"mango mangoes आम",emoji:"🥭"),
        .init(.fruit,"oranges संतरा संतरे",emoji:"🍊"),
        .init(.fruit,"lemon lemons नींबू",emoji:"🍋"),
        .init(.fruit,"peach peaches",emoji:"🍑"),
        .init(.fruit,"pear pears नाशपाती",emoji:"🍐"),
        .init(.fruit,"grape grapes अंगूर",emoji:"🍇"),
        .init(.fruit,"strawberry strawberries",emoji:"🍓"),
        .init(.fruit,"watermelon watermelons तरबूज",emoji:"🍉"),
        .init(.fruit,"pineapple pineapples अनानास",emoji:"🍍"),
        .init(.fruit,"coconut coconuts नारियल",emoji:"🥥"),
        .init(.fruit,"cherry cherries",emoji:"🍒"),
        .init(.fruit,"apple apples",emoji:"🍎"),
        .init(.cup,"coffee coffees espresso latte cappuccino कॉफी",emoji:"☕"),
        .init(.cup,"tea chai चाय",emoji:"🍵"),
        .init(.drink,"beer beers बीयर",emoji:"🍺"),
        .init(.drink,"cocktail cocktails martini",emoji:"🍸"),
        .init(.drink,"whiskey whisky bourbon",emoji:"🥃"),
        .init(.drink,"wine wines वाइन",symbol:"wineglass"),
        .init(.drink,"champagne",emoji:"🍾"),
        .init(.drink,"juice juices जूस",emoji:"🧃"),
        .init(.drink,"milk दूध doodh",emoji:"🥛"),
        .init(.celebration,"cake cakes birthday birthdays जन्मदिन",emoji:"🎂"),
        .init(.celebration,"fireworks आतिशबाज़ी आतिशबाजी",emoji:"🎆"),
        .init(.celebration,"confetti",emoji:"🎊"),
        .init(.celebration,"gift gifts तोहफ़ा तोहफा",symbol:"gift"),
        .init(.affection,"kiss kisses kissing चुंबन",emoji:"💋"),
        .init(.together,"hug hugs hugging embrace",emoji:"🫂"),
        .init(.stars,"galaxy galaxies universe",emoji:"🌌"),
        .init(.earth,"planet planets",emoji:"🪐"),
        .init(.snow,"ice icy बर्फ",emoji:"🧊"),
        .init(.ocean,"wave waves लहर leher",emoji:"🌊"),
        .init(.flight,"wing wings",emoji:"🪽"),
        .init(.flight,"dove doves कबूतर",emoji:"🕊️"),
        .init(.flight,"parrot parrots तोता",emoji:"🦜"),
        .init(.flight,"peacock peacocks मोर",emoji:"🦚"),
        .init(.flight,"duck ducks बतख",emoji:"🦆"),
        .init(.flight,"penguin penguins",emoji:"🐧"),
        .init(.forest,"palms",emoji:"🌴"),
        .init(.forest,"pines evergreen evergreens",emoji:"🌲"),
        .init(.bloom,"hibiscus",emoji:"🌺"),
        .init(.bloom,"bouquet bouquets गुलदस्ता",emoji:"💐"),
        .init(.smile,"laugh laughs laughing laughter हँसी हंसी",emoji:"😄"),
        .init(.hand,"finger fingers उंगली उंगलियाँ",emoji:"☝️"),
        .init(.connection,"text texts texting संदेश",symbol:"message"),
        .init(.connection,"wifi wi-fi wireless",symbol:"wifi"),
        .init(.connection,"email emails ईमेल",symbol:"envelope"),
        .init(.camera,"photograph photographs photo photos तस्वीर तस्वीरें",symbol:"photo"),
        .init(.camera,"selfie selfies",emoji:"🤳"),
        .init(.music,"notes tune tunes धुन",symbol:"music.note"),
        .init(.music,"sheetmusic",symbol:"music.note.list"),
        .init(.car,"taxi taxis cab cabs टैक्सी",emoji:"🚕"),
        .init(.car,"racing racecar",emoji:"🏎️"),
        .init(.boat,"canoe canoes kayak kayaks",emoji:"🛶"),
        .init(.boat,"ship ships",emoji:"🚢"),
        .init(.train,"locomotive locomotives",emoji:"🚂"),
        .init(.train,"metro subway",emoji:"🚇"),
        .init(.book,"books किताब किताबें",symbol:"books.vertical"),
        .init(.letter,"postcard postcards खत ख़त",emoji:"💌"),
        .init(.money,"coins coin सिक्का सिक्के",emoji:"🪙"),
        .init(.money,"dollar dollars रुपये रुपया rupee rupees",symbol:"banknote"),
        .init(.night,"चाँद चांद chaand chand moon moonlight",symbol:"moon"),
        .init(.light,"sun सूरज suraj sunlight sunshine",symbol:"sun.max"),
        .init(.bloom,"rose roses गुलाब gulab",emoji:"🌹"),
        .init(.rain,"drizzle drizzling बूंदाबांदी",symbol:"cloud.drizzle")
    ]
}

/// The meaning score stays conservative. The performance score supplies a
/// finite, authored form in its unclaimed spaces, without inventing a translation.
enum VisualPerformanceScore {
    static let signatures = VisualMotif.allCases.filter(\.isSignature)
    private struct Key: Hashable {
        let words: [String]
        let lower: Int
        let upper: Int
        let tags: String
    }
    private static let cache = OSAllocatedUnfairLock(initialState: [Key: [VisualCue]]())

    static func cues(words: [String], range: Range<Int>, semanticTags: String = "") -> [VisualCue] {
        guard !range.isEmpty, range.lowerBound >= 0, range.upperBound <= words.count,
              words.count <= 256, semanticTags.utf8.count < 4096,
              words.reduce(0, { $0 + $1.utf8.count }) <= 16_000,
              words[range].contains(where: { !$0.trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters).union(.symbols)).isEmpty }) else { return [] }
        let key = Key(words: words, lower: range.lowerBound, upper: range.upperBound, tags: semanticTags)
        if let hit = cache.withLock({ $0[key] }) { return hit }
        let meaning = VisualCueScore.cues(words: words, range: range, semanticTags: semanticTags)
        var result = meaning
        var cursor = range.lowerBound
        let seed = words.joined(separator: " ").utf8.reduce(UInt64(14_695_981_039_346_656_037)) { ($0 ^ UInt64($1)) &* 1_099_511_628_211 }
        func fill(until upper: Int) {
            while cursor < upper {
                let finish = min(upper, cursor + 4)
                let ordinal = cursor / 4
                let index = Int((seed % UInt64(signatures.count) + UInt64(ordinal * 5)) % UInt64(signatures.count))
                let end = min(Double(finish) - 0.06, Double(cursor) + 2.25)
                result.append(VisualCue(motif: signatures[index], anchor: cursor, end: end, broken: false,
                                        variation: seed &+ UInt64(cursor)))
                cursor = finish
            }
        }
        for cue in meaning {
            fill(until: cue.anchor)
            cursor = max(cursor, Int(ceil(cue.end)))
        }
        fill(until: range.upperBound)
        result.sort { $0.anchor < $1.anchor }
        let score = result
        cache.withLock {
            if $0.count >= 96 { $0.removeAll(keepingCapacity: true) }
            $0[key] = score
        }
        return score
    }
}
