import SwiftUI
import AppKit
import os

private extension Color {
    func visualMix(with other: Color, by amount: Double) -> Color {
        Color(nsColor: NSColor(self).blended(withFraction: amount, of: NSColor(other)) ?? NSColor(self))
    }
}

/// An art-directed vocabulary. Aliases share geometry and choreography rather
/// than requiring an image per word. Formal signatures accompany unclassified lyrics.
enum VisualMotif: String, CaseIterable, Codable {
    case affection, flight, journey, time, rain, ocean, night, light
    case flame, bloom, connection, home, eye, music, fracture, memory
    case together, distance, freedom, hope, tension, silence
    case city, mountain, forest, earth, stars, snow, wind, lightning
    case butterfly, feather, hand, smile, voice, sleep, crown, diamond
    case money, key, door, chain, compass, plane, boat, car, train
    case camera, book, letter, drink, celebration, mirror, infinity
    case tears, dream, dance, storm, river, smoke
    case shadow, fall, touch, window
    case longing, devotion, trust, betrayal, healing, courage, surrender, desire, regret, patience, promise, gratitude, anger, sadness, confusion, discovery
    case sunrise, sunset, desert, island, garden, seed, roots, rainbow, eclipse, comet, cloud, horizon, stone, pearl, fruit, wolf
    case bridge, stairs, ladder, cage, anchor, rope, thread, needle, mask, candle, lantern, balloon, umbrella, guitar, vinyl, hourglass
    case signatureAperture, signatureRosette, signatureBraid, signatureFold, signaturePrism, signatureRipple, signatureSpiral, signatureLattice, signatureBalance, signatureRibbon, signatureOrbitals, signatureMonolith, signatureFacets, signaturePendulum, signatureFan, signatureHelix
    case cosmos, nebula, constellation, aurora, stardust, supernova, satellite, telescope
    case solarSystem, crescent, orbit, blackHole, gravity, rocket, asteroid, zodiac
    case beach, coast, cliff, valley, canyon, cave, meadow, field
    case waterfall, lake, pond, volcano, glacier, prairie, oasis, marsh
    case lily, lotus, daisy, tulip, sunflower, orchid, jasmine, lavender
    case vine, ivy, thorn, petal, branch, moss, fern, cactus
    case lion, tiger, fox, deer, rabbit, horse, elephant, cat
    case dog, snake, fish, dolphin, whale, swan, eagle, owl
    case sandcastle, frost, hail, mist, fog, dew, spark, ember
    case ash, dust, crystal, marble, glass, steel, rust, clay
    case morning, evening, midday, midwinter, spring, summer, autumn, season
    case calendar, weekend, tomorrow, yesterday, anniversary, deadline, countdown, age
    case face, shoulder, foot, footprint, skin, blood, breath, heartbeat
    case pulse, blush, hair, backbone, bones, scar, fingerprint, fist
    case child, mother, father, family, friend, stranger, hero, soldier
    case angel, devil, ghost, statue, couple, crowd, pilgrim, guardian
    case castle, tower, roof, wall, fence, balcony, tunnel, arch
    case temple, church, mosque, palace, cabin, lighthouse, ruin, courtyard
    case street, path, crossroads, railroad, bus, bicycle, motorcycle, truck
    case submarine, harbor, dock, suitcase, map, ticket, wheel, trail
    case lock, locket, ring, bracelet, necklace, ribbon, bow, knot
    case scissors, pen, ink, scroll, diary, stamp, seal, medal
    case chair, table, bed, pillow, blanket, curtain, couch, lamp
    case chandelier, cup, teapot, plate, spoon, fork, bowl, vase
    case piano, violin, cello, trumpet, saxophone, drum, flute, harp
    case microphone, headphones, speaker, radio, cassette, equalizer, metronome, concert
    case resilience, ambition, pride, shame, envy, jealousy, peace, chaos
    case despair, comfort, forgiveness, temptation, obsession, belonging, goodbye, reunion
    case signatureCrescentWeave, signatureEclipseGate, signatureFoldedHalo, signatureLoopKnot, signatureLanternFold, signatureRosetteCrown, signatureSplitDisc, signatureOffsetArches
    case signatureWovenBands, signatureCantilever, signatureCrownFold, signatureTessellation, signatureCutPaper, signatureBloomFan, signatureStoneStack, signatureSailFold
    case signatureMobius, signatureDoubleSpiral, signatureLensStack, signatureOrigami, signatureOrbitalGate, signatureRippleVessel, signaturePetalWheel, signatureRibbonSpool
    case signaturePrismStack, signatureDiamondWeave, signatureSineSculpture, signatureArchedFold, signatureNestedVessels, signatureSunburstFold, signatureAngularWave, signatureThreadOrbit

    /// Optical, rather than geometric, size. Open silhouettes need a little
    /// more presence than solid badges, while the densest pieces need air.
    var opticalScale: CGFloat {
        switch self {
        case .hope, .mountain, .infinity, .voice, .wind, .lightning, .stars, .smoke:
            1.09
        case .car, .key, .feather, .plane, .boat, .flight:
            1.045
        case .time, .journey, .bloom, .smile, .compass, .tension, .storm, .window, .touch, .signatureFan:
            0.94
        case .river:
            0.88
        case .signatureBloomFan:
            0.90
        default:
            1
        }
    }

    var aliases: String {
        switch self {
        case .affection: "heart hearts love loved loving lover kiss kisses dil pyaar pyar mohabbat ishq दिल प्यार मोहब्बत इश्क़"
        case .flight: "fly flies flying flew bird birds wing wings soar soaring udna parinda parindey उड़ उड़ना पंछी परिंदा"
        case .journey: "road roads highway highways drive driving journey travel safar raasta rasta raste सफर सफ़र रास्ता रास्ते सड़क run running ran runaway"
        case .time: "time clock clocks hour hours minute minutes waqt samay pal वक़्त वक्त समय पल"
        case .rain: "rain rains raining baarish barish बारिश बरसात"
        case .ocean: "ocean oceans sea seas water waves tide paani pani samandar leher पानी समंदर समुद्र लहर"
        case .night: "moon moonlight night nights midnight chaand chand raat चाँद चांद रात चांदनी tonight dark darkness andhera अंधेरा"
        case .light: "light lights sun sunlight sunshine daylight shine shining roshni suraj उजाला रोशनी सूरज चमक"
        case .flame: "fire fires flame flames burning burn burned aag jalna आग जलना जलती"
        case .bloom: "flower flowers bloom blooming blossom rose roses gulab phool फूल गुलाब खिलना"
        case .connection: "phone telephone calling internet online insta message messages signal connection call कॉल फ़ोन फोन"
        case .home: "home house doorway ghar घर"
        case .eye: "eyes eye gaze staring nazar aankhon aankhein aankhen नज़र नजर आँखें आँखों आंखें"
        case .music: "music melody rhythm song songs gaana geet गाना गीत धुन sing sings singing sang sung"
        case .fracture: "broken shattered shatter breaking टूट टूटे टूटा बिखर टूटना toot toota bikhar"
        case .memory: "memory memories remember remembered yaad yaadein याद यादें"
        case .together: "together embrace hugging hug saath साथ मिलना"
        case .distance: "distance apart separated separating lonely alone solitude doori tanha akela दूरी तन्हा अकेला जुदा जुदाई"
        case .freedom: "free freed freeing freedom liberated release released azaad azad आज़ाद आजाद आज़ादी मुक्ति"
        case .hope: "hope hopes hopeful hoping umeed ummeed उम्मीद आशा"
        case .tension: "fear afraid anxiety anxious worry worried darr dar डर घबराहट"
        case .silence: "silence silent quiet hush khamosh khamoshi ख़ामोश खामोश ख़ामोशी खामोशी चुप"
        case .city: "city cities town towns skyline sheher shahar शहर"
        case .mountain: "mountain mountains hill hills pahaad pahad पहाड़ पर्वत"
        case .forest: "forest forests tree trees leaf leaves woods jungle जंगल पेड़ पत्ते"
        case .earth: "world earth planet duniya धरती दुनिया"
        case .stars: "star stars heaven heavens galaxy universe sitara sitaare सितारा सितारे तारे"
        case .snow: "snow snowing ice icy frozen winter sardi barf बर्फ सर्दी"
        case .wind: "wind windy breeze breezes hawa हवा"
        case .lightning: "lightning thunder electric electricity bijli बिजली"
        case .butterfly: "butterfly butterflies titli तितली"
        case .feather: "feather feathers feathered पंख"
        case .hand: "hand hands fingers हाथ हथेली"
        case .smile: "smile smiling smiles laugh laughter laughing happy happiness joy khushi muskurana खुशी मुस्कान हँसी हंसी"
        case .voice: "voice voices whisper whispers speak speaking lips mouth बोल होंठ आवाज़ आवाज echo echoes scream screaming shout shouting"
        case .sleep: "sleep sleeping asleep sleepy slumber neend नींद सोना"
        case .crown: "king queen crown royal royalty raja rani राजा रानी ताज"
        case .diamond: "diamond diamonds jewel jewels jewelry gem gems हीरा हीरे"
        case .money: "money cash dollars dollar rich wealth wealthy paisa paise पैसा पैसे दौलत"
        case .key: "key keys unlock unlocking चाबी"
        case .door: "door doors gate gates दरवाजा दरवाज़ा"
        case .chain: "chain chains chained bound shackles जंजीर बंधन"
        case .compass: "wander wandering direction directions compass खोज तलाश"
        case .plane: "plane planes airplane airport airports aeroplane हवाई जहाज़"
        case .boat: "boat boats ship ships sail sailing नाव जहाज"
        case .car: "car cars taxi taxis wheels गाड़ी कार"
        case .train: "train trains railway station stations rail रेल ट्रेन"
        case .camera: "camera photograph photographs photo photos picture pictures तस्वीर तस्वीरें"
        case .book: "book books page pages story stories chapter chapters किताब कहानी पन्ने"
        case .letter: "letter letters postcard postcards लिखना ख़त खत"
        case .drink: "drink drinks drinking wine champagne bottle bottles शराब जाम"
        case .celebration: "party parties celebrate celebrating celebration birthday festival जश्न उत्सव"
        case .mirror: "mirror reflection reflections आईना शीशा"
        case .infinity: "forever eternal eternity endless infinite infinity हमेशा सदा"
        case .tears: "tears crying cry cried weeping weep aansu aansuon आँसू आंसू आँसुओं आंसुओं रोना रोया रोई"
        case .dream: "dream dreams dreaming dreamt dreamed nightmare nightmares sapna sapne sapno khwaab khwab khwabon सपना सपने सपनों ख़्वाब ख्वाब ख़्वाबों ख्वाबों"
        case .dance: "dance dancing danced dancer dancers naach nach नाच नाचना नाचे नाचते नाचती नाचता"
        case .storm: "storm storms thunderstorm tempest toofan tufaan तूफ़ान तूफान तूफ़ानों तूफानों आँधी आंधी"
        case .river: "river rivers stream streams creek nadi nadia नदी नदियाँ नदियां नदियों"
        case .smoke: "smoke smoking smoky fumes dhuan dhua धुआँ धुआं धुआ धुएँ धुएं cigarette cigarettes"
        case .shadow: "shadow shadows silhouette silhouettes saaya saya परछाई परछाइयाँ परछाइयां साया साये छाया"
        case .fall: "fall falling fallen fell गिरना गिरती गिरा गिरी गिरते गिरता"
        case .touch: "touch touching touched caress fingertips chhoo chhua sparsh छू छुआ स्पर्श छूना छूते छूती छूकर"
        case .window: "window windows pane panes khidki खिड़की खिडकी खिड़कियों झरोखा"
        case .longing, .devotion, .trust, .betrayal, .healing, .courage, .surrender, .desire, .regret, .patience, .promise, .gratitude, .anger, .sadness, .confusion, .discovery, .sunrise, .sunset, .desert, .island, .garden, .seed, .roots, .rainbow, .eclipse, .comet, .cloud, .horizon, .stone, .pearl, .fruit, .wolf, .bridge, .stairs, .ladder, .cage, .anchor, .rope, .thread, .needle, .mask, .candle, .lantern, .balloon, .umbrella, .guitar, .vinyl, .hourglass, .signatureAperture, .signatureRosette, .signatureBraid, .signatureFold, .signaturePrism, .signatureRipple, .signatureSpiral, .signatureLattice, .signatureBalance, .signatureRibbon, .signatureOrbitals, .signatureMonolith, .signatureFacets, .signaturePendulum, .signatureFan, .signatureHelix: libraryAliases
        default: VisualExpandedCatalog.entries[self]?.aliases ?? ""
        }
    }
}

struct VisualCue: Equatable, Codable {
    let motif: VisualMotif
    let anchor: Int
    let end: Double
    let broken: Bool
    var variation: UInt64? = nil
    var action: VisualAction? = nil
    var actionAnchor: Int? = nil

    /// Playback-scored choreography has no view-local clock. Opening Live View
    /// or a saver halfway through a line cannot restart an expired graphic.
    func state(at playbackTime: Double, boundaries: [Double]) -> (progress: Double, elapsed: Double)? {
        guard playbackTime.isFinite, anchor >= 0, anchor + 1 < boundaries.count,
              end.isFinite, end > Double(anchor), end < Double(boundaries.count),
              zip(boundaries, boundaries.dropFirst()).allSatisfy({ $0.isFinite && $1.isFinite && $1 > $0 }) else { return nil }
        let index = Int(end.rounded(.down))
        guard index + 1 < boundaries.count else { return nil }
        let fraction = end - Double(index)
        let scoredEnd = boundaries[index] + (boundaries[index + 1] - boundaries[index]) * fraction
        let start = boundaries[anchor]
        let finish = min(scoredEnd, start + 2.4)
        guard finish > start, playbackTime >= start, playbackTime < finish else { return nil }
        let elapsed = playbackTime - start
        return (elapsed / (finish - start), elapsed)
    }

    func progress(at position: Double) -> Double? {
        guard position.isFinite, position >= Double(anchor), position < end else { return nil }
        return (position - Double(anchor)) / (end - Double(anchor))
    }

    static func opacity(progress: Double, elapsed: Double) -> Double {
        guard progress.isFinite, elapsed.isFinite, progress >= 0, progress < 1,
              elapsed >= 0, elapsed < 2.4 else { return 0 }
        return min(KineticPhrase.ease(progress / 0.16),
                   KineticPhrase.ease((1 - progress) / 0.23),
                   KineticPhrase.ease((2.4 - elapsed) / 0.35))
    }
}

enum VisualCueScore {
    static let catalogVersion = 10
    private struct ScoreKey: Hashable {
        let words: [String]
        let lower: Int
        let upper: Int
        let tags: String
    }
    // Scoring is line work, not frame work. Bounded storage prevents a long
    // session from retaining an ever-growing lyric catalogue. The lock also
    // makes snapshot/QA callers independent of a particular UI actor.
    private static let cache = OSAllocatedUnfairLock(initialState: [ScoreKey: [VisualCue]]())
    static func normalize(_ word: String) -> String {
        word.lowercased().trimmingCharacters(in: .punctuationCharacters.union(.symbols))
            .precomposedStringWithCanonicalMapping
    }

    static let aliasOwners: [String: Set<VisualMotif>] = {
        var result: [String: Set<VisualMotif>] = [:]
        for motif in VisualMotif.allCases {
            for alias in motif.aliases.split(separator: " ") { result[normalize(String(alias)), default: []].insert(motif) }
        }
        for entry in VisualLiteralLexicon.entries {
            for word in entry.words.split(separator:" ") { result[normalize(String(word)),default:[]].insert(entry.motif) }
        }
        return result
    }()

    private static let vocabulary = aliasOwners.compactMapValues { $0.count == 1 ? $0.first : nil }

    /// An ambiguous literal is less useful than silence. These exclusions
    /// operate on whole phrases, never substrings of unrelated words.
    private static let nonliteralPhrases = [
        "on the other hand", "give me a hand", "hands down", "second hand",
        "key to", "key of", "call it", "call me crazy", "call me names",
        "train of thought", "train your", "book a", "turn the page",
        "ice cold", "cold as ice", "on ice", "snow job", "money talks",
        "sleep on it", "sleep with", "star of the", "stars of the",
        "letter of the law", "chain of events", "under the weather",
        "rock bottom", "rock solid", "rock the boat", "heart of stone",
        "stepping stone", "cloud nine", "head in the clouds", "on cloud nine",
        "under the umbrella", "fruit of", "roots for", "root for",
        "needle in a haystack", "thread the needle", "mask the pain",
        "table the", "on the table", "fork in the road", "spoon fed", "spoon feed",
        "ring me", "ring you", "ring true", "ring a bell", "ring the bell", "bell rings",
        "stamp out", "stamp of approval", "put a stamp", "seal the deal", "seal my fate",
        "age old", "act your age", "face to face", "saving face", "face the truth",
        "head over heels", "hair of the dog", "let sleeping dogs lie", "raining cats and dogs"
    ]

    static func cue(words: [String], range: Range<Int>, semanticTags: String = "") -> VisualCue? {
        cues(words: words, range: range, semanticTags: semanticTags).first
    }

    /// Multiple distinct ideas may appear in a line, always in reading order.
    /// Evidence is mandatory for model-selected subjects and locates their cue.
    static func cues(words: [String], range: Range<Int>, semanticTags: String = "") -> [VisualCue] {
        guard words.count <= 256, semanticTags.utf8.count < 4096,
              words.reduce(0, { $0 + $1.utf8.count }) <= 16_000 else { return [] }
        let key = ScoreKey(words: words, lower: range.lowerBound, upper: range.upperBound, tags: semanticTags)
        if let hit = cache.withLock({ $0[key] }) { return hit }
        let result = computeCues(words: words, range: range, semanticTags: semanticTags)
        cache.withLock {
            if $0.count >= 96 { $0.removeAll(keepingCapacity: true) }
            $0[key] = result
        }
        return result
    }

    private static func computeCues(words: [String], range: Range<Int>, semanticTags: String) -> [VisualCue] {
        guard !range.isEmpty, range.lowerBound >= 0, range.upperBound <= words.count else { return [] }
        let tokens = words.map(normalize)
        var candidates = range.compactMap { index -> (Int, VisualMotif)? in
            guard let motif = vocabulary[tokens[index]] else { return nil }
            // Suppress negated action words as well as their choreography.
            if [.fall, .fracture].contains(motif), VisualAction.isNegated(tokens: tokens, index: index) { return nil }
            // Common idioms where a literal pictogram would misread the phrase.
            if motif == .time, index > 0, ["every", "any", "this", "that"].contains(tokens[index - 1]) { return nil }
            if motif == .eye, index + 1 < tokens.count, tokens[index + 1] == "see" { return nil }
            if motif == .compass, index + 1 < tokens.count, ["my", "your", "his", "her", "our", "the"].contains(tokens[index + 1]) { return nil }
            return (index, motif)
        }
        for phrase in nonliteralPhrases {
            let quote = phrase.split(separator: " ").map(String.init)
            guard quote.count <= tokens.count else { continue }
            for start in 0...(tokens.count - quote.count) where Array(tokens[start..<(start + quote.count)]) == quote {
                candidates.removeAll { (start..<(start + quote.count)).contains($0.0) }
            }
        }
        let relationships: [(String, VisualMotif)] = [
            ("miles away", .distance), ("far away", .distance), ("out of reach", .distance),
            ("without you", .distance), ("missing you", .distance), ("miss you", .distance),
            ("hold me", .together), ("hold you", .together), ("each other", .together),
            ("by my side", .together), ("by your side", .together), ("come back", .together),
            ("feel you close", .together), ("held its breath", .silence), ("we never said", .silence),
            ("set me free", .freedom), ("let me go", .freedom), ("let it go", .freedom),
            ("fall in love", .affection), ("fall for you", .affection),
            ("fall apart", .fracture), ("falling apart", .fracture),
            ("start again", .hope), ("new beginning", .hope), ("better days", .hope),
            ("nothing to say", .silence), ("words unsaid", .silence),
            ("tere bina", .distance), ("tum bin", .distance), ("तेरे बिना", .distance), ("तुम बिन", .distance),
            ("mere paas", .together), ("मेरे पास", .together), ("haath thaam", .together),
            ("take my hand", .together), ("in your arms", .together), ("in my arms", .together),
            ("lean on me", .trust), ("count on me", .trust), ("believe in us", .trust),
            ("hold on", .courage), ("keep going", .courage), ("stand my ground", .courage),
            ("stand your ground", .courage), ("not afraid", .courage), ("no fear", .courage),
            ("give up", .surrender), ("give in", .surrender), ("lay it down", .surrender),
            ("want you", .desire), ("under my skin", .desire), ("need you", .longing),
            ("wish you were", .longing), ("aching for", .longing), ("all i need", .devotion),
            ("only you", .devotion), ("thank you", .gratitude), ("thanks to you", .gratitude),
            ("let you down", .regret), ("forgive me", .regret), ("forgive you", .healing),
            ("moving on", .healing), ("piece by piece", .healing), ("broke your promise", .betrayal),
            ("broke my trust", .betrayal), ("wait for you", .patience), ("waiting for you", .patience),
            ("shooting star", .comet), ("shooting stars", .comet), ("break of dawn", .sunrise),
            ("setting sun", .sunset), ("silver lining", .hope), ("rock and roll", .music),
            ("burning bridges", .fracture), ("lost my way", .confusion), ("don't know", .confusion),
            ("found myself", .discovery), ("found a way", .discovery),
            ("tera intezaar", .patience), ("तेरा इंतज़ार", .patience), ("तेरा इंतजार", .patience),
            ("mujhpe bharosa", .trust), ("मुझ पर भरोसा", .trust), ("सिर्फ तुम", .devotion),
            ("sirf tum", .devotion), ("हार मत मान", .courage), ("haar mat maan", .courage)
        ]
        var phrases: [(quote: [String], motif: VisualMotif, ordinal: Int)] = []
        let phraseRules = relationships + VisualPhraseGrammar.expanded
        for (ordinal, pair) in phraseRules.enumerated() {
            let quote = pair.0.split(whereSeparator: \.isWhitespace).map { normalize(String($0)) }
            phrases.append((quote: quote, motif: pair.1, ordinal: ordinal))
        }
        phrases.sort { left, right in
            if left.quote.count == right.quote.count { return left.ordinal < right.ordinal }
            return left.quote.count > right.quote.count
        }
        var claimed = Set<Int>()
        for phrase in phrases {
            guard !phrase.quote.isEmpty, phrase.quote.count <= tokens.count else { continue }
            for anchor in 0...(tokens.count - phrase.quote.count) {
                let span = anchor..<(anchor + phrase.quote.count)
                guard range.contains(anchor), claimed.isDisjoint(with: span), Array(tokens[span]) == phrase.quote else { continue }
                candidates.removeAll { span.contains($0.0) }
                candidates.append((anchor, phrase.motif))
                claimed.formUnion(span)
            }
        }
        if let brief = VisualSemanticBrief.decode(semanticTags), brief.line == words.joined(separator: " ") {
            for moment in brief.moments.prefix(3) {
                guard moment.hasGroundedMeaning, let anchor = moment.anchor(in: words), range.contains(anchor) else { continue }
                // Phrase interpretation may replace a literal guess at the same evidence.
                let span = moment.evidence.split(whereSeparator: \.isWhitespace).count
                candidates.removeAll { (anchor..<(anchor + span)).contains($0.0) }
                candidates.append((anchor, moment.motif))
            }
        }
        candidates.sort { $0.0 < $1.0 }
        var unique: [(Int, VisualMotif)] = []
        for candidate in candidates {
            if let last = unique.last, last.1 == candidate.1, tokens[last.0] == tokens[candidate.0] { continue }
            // Broken heart is one idea, rather than a heart followed by another heart.
            if [.affection, .fracture].contains(candidate.1),
               let last = unique.last, [.affection, .fracture].contains(last.1), candidate.0 - last.0 <= 2 { continue }
            unique.append(candidate)
        }
        return unique.enumerated().map { i, candidate in
            let lower = i == 0 ? range.lowerBound : unique[i - 1].0 + 1
            let upper = i + 1 < unique.count ? unique[i + 1].0 + 1 : range.upperBound
            let evidence = VisualAction.evidence(tokens: tokens, anchor: candidate.0, lower: lower, upper: upper)
            // A fracture belongs to its adjacent subject, never every heart in a line.
            let broken = (max(lower, candidate.0 - 2)..<min(upper, candidate.0 + 3)).contains { index in
                let between=(min(index,candidate.0)+1)..<max(min(index,candidate.0)+1,max(index,candidate.0))
                return ["broken", "break", "shattered", "toota", "टूटा", "टूट"].contains(tokens[index])
                    && tokens[between].allSatisfy { ["is","was","are","been","so"].contains($0) }
                    && !VisualAction.isNegated(tokens: tokens, index: index)
            }
            let nextAnchor = unique.indices.contains(i + 1) ? Double(unique[i + 1].0) : Double(range.upperBound)
            return VisualCue(motif: candidate.1, anchor: candidate.0,
                             end: min(Double(range.upperBound) - 0.06, nextAnchor - 0.06, Double(candidate.0) + 2.25), broken: broken,
                             action: evidence?.action, actionAnchor: evidence?.index)
        }.filter { $0.end > Double($0.anchor) }
    }
}

struct VisualSemanticMoment: Codable, Equatable {
    let motif: VisualMotif
    let evidence: String

    /// Locate evidence and validate meaning separately. This rejects semantic
    /// leaps from the small local model before they reach a playback scene.
    var hasGroundedMeaning: Bool {
        let evidenceWords = evidence.split(whereSeparator: \.isWhitespace).map { VisualCueScore.normalize(String($0)) }
        let support: [VisualMotif: Set<String>] = [
            .together: ["close", "closer", "near", "nearer", "hold", "holding", "embrace", "whole", "together", "each", "side", "reunite", "reunion"],
            .distance: ["distance", "distant", "far", "apart", "away", "miles", "gone", "alone", "lonely", "missing", "miss", "without", "reach", "separated", "separation", "empty"],
            .freedom: ["free", "freedom", "release", "released", "let", "go", "escape", "escaped", "liberated", "unbound"],
            .hope: ["hope", "hopes", "hoping", "hopeful", "future", "tomorrow", "begin", "beginning", "new", "better", "possibility", "possible", "again"],
            .tension: ["fear", "afraid", "scared", "pressure", "worry", "worried", "anxious", "anxiety", "panic", "anger", "angry", "fighting", "suffocating", "trapped"],
            .silence: ["silence", "silent", "quiet", "quietly", "unsaid", "unspoken", "hush", "breath", "breathing", "whisper", "never", "said"],
            .memory: ["memory", "memories", "remember", "remembered", "remembering", "yesterday", "years", "past", "backwards", "forgot", "forgotten", "nostalgia"],
            .longing: ["longing", "yearn", "yearning", "crave", "craving", "need", "aching"],
            .devotion: ["devotion", "devoted", "faithful", "loyal", "loyalty", "only"],
            .trust: ["trust", "trusted", "trusting", "believe", "belief", "count", "lean"],
            .betrayal: ["betrayal", "betrayed", "betraying", "deceive", "deceived", "lied", "cheated"],
            .healing: ["heal", "healed", "healing", "recover", "recovery", "forgive", "forgiven", "mending"],
            .courage: ["courage", "brave", "bravery", "fearless", "strong", "strength"],
            .surrender: ["surrender", "surrendered", "yield", "yielding"],
            .desire: ["desire", "passion", "passionate", "want", "wanting", "lust"],
            .regret: ["regret", "regrets", "remorse", "sorry", "apologize", "apology"],
            .patience: ["patience", "patient", "wait", "waiting", "await"],
            .promise: ["promise", "promises", "promised", "vow", "vows", "swear", "sworn"],
            .gratitude: ["gratitude", "grateful", "thankful", "thank", "thanks"],
            .anger: ["anger", "angry", "rage", "raging", "fury", "furious"],
            .sadness: ["sad", "sadness", "sorrow", "grief", "grieving"],
            .confusion: ["confusion", "confused", "uncertain", "uncertainty", "lost"],
            .discovery: ["discover", "discovered", "discovery", "finding", "found"]
        ]
        if let words = support[motif], !words.isDisjoint(with: evidenceWords) { return true }
        return evidenceWords.contains { motif.aliases.split(separator: " ").map(String.init).contains($0) }
    }

    func anchor(in words: [String]) -> Int? {
        let quote = evidence.split(whereSeparator: \.isWhitespace).map { VisualCueScore.normalize(String($0)) }
        guard !quote.isEmpty, quote.count <= 4, quote.count <= words.count else { return nil }
        let normalized = words.map(VisualCueScore.normalize)
        return (0...(words.count - quote.count)).first { Array(normalized[$0..<($0 + quote.count)]) == quote }
    }
}

struct VisualSemanticBrief: Codable, Equatable {
    let line: String
    let moments: [VisualSemanticMoment]

    var encoded: String {
        guard let data = try? JSONEncoder().encode(self) else { return "" }
        return String(decoding: data, as: UTF8.self)
    }

    static func decode(_ value: String) -> Self? {
        guard value.utf8.count < 4096 else { return nil }
        return try? JSONDecoder().decode(Self.self, from: Data(value.utf8))
    }
}

/// A single vector stage with optically balanced, softly lit original artwork.
/// Cutouts reveal the room. Every motif has an authored, finite action.
struct VisualCueArtwork: View {
    let cue: VisualCue
    let progress: Double
    let elapsed: Double
    let reducedMotion: Bool
    var palette: StudioPalette = .album
    var motionAmount: Double = 1

    var accent: Color { palette.accent }
    var ink: Color { palette.shadow }
    var paper: Color { palette.paper }

    // A single light direction and bounded tonal range keep the entire catalogue
    // coherent. These are matte surfaces, not interface glass or icon materials.
    private static let materials: [StudioPalette: Gradient] = Dictionary(uniqueKeysWithValues: StudioPalette.allCases.map { palette in
        (palette, Gradient(stops: [
            .init(color: palette.accent.visualMix(with: palette.paper, by: 0.20), location: 0),
            .init(color: palette.accent, location: 0.42),
            .init(color: palette.accent.visualMix(with: palette.shadow, by: 0.25), location: 1)
        ]))
    })
    var surface: GraphicsContext.Shading {
        .linearGradient(Self.materials[palette]!, startPoint: CGPoint(x: -125, y: -145), endPoint: CGPoint(x: 130, y: 155))
    }

    var body: some View {
        let p = min(1, max(0, progress))
        let t = reducedMotion ? 0.45 : 0.45 + (p - 0.45) * min(1, max(0, motionAmount))
        Canvas { context, _ in
            context.translateBy(x: 210, y: 210)
            let enter = reducedMotion ? 1 : KineticPhrase.ease(p / 0.24)
            let scale = cue.motif.opticalScale * (0.92 + 0.08 * enter)
            context.scaleBy(x: scale, y: scale)
            context.translateBy(x: 0, y: reducedMotion ? 0 : 16 * (1 - enter))
            let optical = VisualArtworkOptics.profiles[cue.motif]!
            context.scaleBy(x: optical.scale, y: optical.scale)
            context.translateBy(x: optical.x, y: optical.y)
            // Composite first so cutouts reveal the actual scene, and shadows
            // belong to the complete object instead of every overlapping piece.
            context.drawLayer { artwork in
                drawPerformed(cue.motif, in: &artwork, t: t)
            }
        }
        .frame(width: 420, height: 420)
        .opacity(VisualCue.opacity(progress: p, elapsed: elapsed))
        .accessibilityHidden(true)
    }

    func silhouette(_ path: Path, in context: inout GraphicsContext) {
        var subpaths = 0
        path.forEach { if case .move = $0 { subpaths += 1 } }
        let shape = subpaths > 1 ? Path(path.cgPath.normalized()) : path
        let bounds = shape.boundingRect
        context.fill(shape, with: .linearGradient(Self.materials[palette]!, startPoint: CGPoint(x: bounds.minX, y: bounds.minY),
            endPoint: CGPoint(x: bounds.maxX, y: bounds.maxY)))
        context.stroke(shape, with: .color(paper.opacity(0.12)),
                       style: StrokeStyle(lineWidth: 1.25, lineJoin: .round))
    }

    func cutout(_ path: Path, in context: inout GraphicsContext) {
        var aperture = context
        aperture.blendMode = .destinationOut
        aperture.fill(path, with: .color(.white))
    }

    func stroke(_ points: [CGPoint], in context: inout GraphicsContext, color: Color, width: CGFloat) {
        var path = Path()
        if let first = points.first { path.move(to: first) }
        for point in points.dropFirst() { path.addLine(to: point) }
        if color == accent {
            silhouette(path.strokedPath(StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round)), in: &context)
        } else {
            context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
        }
    }

    func polygon(_ points: [(Double, Double)]) -> Path {
        guard points.count >= 3 else { return Path() }
        let vertices = points.map { CGPoint(x: $0.0, y: $0.1) }
        var path = Path()
        for index in vertices.indices {
            let previous = vertices[(index + vertices.count - 1) % vertices.count]
            let vertex = vertices[index]
            let next = vertices[(index + 1) % vertices.count]
            let before = hypot(vertex.x - previous.x, vertex.y - previous.y)
            let after = hypot(next.x - vertex.x, next.y - vertex.y)
            // Small optical softening preserves angular subjects and facets.
            let radius = min(3.5, min(before, after) * 0.12)
            let incoming = CGPoint(x: vertex.x + (previous.x - vertex.x) * radius / max(0.001, before),
                                   y: vertex.y + (previous.y - vertex.y) * radius / max(0.001, before))
            let outgoing = CGPoint(x: vertex.x + (next.x - vertex.x) * radius / max(0.001, after),
                                   y: vertex.y + (next.y - vertex.y) * radius / max(0.001, after))
            if index == 0 { path.move(to: incoming) } else { path.addLine(to: incoming) }
            path.addQuadCurve(to: outgoing, control: vertex)
        }
        path.closeSubpath()
        return path
    }

    func disc(_ x: Double, _ y: Double, _ radius: Double) -> Path {
        Path(ellipseIn: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2))
    }

    func draw(_ motif: VisualMotif, in c: inout GraphicsContext, t: Double) {
        switch motif {
        case .longing, .devotion, .trust, .betrayal, .healing, .courage, .surrender, .desire, .regret, .patience, .promise, .gratitude, .anger, .sadness, .confusion, .discovery, .sunrise, .sunset, .desert, .island, .garden, .seed, .roots, .rainbow, .eclipse, .comet, .cloud, .horizon, .stone, .pearl, .fruit, .wolf, .bridge, .stairs, .ladder, .cage, .anchor, .rope, .thread, .needle, .mask, .candle, .lantern, .balloon, .umbrella, .guitar, .vinyl, .hourglass, .signatureAperture, .signatureRosette, .signatureBraid, .signatureFold, .signaturePrism, .signatureRipple, .signatureSpiral, .signatureLattice, .signatureBalance, .signatureRibbon, .signatureOrbitals, .signatureMonolith, .signatureFacets, .signaturePendulum, .signatureFan, .signatureHelix:
            drawLibraryMotif(motif, in: &c, t: t)
        case .butterfly:
            let open = reducedMotion ? 1 : 0.88 + sin(t * .pi) * 0.12
            for side in [-1.0, 1.0] {
                var wing = c
                wing.scaleBy(x: side * open, y: 1)
                var upper = Path()
                upper.move(to: CGPoint(x: 9, y: -25))
                upper.addCurve(to: CGPoint(x: 151, y: -119), control1: CGPoint(x: 12, y: -119), control2: CGPoint(x: 100, y: -166))
                upper.addCurve(to: CGPoint(x: 139, y: -7), control1: CGPoint(x: 179, y: -95), control2: CGPoint(x: 166, y: -39))
                upper.addCurve(to: CGPoint(x: 15, y: 18), control1: CGPoint(x: 107, y: 19), control2: CGPoint(x: 42, y: 28))
                upper.closeSubpath()
                silhouette(upper, in: &wing)
                var lower = Path()
                lower.move(to: CGPoint(x: 12, y: 2))
                lower.addCurve(to: CGPoint(x: 128, y: 42), control1: CGPoint(x: 66, y: -12), control2: CGPoint(x: 113, y: 7))
                lower.addCurve(to: CGPoint(x: 66, y: 130), control1: CGPoint(x: 151, y: 84), control2: CGPoint(x: 107, y: 140))
                lower.addCurve(to: CGPoint(x: 9, y: 34), control1: CGPoint(x: 28, y: 107), control2: CGPoint(x: 9, y: 71))
                lower.closeSubpath()
                silhouette(lower, in: &wing)
                wing.fill(Path(ellipseIn: CGRect(x: 94, y: -91, width: 27, height: 30)), with: .color(paper))
                wing.fill(Path(ellipseIn: CGRect(x: 72, y: 54, width: 18, height: 22)), with: .color(paper.opacity(0.74)))
            }
            cutout(Path(roundedRect: CGRect(x: -12, y: -83, width: 24, height: 174), cornerRadius: 12), in: &c)
            stroke([CGPoint(x: -3, y: -77), CGPoint(x: -25, y: -112)], in: &c, color: ink, width: 7)
            stroke([CGPoint(x: 3, y: -77), CGPoint(x: 25, y: -112)], in: &c, color: ink, width: 7)
        case .feather:
            c.rotate(by: .degrees(-28 + t * 10))
            var feather = Path()
            feather.move(to: CGPoint(x: 0, y: -162))
            feather.addCurve(to: CGPoint(x: 0, y: 120), control1: CGPoint(x: -140, y: -115), control2: CGPoint(x: -101, y: 96))
            feather.addCurve(to: CGPoint(x: 0, y: -162), control1: CGPoint(x: 105, y: 86), control2: CGPoint(x: 125, y: -103))
            silhouette(feather, in: &c)
            stroke([CGPoint(x: 0, y: -110), CGPoint(x: 0, y: 166)], in: &c, color: paper, width: 9)
            for y in stride(from: -60.0, through: 60.0, by: 40) {
                stroke([CGPoint(x: -49, y: y - 20), CGPoint(x: 0, y: y + 14), CGPoint(x: 49, y: y - 20)], in: &c, color: paper, width: 6)
            }
        case .together, .distance:
            let separation = motif == .together ? 78 - t * 32 : 68 + t * 58
            for side in [-1.0, 1.0] {
                var half = c
                half.translateBy(x: side * separation, y: side * 17)
                let circle = Path(ellipseIn: CGRect(x: -84, y: -84, width: 168, height: 168))
                silhouette(circle, in: &half)
                cutout(Path(ellipseIn: CGRect(x: -48, y: -48, width: 96, height: 96)), in: &half)
            }
            if motif == .together {
                c.fill(Path(ellipseIn: CGRect(x: -19, y: -19, width: 38, height: 38)), with: .color(paper))
            }
        case .freedom:
            // Two open links separating expresses release without a literal bird.
            for side in [-1.0, 1.0] {
                var half = c
                half.translateBy(x: side * (49 + t * 41), y: side * -15)
                half.rotate(by: .degrees(side * (27 + t * 13)))
                var link = Path()
                link.addArc(center: .zero, radius: 72, startAngle: .degrees(42), endAngle: .degrees(318), clockwise: false)
                half.stroke(link, with: surface, style: StrokeStyle(lineWidth: 28, lineCap: .round))
            }
        case .hope:
            let horizon: CGFloat = 55
            var sun = Path(ellipseIn: CGRect(x: -97, y: horizon - 72 - t * 74, width: 194, height: 194))
            // A physical horizon reveals the rising sun, not generic background lines.
            sun = sun.intersection(Path(CGRect(x: -190, y: -190, width: 380, height: horizon + 190)))
            silhouette(sun, in: &c)
            stroke([CGPoint(x: -159, y: horizon), CGPoint(x: 159, y: horizon)], in: &c, color: paper, width: 10)
        case .tension:
            for i in 0..<3 {
                let inset = Double(i) * 38
                let rectangle = CGRect(x: -147 + inset, y: -147 + inset, width: 294 - inset * 2, height: 294 - inset * 2)
                var layer = c
                layer.rotate(by: .degrees((Double(i) - 1) * (8 + t * 9)))
                layer.stroke(Path(roundedRect: rectangle, cornerRadius: 28), with: .color(i == 1 ? paper : accent), style: StrokeStyle(lineWidth: 17, lineCap: .round))
            }
        case .silence:
            // A closing aperture gives quiet an intentional visual endpoint.
            let radius = 134.0
            silhouette(Path(ellipseIn: CGRect(x: -radius, y: -radius, width: radius * 2, height: radius * 2)), in: &c)
            let inner = 81 - t * 40
            cutout(Path(ellipseIn: CGRect(x: -inner, y: -inner, width: inner * 2, height: inner * 2)), in: &c)
        case .time:
            silhouette(Path(ellipseIn: CGRect(x: -158, y: -158, width: 316, height: 316)), in: &c)
            for hour in 0..<12 {
                let angle = Double(hour) * .pi / 6
                c.fill(Path(ellipseIn: CGRect(x: sin(angle) * 133 - 3, y: -cos(angle) * 133 - 3, width: 6, height: 6)), with: .color(paper))
            }
            let angle = -Double.pi / 2 + t * 1.1
            stroke([CGPoint(x: -78, y: 0), .zero, CGPoint(x: cos(angle) * 103, y: sin(angle) * 103)], in: &c, color: ink, width: 17)
        case .affection, .fracture:
            let pulse = reducedMotion ? 1 : 1 + sin(t * .pi * 2) * 0.035
            c.scaleBy(x: pulse, y: pulse)
            var heart = Path()
            heart.move(to: CGPoint(x: 0, y: 142))
            // Symmetric rounded lobes, a clear central notch and a tapered tip.
            // Horizontal tangents at each lobe avoid the old pinched shoulders.
            heart.addCurve(to: CGPoint(x: -145, y: -48), control1: CGPoint(x: -34, y: 109), control2: CGPoint(x: -145, y: 30))
            heart.addCurve(to: CGPoint(x: -75, y: -123), control1: CGPoint(x: -145, y: -90), control2: CGPoint(x: -119, y: -123))
            heart.addCurve(to: CGPoint(x: 0, y: -78), control1: CGPoint(x: -39, y: -123), control2: CGPoint(x: -16, y: -104))
            heart.addCurve(to: CGPoint(x: 75, y: -123), control1: CGPoint(x: 16, y: -104), control2: CGPoint(x: 39, y: -123))
            heart.addCurve(to: CGPoint(x: 145, y: -48), control1: CGPoint(x: 119, y: -123), control2: CGPoint(x: 145, y: -90))
            heart.addCurve(to: CGPoint(x: 0, y: 142), control1: CGPoint(x: 145, y: 30), control2: CGPoint(x: 34, y: 109))
            heart.closeSubpath()
            silhouette(heart, in: &c)
            if cue.broken || motif == .fracture {
                stroke([CGPoint(x: 12, y: -105), CGPoint(x: -20, y: -30), CGPoint(x: 28, y: 3), CGPoint(x: -12, y: 95)], in: &c, color: ink, width: 13)
            } else {
                stroke([CGPoint(x: -100, y: -54), CGPoint(x: -94, y: -70), CGPoint(x: -75, y: -82)], in: &c, color: paper, width: 13)
            }
        case .flight:
            c.rotate(by: .degrees(-9 + t * 13))
            var bird = Path()
            bird.move(to: CGPoint(x: -150, y: 60))
            bird.addQuadCurve(to: CGPoint(x: -20, y: 48), control: CGPoint(x: -93, y: 78))
            bird.addQuadCurve(to: CGPoint(x: -117, y: -137 + t * 24), control: CGPoint(x: -108, y: -18))
            bird.addQuadCurve(to: CGPoint(x: 65, y: -34), control: CGPoint(x: 0, y: -134))
            bird.addCurve(to: CGPoint(x: 128, y: 1), control1: CGPoint(x: 68, y: -107), control2: CGPoint(x: 150, y: -76))
            bird.addLine(to: CGPoint(x: 169, y: 21))
            bird.addLine(to: CGPoint(x: 121, y: 30))
            bird.addQuadCurve(to: CGPoint(x: -1, y: 112), control: CGPoint(x: 89, y: 135))
            bird.addLine(to: CGPoint(x: -86, y: 154))
            bird.addLine(to: CGPoint(x: -61, y: 101))
            bird.closeSubpath()
            silhouette(bird, in: &c)
            cutout(Path(ellipseIn: CGRect(x: 100, y: -32, width: 12, height: 12)), in: &c)
        case .journey:
            var road = Path()
            road.move(to: CGPoint(x: -156, y: 154)); road.addLine(to: CGPoint(x: -62, y: -158))
            road.addLine(to: CGPoint(x: 62, y: -158)); road.addLine(to: CGPoint(x: 156, y: 154)); road.closeSubpath()
            silhouette(road, in: &c)
            for i in 0..<4 {
                let y = -145 + Double(i) * 77 + t * 36
                stroke([CGPoint(x: 0, y: y), CGPoint(x: 0, y: y + 33)], in: &c, color: paper, width: 8 + Double(i) * 2)
            }
        case .rain:
            var cloud = Path(roundedRect: CGRect(x: -142, y: -65, width: 284, height: 96), cornerRadius: 45)
            cloud.addEllipse(in: CGRect(x: -89, y: -135, width: 150, height: 150))
            cloud.addEllipse(in: CGRect(x: 6, y: -103, width: 118, height: 118))
            silhouette(cloud, in: &c)
            for i in 0..<5 {
                let x = -106 + Double(i) * 51
                let y = 63 + Double(i % 2) * 24 + t * 30
                stroke([CGPoint(x: x, y: y), CGPoint(x: x - 14, y: y + 33)], in: &c, color: paper, width: 12)
            }
        case .ocean:
            for row in 0..<3 {
                var wave = Path()
                let y = Double(row) * 68 - 85
                wave.move(to: CGPoint(x: -158, y: y))
                wave.addCurve(to: CGPoint(x: 158, y: y), control1: CGPoint(x: -30 + t * 50, y: y - 98), control2: CGPoint(x: 12 + t * 40, y: y + 98))
                c.stroke(wave, with: .color(row == 1 ? paper : accent), style: StrokeStyle(lineWidth: 28, lineCap: .round))
            }
        case .night:
            var moon = Path()
            moon.move(to: CGPoint(x: 57, y: -146))
            moon.addCurve(to: CGPoint(x: 106, y: 128), control1: CGPoint(x: -172, y: -181), control2: CGPoint(x: -164, y: 195))
            moon.addCurve(to: CGPoint(x: 57, y: -146), control1: CGPoint(x: -21, y: 66), control2: CGPoint(x: -20, y: -81))
            silhouette(moon, in: &c)
            for (x, y, size) in [(115.0, -80.0, 22.0), (146.0, 5.0, 12.0)] {
                stroke([CGPoint(x: x - size, y: y), CGPoint(x: x + size, y: y)], in: &c, color: paper, width: 7)
                stroke([CGPoint(x: x, y: y - size), CGPoint(x: x, y: y + size)], in: &c, color: paper, width: 7)
            }
        case .light, .bloom:
            c.rotate(by: .degrees(t * (motif == .bloom ? 14 : 22)))
            for i in 0..<8 {
                var petal = c; petal.rotate(by: .degrees(Double(i) * 45))
                if motif == .bloom {
                    silhouette(Path(ellipseIn: CGRect(x: -41, y: -166, width: 82, height: 126)), in: &petal)
                } else {
                    stroke([CGPoint(x: 0, y: -121), CGPoint(x: 0, y: -157)], in: &petal, color: accent, width: 17)
                }
            }
            c.fill(Path(ellipseIn: CGRect(x: -79, y: -79, width: 158, height: 158)), with: .color(motif == .bloom ? paper : accent))
        case .flame:
            var flame = Path()
            flame.move(to: CGPoint(x: 12, y: -166))
            flame.addCurve(to: CGPoint(x: -88, y: 134), control1: CGPoint(x: 9, y: -40), control2: CGPoint(x: -207, y: 28))
            flame.addCurve(to: CGPoint(x: 113, y: 43), control1: CGPoint(x: 66, y: 226), control2: CGPoint(x: 190, y: 101))
            flame.addLine(to: CGPoint(x: 96, y: -30))
            flame.addQuadCurve(to: CGPoint(x: 40, y: 18), control: CGPoint(x: 61, y: 39))
            flame.addQuadCurve(to: CGPoint(x: 12, y: -166), control: CGPoint(x: 85 + t * 20, y: -69))
            silhouette(flame, in: &c)
        case .connection:
            let radius = 126.0
            let points = (0..<3).map { i in CGPoint(x: cos(Double(i) * .pi * 2 / 3 - .pi / 2) * radius, y: sin(Double(i) * .pi * 2 / 3 - .pi / 2) * radius) }
            stroke(points + [points[0]], in: &c, color: paper.opacity(0.6), width: 9)
            for (i, point) in points.enumerated() {
                let size = 75 + sin((t - Double(i) * 0.12) * .pi) * 13
                silhouette(Path(ellipseIn: CGRect(x: point.x - size / 2, y: point.y - size / 2, width: size, height: size)), in: &c)
            }
        case .home:
            var home = Path()
            for (i, point) in [CGPoint(x: -156, y: -12), CGPoint(x: 0, y: -152), CGPoint(x: 156, y: -12), CGPoint(x: 119, y: -12), CGPoint(x: 119, y: 145), CGPoint(x: -119, y: 145), CGPoint(x: -119, y: -12)].enumerated() {
                if i == 0 { home.move(to: point) } else { home.addLine(to: point) }
            }
            home.closeSubpath(); silhouette(home, in: &c)
            cutout(Path(roundedRect: CGRect(x: -30, y: 35, width: 60, height: 110), cornerRadius: 4), in: &c)
        case .eye:
            var eye = Path()
            eye.move(to: CGPoint(x: -167, y: 0))
            eye.addQuadCurve(to: CGPoint(x: 167, y: 0), control: CGPoint(x: 0, y: -175))
            eye.addQuadCurve(to: CGPoint(x: -167, y: 0), control: CGPoint(x: 0, y: 175))
            silhouette(eye, in: &c)
            cutout(Path(ellipseIn: CGRect(x: -55 + t * 16, y: -59, width: 118, height: 118)), in: &c)
            c.fill(Path(ellipseIn: CGRect(x: -17 + t * 16, y: -35, width: 27, height: 27)), with: .color(paper))
        case .music:
            for i in 0..<5 {
                let height = 95 + sin(Double(i) * 1.4 + t * .pi * 2) * 65
                silhouette(Path(roundedRect: CGRect(x: Double(i) * 61 - 143, y: -height, width: 43, height: height * 2), cornerRadius: 21), in: &c)
            }
        case .memory:
            for i in (0..<3).reversed() {
                var layer = c
                layer.translateBy(x: Double(i) * 22, y: -Double(i) * 20)
                layer.opacity = 1 - Double(i) * 0.24
                layer.rotate(by: .degrees(Double(i) * 5 - 6 + t * 4))
                silhouette(Path(roundedRect: CGRect(x: -122, y: -125, width: 224, height: 260), cornerRadius: 12), in: &layer)
                cutout(Path(roundedRect: CGRect(x: -98, y: -101, width: 176, height: 165), cornerRadius: 4), in: &layer)
                layer.fill(Path(ellipseIn: CGRect(x: -57, y: -61, width: 76, height: 76)), with: .color(paper))
            }
        case .tears:
            var eyelid = Path()
            eyelid.move(to: CGPoint(x: -137, y: -87))
            eyelid.addQuadCurve(to: CGPoint(x: 137, y: -87), control: CGPoint(x: 0, y: 5))
            c.stroke(eyelid, with: .color(paper), style: StrokeStyle(lineWidth: 17, lineCap: .round))
            for (x, delay, size) in [(-67.0, 0.0, 1.0), (59.0, 0.21, 0.72)] {
                var drop = c
                drop.translateBy(x: x, y: 25 + (reducedMotion ? 0 : max(0, t - delay) * 105))
                drop.scaleBy(x: size, y: size)
                var shape = Path()
                shape.move(to: CGPoint(x: 0, y: -79))
                shape.addCurve(to: CGPoint(x: 0, y: 84), control1: CGPoint(x: -116, y: 20), control2: CGPoint(x: -53, y: 84))
                shape.addCurve(to: CGPoint(x: 0, y: -79), control1: CGPoint(x: 53, y: 84), control2: CGPoint(x: 116, y: 20))
                silhouette(shape, in: &drop)
                drop.fill(Path(ellipseIn: CGRect(x: -24, y: 9, width: 14, height: 36)), with: .color(paper.opacity(0.8)))
            }
        case .dream:
            var eye = Path()
            eye.move(to: CGPoint(x: -153, y: 42))
            eye.addQuadCurve(to: CGPoint(x: 153, y: 42), control: CGPoint(x: 0, y: 156))
            c.stroke(eye, with: surface, style: StrokeStyle(lineWidth: 27, lineCap: .round))
            for x in [-82.0, 0.0, 82.0] {
                stroke([CGPoint(x: x, y: 75), CGPoint(x: x + 10, y: 112)], in: &c, color: paper, width: 8)
            }
            var moon = Path(ellipseIn: CGRect(x: -53, y: -139 - t * 15, width: 116, height: 116))
            moon = moon.subtracting(Path(ellipseIn: CGRect(x: -10, y: -166 - t * 15, width: 108, height: 108)))
            silhouette(moon, in: &c)
            c.fill(Path(ellipseIn: CGRect(x: 104, y: -108, width: 22, height: 22)), with: .color(paper))
        case .dance:
            for side in [-1.0, 1.0] {
                var dancer = c
                dancer.translateBy(x: side * 75, y: side * 15)
                dancer.rotate(by: .degrees(side * (7 + t * 11)))
                silhouette(Path(ellipseIn: CGRect(x: -27, y: -134, width: 54, height: 54)), in: &dancer)
                stroke([CGPoint(x: 0, y: -70), CGPoint(x: -side * 12, y: 33)], in: &dancer, color: accent, width: 27)
                stroke([CGPoint(x: -side * 9, y: -42), CGPoint(x: -side * 86, y: -72), CGPoint(x: -side * 106, y: -119)], in: &dancer, color: paper, width: 18)
                stroke([CGPoint(x: side * 12, y: -25), CGPoint(x: side * 65, y: 6)], in: &dancer, color: paper, width: 17)
                stroke([CGPoint(x: -side * 12, y: 28), CGPoint(x: -side * 66, y: 129)], in: &dancer, color: accent, width: 24)
                stroke([CGPoint(x: -side * 12, y: 28), CGPoint(x: side * 51, y: 122)], in: &dancer, color: accent, width: 24)
            }
        case .storm:
            var cloud = Path(roundedRect: CGRect(x: -151, y: -89, width: 302, height: 107), cornerRadius: 52)
            cloud.addEllipse(in: CGRect(x: -90, y: -151, width: 155, height: 155))
            cloud.addEllipse(in: CGRect(x: 19, y: -120, width: 119, height: 119))
            silhouette(cloud, in: &c)
            var bolt = Path()
            bolt.move(to: CGPoint(x: 21, y: 11))
            bolt.addLine(to: CGPoint(x: -33, y: 80 + t * 8))
            bolt.addLine(to: CGPoint(x: 19, y: 80 + t * 8))
            bolt.addLine(to: CGPoint(x: -17, y: 161 + t * 8))
            bolt.addLine(to: CGPoint(x: 90, y: 48 + t * 8))
            bolt.addLine(to: CGPoint(x: 30, y: 48 + t * 8))
            bolt.closeSubpath()
            c.fill(bolt, with: .color(paper))
        case .river:
            var channel = Path()
            channel.move(to: CGPoint(x: -153, y: -151))
            channel.addCurve(to: CGPoint(x: 138, y: -10), control1: CGPoint(x: 152, y: -181), control2: CGPoint(x: -106, y: 12))
            channel.addCurve(to: CGPoint(x: -121, y: 158), control1: CGPoint(x: 311, y: 86), control2: CGPoint(x: -103, y: 29))
            c.stroke(channel, with: surface, style: StrokeStyle(lineWidth: 66, lineCap: .round))
            for (x, y) in [(-85.0, -133.0), (70.0, 19.0), (-21.0, 104.0)] {
                var ripple = Path()
                ripple.move(to: CGPoint(x: x - 20, y: y))
                ripple.addQuadCurve(to: CGPoint(x: x + 20, y: y), control: CGPoint(x: x, y: y - 13))
                c.stroke(ripple, with: .color(paper.opacity(0.86)), style: StrokeStyle(lineWidth: 7, lineCap: .round))
            }
        case .smoke:
            for i in 0..<3 {
                let x = -91.0 + Double(i) * 87
                var ribbon = Path()
                ribbon.move(to: CGPoint(x: x - 20, y: 157))
                ribbon.addCurve(to: CGPoint(x: x + 5, y: -157), control1: CGPoint(x: x + 113, y: 72), control2: CGPoint(x: x - 95, y: -85))
                var layer = c
                layer.translateBy(x: reducedMotion ? 0 : sin(t * .pi + Double(i)) * 12, y: 0)
                layer.stroke(ribbon, with: .color(i == 1 ? paper : accent), style: StrokeStyle(lineWidth: 23, lineCap: .round))
            }
        case .shadow:
            var cast = Path()
            cast.move(to: CGPoint(x: -69, y: 98))
            cast.addLine(to: CGPoint(x: 6, y: 98))
            cast.addLine(to: CGPoint(x: 166 + t * 20, y: 157))
            cast.addLine(to: CGPoint(x: 72 + t * 20, y: 157))
            cast.closeSubpath()
            c.fill(cast, with: .color(paper.opacity(0.58)))
            silhouette(Path(ellipseIn: CGRect(x: -101, y: -152, width: 86, height: 86)), in: &c)
            silhouette(Path(roundedRect: CGRect(x: -113, y: -59, width: 111, height: 164), cornerRadius: 47), in: &c)
            stroke([CGPoint(x: -75, y: 12), CGPoint(x: -103, y: 121)], in: &c, color: accent, width: 26)
            stroke([CGPoint(x: -36, y: 12), CGPoint(x: 0, y: 119)], in: &c, color: accent, width: 26)
        case .fall:
            var leaf = c
            leaf.translateBy(x: -20 + t * 52, y: -39 + t * 103)
            leaf.rotate(by: .degrees(-28 + t * 45))
            var shape = Path()
            shape.move(to: CGPoint(x: 0, y: -131))
            shape.addQuadCurve(to: CGPoint(x: 0, y: 130), control: CGPoint(x: -175, y: -10))
            shape.addQuadCurve(to: CGPoint(x: 0, y: -131), control: CGPoint(x: 158, y: -18))
            silhouette(shape, in: &leaf)
            stroke([CGPoint(x: 0, y: -88), CGPoint(x: 0, y: 112)], in: &leaf, color: paper, width: 8)
            for y in [-37.0, 18.0] {
                stroke([CGPoint(x: -67, y: y - 20), CGPoint(x: 0, y: y + 19), CGPoint(x: 66, y: y - 20)], in: &leaf, color: paper, width: 5)
            }
        case .touch:
            for side in [-1.0, 1.0] {
                var arm = Path()
                arm.move(to: CGPoint(x: side * 173, y: 100))
                arm.addCurve(to: CGPoint(x: side * 62, y: 11), control1: CGPoint(x: side * 131, y: 89), control2: CGPoint(x: side * 90, y: 4))
                c.stroke(arm, with: surface, style: StrokeStyle(lineWidth: 39, lineCap: .round))
                c.fill(Path(ellipseIn: CGRect(x: side * 62 - 34, y: -22, width: 68, height: 68)), with: surface)
                stroke([CGPoint(x: side * 39, y: -5), CGPoint(x: side * (8 + t * 5), y: -23)], in: &c, color: paper, width: 15)
                stroke([CGPoint(x: side * 47, y: 8), CGPoint(x: side * 21, y: 25)], in: &c, color: paper, width: 10)
            }
            c.fill(Path(ellipseIn: CGRect(x: -7, y: -29, width: 14, height: 14)), with: .color(paper))
        case .window:
            silhouette(Path(roundedRect: CGRect(x: -143, y: -162, width: 286, height: 324), cornerRadius: 21), in: &c)
            cutout(Path(roundedRect: CGRect(x: -116, y: -135, width: 232, height: 270), cornerRadius: 6), in: &c)
            stroke([CGPoint(x: 0, y: -128), CGPoint(x: 0, y: 128)], in: &c, color: paper, width: 13)
            stroke([CGPoint(x: -110, y: 5), CGPoint(x: 110, y: 5)], in: &c, color: paper, width: 13)
            var glow = Path()
            glow.move(to: CGPoint(x: 15, y: -122))
            glow.addLine(to: CGPoint(x: 108, y: -122))
            glow.addLine(to: CGPoint(x: 108, y: -28))
            glow.closeSubpath()
            c.fill(glow, with: .color(paper.opacity(0.74)))
        case .city:
            for (x, y, w, h) in [(-145.0, -55.0, 83.0, 199.0), (-44, -152, 100, 296), (73, -16, 77, 160)] {
                silhouette(Path(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: 8), in: &c)
                for row in 0..<Int((h - 34) / 35) {
                    for col in 0..<2 {
                        c.fill(Path(CGRect(x: x + 17 + Double(col) * 30, y: y + 20 + Double(row) * 35, width: 13, height: 15)), with: .color(paper.opacity(row % 3 == 0 ? 0.5 : 1)))
                    }
                }
            }
        case .mountain:
            silhouette(polygon([(-165, 124), (-70, -52), (-20, 32), (69, -147), (165, 124)]), in: &c)
            c.fill(polygon([(69, -147), (25, -53), (62, -71), (97, -40), (112, -64)]), with: .color(paper))
            c.fill(polygon([(69, -119), (69, 124), (152, 124)]), with: .color(ink.opacity(0.25)))
        case .forest:
            for (x, y, s) in [(-103.0, 28.0, 0.72), (100, 12, 0.8), (0, -15, 1.0)] {
                var tree = c; tree.translateBy(x: x, y: y); tree.scaleBy(x: s, y: s)
                silhouette(polygon([(0, -146), (-92, -18), (-50, -18), (-117, 78), (117, 78), (50, -18), (92, -18)]), in: &tree)
                stroke([CGPoint(x: 0, y: 48), CGPoint(x: 0, y: 155)], in: &tree, color: paper, width: 17)
            }
        case .earth:
            silhouette(disc(0, 0, 148), in: &c)
            c.fill(polygon([(-84, -107), (-29, -131), (1, -91), (-24, -63), (-4, -18), (-53, 15), (-109, -14), (-119, -66)]), with: .color(paper))
            c.fill(polygon([(-25, 12), (31, 20), (48, 62), (5, 119), (-15, 72)]), with: .color(paper))
            c.fill(polygon([(42, -99), (106, -77), (123, -32), (83, -15), (37, -53)]), with: .color(paper))
            var orbit = Path(); orbit.addEllipse(in: CGRect(x: -173, y: -49, width: 346, height: 98))
            c.rotate(by: .degrees(-24 + t * 10))
            c.stroke(orbit, with: .color(ink.opacity(0.8)), style: StrokeStyle(lineWidth: 7))
        case .stars:
            for (x, y, r) in [(0.0, -10.0, 116.0), (-119, 109, 36), (118, -119, 35)] {
                silhouette(polygon([(x, y - r), (x + r * 0.24, y - r * 0.24), (x + r, y), (x + r * 0.24, y + r * 0.24), (x, y + r), (x - r * 0.24, y + r * 0.24), (x - r, y), (x - r * 0.24, y - r * 0.24)]), in: &c)
            }
            c.fill(disc(0, -10, 13), with: .color(paper))
        case .snow:
            c.rotate(by: .degrees(t * 9))
            for i in 0..<6 {
                var branch = c; branch.rotate(by: .degrees(Double(i) * 60))
                stroke([.zero, CGPoint(x: 0, y: -145)], in: &branch, color: accent, width: 19)
                for y in [-83.0, -124] {
                    stroke([CGPoint(x: -31, y: y + 28), CGPoint(x: 0, y: y), CGPoint(x: 31, y: y + 28)], in: &branch, color: paper, width: 10)
                }
            }
            c.fill(disc(0, 0, 21), with: .color(paper))
        case .wind:
            for i in 0..<3 {
                let y = Double(i) * 77 - 86
                var gust = Path(); gust.move(to: CGPoint(x: -142, y: y))
                gust.addLine(to: CGPoint(x: 75, y: y))
                gust.addCurve(to: CGPoint(x: 61, y: y - 42), control1: CGPoint(x: 157, y: y), control2: CGPoint(x: 119, y: y - 82))
                c.stroke(gust, with: .color(i == 1 ? paper : accent), style: StrokeStyle(lineWidth: i == 1 ? 17 : 24, lineCap: .round))
            }
        case .lightning:
            c.rotate(by: .degrees(-6 + t * 9))
            silhouette(polygon([(18, -160), (-117, 22), (-13, 22), (-38, 157), (119, -42), (19, -42)]), in: &c)
            stroke([CGPoint(x: 38, y: -99), CGPoint(x: -46, y: 5)], in: &c, color: paper, width: 8)
        case .hand:
            var hand = Path(roundedRect: CGRect(x: -88, y: -15, width: 169, height: 155), cornerRadius: 49)
            for (x, y, h) in [(-85.0, -102.0, 124.0), (-44, -155, 182), (-3, -164, 190), (38, -119, 145)] {
                hand.addRoundedRect(in: CGRect(x: x, y: y, width: 34, height: h), cornerSize: CGSize(width: 17, height: 17))
            }
            hand.addRoundedRect(in: CGRect(x: -130, y: -9, width: 68, height: 48), cornerSize: CGSize(width: 24, height: 24))
            silhouette(hand, in: &c)
            stroke([CGPoint(x: -43, y: 60), CGPoint(x: -14, y: 47), CGPoint(x: 17, y: 57)], in: &c, color: paper, width: 7)
        case .smile:
            silhouette(disc(0, 0, 148), in: &c)
            for x in [-53.0, 53] { cutout(disc(x, -35, 14), in: &c) }
            var smile = Path(); smile.move(to: CGPoint(x: -73, y: 25))
            smile.addQuadCurve(to: CGPoint(x: 73, y: 25), control: CGPoint(x: 0, y: 111 + t * 10))
            c.stroke(smile, with: .color(paper), style: StrokeStyle(lineWidth: 15, lineCap: .round))
        case .voice:
            var lips = Path(); lips.move(to: CGPoint(x: -154, y: 0))
            lips.addCurve(to: CGPoint(x: 0, y: -37), control1: CGPoint(x: -83, y: -109), control2: CGPoint(x: -38, y: -76))
            lips.addCurve(to: CGPoint(x: 154, y: 0), control1: CGPoint(x: 38, y: -76), control2: CGPoint(x: 83, y: -109))
            lips.addQuadCurve(to: CGPoint(x: -154, y: 0), control: CGPoint(x: 0, y: 176)); lips.closeSubpath()
            silhouette(lips, in: &c)
            cutout(Path(ellipseIn: CGRect(x: -99, y: -5, width: 198, height: 32 + t * 29)), in: &c)
            stroke([CGPoint(x: -75, y: 62), CGPoint(x: -40, y: 71)], in: &c, color: paper, width: 9)
        case .sleep:
            // Closed eyelids and a crescent: sleep without a furniture pictogram.
            silhouette(Path(roundedRect: CGRect(x: -148, y: -67, width: 296, height: 175), cornerRadius: 68), in: &c)
            for x in [-68.0, 68] {
                var lid = Path(); lid.move(to: CGPoint(x: x - 35, y: 0))
                lid.addQuadCurve(to: CGPoint(x: x + 35, y: 0), control: CGPoint(x: x, y: 35))
                c.stroke(lid, with: .color(ink), style: StrokeStyle(lineWidth: 11, lineCap: .round))
            }
            var moon = disc(87, -112, 38); moon = moon.subtracting(disc(103, -129, 34))
            c.fill(moon, with: .color(paper))
        case .crown:
            silhouette(polygon([(-142, -75), (-64, -17), (0, -137), (64, -17), (142, -75), (110, 116), (-110, 116)]), in: &c)
            stroke([CGPoint(x: -99, y: 81), CGPoint(x: 99, y: 81)], in: &c, color: paper, width: 13)
            c.fill(disc(0, 18, 19), with: .color(paper))
        case .diamond:
            c.rotate(by: .degrees(-4 + t * 8))
            silhouette(polygon([(-149, -43), (-81, -119), (81, -119), (149, -43), (0, 151)]), in: &c)
            for points in [[(-149.0, -43.0), (149, -43)], [(-81, -119), (-54, -43), (0, 151)], [(81, -119), (54, -43), (0, 151)], [(-54, -43), (0, -119), (54, -43)]] {
                stroke(points.map { CGPoint(x: $0.0, y: $0.1) }, in: &c, color: paper, width: 6)
            }
        case .money:
            for i in (0..<3).reversed() {
                var note = c; note.translateBy(x: Double(i) * 11 - 11, y: Double(i) * -24 + 24)
                silhouette(Path(roundedRect: CGRect(x: -144, y: -66, width: 288, height: 154), cornerRadius: 14), in: &note)
                note.stroke(Path(roundedRect: CGRect(x: -124, y: -47, width: 248, height: 116), cornerRadius: 15), with: .color(paper), style: StrokeStyle(lineWidth: 5))
                note.fill(disc(0, 9, 38), with: .color(paper))
                stroke([CGPoint(x: -8, y: -9), CGPoint(x: 8, y: 26)], in: &note, color: accent, width: 13)
            }
        case .key:
            c.rotate(by: .degrees(-33 + t * 7))
            silhouette(disc(-74, 0, 73), in: &c)
            cutout(disc(-74, 0, 31), in: &c)
            silhouette(Path(roundedRect: CGRect(x: -14, y: -19, width: 169, height: 38), cornerRadius: 10), in: &c)
            for x in [85.0, 126] { silhouette(Path(CGRect(x: x, y: 0, width: 23, height: 56)), in: &c) }
        case .door:
            silhouette(Path(roundedRect: CGRect(x: -118, y: -157, width: 236, height: 314), cornerRadius: 12), in: &c)
            cutout(Path(CGRect(x: -94, y: -130, width: 188, height: 287)), in: &c)
            let opening = 32 + t * 22
            c.fill(polygon([(-94, -130), (opening, -107), (opening, 127), (-94, 157)]), with: .color(paper))
            c.fill(disc(opening - 23, 14, 7), with: surface)
        case .chain:
            c.rotate(by: .degrees(-35))
            for x in [-69.0, 69] {
                let link = Path(roundedRect: CGRect(x: x - 93, y: -57, width: 186, height: 114), cornerRadius: 57)
                c.stroke(link, with: surface, style: StrokeStyle(lineWidth: 23))
            }
            stroke([CGPoint(x: -12, y: -57), CGPoint(x: 13, y: -57)], in: &c, color: paper, width: 23)
        case .compass:
            silhouette(disc(0, 0, 143), in: &c)
            cutout(disc(0, 0, 118), in: &c)
            for i in 0..<8 {
                var tick = c; tick.rotate(by: .degrees(Double(i) * 45))
                stroke([CGPoint(x: 0, y: -97), CGPoint(x: 0, y: -82)], in: &tick, color: paper, width: 5)
            }
            c.rotate(by: .degrees(28 - t * 16))
            c.fill(polygon([(0, -89), (31, 0), (0, 89), (-31, 0)]), with: .color(paper))
            c.fill(polygon([(0, -89), (31, 0), (-31, 0)]), with: surface)
            cutout(disc(0, 0, 10), in: &c)
        case .plane:
            c.rotate(by: .degrees(-17 + t * 7))
            silhouette(polygon([(-164, 12), (149, -106), (46, 149), (4, 50), (-164, 12)]), in: &c)
            c.fill(polygon([(-118, 14), (115, -78), (4, 50), (-7, 94), (-24, 38)]), with: .color(paper))
        case .boat:
            c.rotate(by: .degrees(-3 + t * 6))
            silhouette(polygon([(-151, 70), (151, 70), (101, 135), (-103, 135)]), in: &c)
            silhouette(polygon([(-13, -159), (-13, 45), (-138, 45)]), in: &c)
            c.fill(polygon([(9, -122), (135, 45), (9, 45)]), with: .color(paper))
            stroke([CGPoint(x: 0, y: -157), CGPoint(x: 0, y: 70)], in: &c, color: ink, width: 8)
        case .car:
            var body = Path(roundedRect: CGRect(x: -158, y: -16, width: 316, height: 98), cornerRadius: 24)
            body.addPath(polygon([(-112, 0), (-65, -84), (71, -84), (117, 0)]))
            silhouette(body, in: &c)
            c.fill(polygon([(-83, -16), (-51, -65), (-8, -65), (-8, -16)]), with: .color(paper))
            c.fill(polygon([(8, -65), (56, -65), (89, -16), (8, -16)]), with: .color(paper))
            for x in [-92.0, 92] {
                cutout(disc(x, 76, 37), in: &c)
                c.fill(disc(x, 76, 18), with: .color(paper))
            }
        case .train:
            silhouette(Path(roundedRect: CGRect(x: -106, y: -146, width: 212, height: 263), cornerRadius: 37), in: &c)
            c.fill(Path(roundedRect: CGRect(x: -76, y: -102, width: 152, height: 86), cornerRadius: 14), with: .color(paper))
            stroke([CGPoint(x: 0, y: -98), CGPoint(x: 0, y: -20)], in: &c, color: accent, width: 9)
            for x in [-59.0, 59] { c.fill(disc(x, 61, 17), with: .color(paper)) }
            for side in [-1.0, 1.0] {
                stroke([CGPoint(x: side * 46, y: 125), CGPoint(x: side * 78, y: 156)], in: &c, color: paper, width: 9)
            }
        case .camera:
            var camera = Path(roundedRect: CGRect(x: -151, y: -86, width: 302, height: 212), cornerRadius: 27)
            camera.addRoundedRect(in: CGRect(x: -71, y: -125, width: 117, height: 69), cornerSize: CGSize(width: 12, height: 12))
            silhouette(camera, in: &c)
            cutout(disc(0, 20, 79), in: &c); c.fill(disc(0, 20, 57), with: .color(paper)); c.fill(disc(0, 20, 35), with: surface)
            c.fill(disc(-10, 6, 11), with: .color(paper))
            c.fill(Path(roundedRect: CGRect(x: 88, y: -55, width: 34, height: 18), cornerRadius: 5), with: .color(paper))
        case .book:
            for side in [-1.0, 1.0] {
                var page = c; page.scaleBy(x: side, y: 1)
                silhouette(polygon([(0, -97), (137, -128), (137, 118), (0, 147)]), in: &page)
                for y in [-50.0, -12, 26, 64] {
                    stroke([CGPoint(x: 27, y: y), CGPoint(x: 105, y: y - 19)], in: &page, color: paper, width: 7)
                }
            }
            stroke([CGPoint(x: 0, y: -94), CGPoint(x: 0, y: 147)], in: &c, color: ink, width: 9)
        case .letter:
            c.rotate(by: .degrees(-5 + t * 6))
            silhouette(Path(roundedRect: CGRect(x: -153, y: -101, width: 306, height: 213), cornerRadius: 17), in: &c)
            stroke([CGPoint(x: -133, y: -82), CGPoint(x: 0, y: 13), CGPoint(x: 133, y: -82)], in: &c, color: paper, width: 9)
            stroke([CGPoint(x: -134, y: 92), CGPoint(x: -54, y: 21)], in: &c, color: paper.opacity(0.7), width: 6)
            stroke([CGPoint(x: 134, y: 92), CGPoint(x: 54, y: 21)], in: &c, color: paper.opacity(0.7), width: 6)
            cutout(disc(0, 18, 21), in: &c)
        case .drink:
            var glass = Path(); glass.move(to: CGPoint(x: -105, y: -150)); glass.addLine(to: CGPoint(x: 105, y: -150))
            glass.addCurve(to: CGPoint(x: 0, y: 48), control1: CGPoint(x: 108, y: -15), control2: CGPoint(x: 102, y: 48))
            glass.addCurve(to: CGPoint(x: -105, y: -150), control1: CGPoint(x: -102, y: 48), control2: CGPoint(x: -108, y: -15)); glass.closeSubpath()
            silhouette(glass, in: &c)
            c.fill(Path(CGRect(x: -100, y: -143, width: 200, height: 42)).intersection(glass), with: .color(paper))
            stroke([CGPoint(x: 0, y: 42), CGPoint(x: 0, y: 143)], in: &c, color: accent, width: 17)
            stroke([CGPoint(x: -75, y: 146), CGPoint(x: 75, y: 146)], in: &c, color: paper, width: 15)
        case .celebration:
            c.rotate(by: .degrees(-28))
            silhouette(polygon([(-85, 148), (-131, -12), (93, -12)]), in: &c)
            stroke([CGPoint(x: -103, y: 55), CGPoint(x: 10, y: 55)], in: &c, color: paper, width: 17)
            for (x, y, rotation) in [(-82.0, -115.0, -20.0), (5, -139, 15), (104, -101, 35), (138, -15, -12)] {
                var confetti = c; confetti.translateBy(x: x, y: y - t * 12); confetti.rotate(by: .degrees(rotation))
                confetti.fill(Path(roundedRect: CGRect(x: -11, y: -18, width: 22, height: 36), cornerRadius: 5), with: .color(paper))
            }
        case .mirror:
            silhouette(Path(roundedRect: CGRect(x: -104, y: -158, width: 208, height: 272), cornerRadius: 98), in: &c)
            cutout(Path(roundedRect: CGRect(x: -81, y: -136, width: 162, height: 226), cornerRadius: 78), in: &c)
            stroke([CGPoint(x: -53, y: -16), CGPoint(x: 36, y: -105)], in: &c, color: paper, width: 13)
            stroke([CGPoint(x: -31, y: 30), CGPoint(x: 47, y: -48)], in: &c, color: paper.opacity(0.55), width: 7)
            stroke([CGPoint(x: 0, y: 115), CGPoint(x: 0, y: 151)], in: &c, color: accent, width: 25)
            stroke([CGPoint(x: -54, y: 156), CGPoint(x: 54, y: 156)], in: &c, color: paper, width: 11)
        case .infinity:
            var loop = Path(); loop.move(to: .zero)
            loop.addCurve(to: .zero, control1: CGPoint(x: -210, y: -237), control2: CGPoint(x: -210, y: 237))
            loop.addCurve(to: .zero, control1: CGPoint(x: 210, y: -237), control2: CGPoint(x: 210, y: 237))
            c.stroke(loop, with: surface, style: StrokeStyle(lineWidth: 25, lineCap: .round))
            let u = 0.2 + t * 0.6
            c.fill(disc(-630 * u * (1 - u), -711 * u * (1 - u) * (1 - 2 * u), 12), with: .color(paper))
        default: drawExpandedMotif(motif, in: &c, t: t)
        }
    }
}

/// Fixed authoring corrections measured from native v7 artwork; never recenter a moving frame.
enum VisualArtworkOptics {
    struct Profile: Sendable { let scale: CGFloat; let x: CGFloat; let y: CGFloat }
    static let profiles: [VisualMotif: Profile] = [
        .affection: Profile(scale: 0.998, x: 0.25, y: -4.56),
        .flight: Profile(scale: 0.941, x: -11.26, y: -13.00),
        .journey: Profile(scale: 1.002, x: 0.25, y: -1.98),
        .time: Profile(scale: 0.992, x: 0.21, y: 0.03),
        .rain: Profile(scale: 1.093, x: 0.17, y: 4.44),
        .ocean: Profile(scale: 0.902, x: 0.13, y: 13.00),
        .night: Profile(scale: 1.092, x: -13.00, y: 5.31),
        .light: Profile(scale: 0.949, x: 0.25, y: 0.25),
        .flame: Profile(scale: 0.884, x: -6.01, y: -8.82),
        .bloom: Profile(scale: 0.947, x: 0.25, y: 0.25),
        .connection: Profile(scale: 1.026, x: -0.82, y: 13.00),
        .home: Profile(scale: 0.944, x: 0.25, y: 0.76),
        .eye: Profile(scale: 0.930, x: 1.05, y: 0.34),
        .music: Profile(scale: 0.998, x: -3.88, y: 0.25),
        .fracture: Profile(scale: 0.998, x: 0.28, y: -4.34),
        .memory: Profile(scale: 0.925, x: -13.00, y: 13.00),
        .together: Profile(scale: 1.042, x: 0.25, y: 0.25),
        .distance: Profile(scale: 0.879, x: 0.25, y: 0.25),
        .freedom: Profile(scale: 1.021, x: 3.42, y: 0.46),
        .hope: Profile(scale: 0.860, x: 0.25, y: -8.58),
        .tension: Profile(scale: 0.932, x: 0.25, y: 0.25),
        .silence: Profile(scale: 1.099, x: 0.25, y: 0.25),
        .city: Profile(scale: 0.995, x: -1.21, y: -1.35),
        .mountain: Profile(scale: 0.860, x: -3.24, y: 1.12),
        .forest: Profile(scale: 0.860, x: -3.14, y: 4.55),
        .earth: Profile(scale: 0.995, x: 0.25, y: 0.25),
        .stars: Profile(scale: 0.934, x: 1.38, y: 6.14),
        .snow: Profile(scale: 1.005, x: 0.25, y: 0.25),
        .wind: Profile(scale: 0.987, x: 5.55, y: 13.00),
        .lightning: Profile(scale: 0.901, x: 0.05, y: 3.15),
        .butterfly: Profile(scale: 0.884, x: 0.25, y: 4.85),
        .feather: Profile(scale: 0.925, x: 11.46, y: 0.21),
        .hand: Profile(scale: 0.969, x: 13.00, y: 8.32),
        .smile: Profile(scale: 1.056, x: 0.25, y: 0.13),
        .voice: Profile(scale: 0.876, x: 0.25, y: -5.87),
        .sleep: Profile(scale: 0.995, x: -0.44, y: 13.00),
        .crown: Profile(scale: 1.041, x: 0.25, y: 3.77),
        .diamond: Profile(scale: 0.969, x: 0.68, y: -9.03),
        .money: Profile(scale: 0.950, x: 0.25, y: -10.75),
        .key: Profile(scale: 1.008, x: -5.42, y: -10.27),
        .door: Profile(scale: 0.938, x: 3.89, y: 1.37),
        .chain: Profile(scale: 1.005, x: 0.32, y: 0.33),
        .compass: Profile(scale: 1.150, x: 0.25, y: 0.25),
        .plane: Profile(scale: 1.080, x: 11.07, y: 2.85),
        .boat: Profile(scale: 0.992, x: 0.69, y: 2.71),
        .car: Profile(scale: 0.890, x: 0.08, y: -5.41),
        .train: Profile(scale: 0.961, x: 0.25, y: -3.19),
        .camera: Profile(scale: 0.975, x: 0.44, y: -2.22),
        .book: Profile(scale: 1.075, x: 0.25, y: -9.05),
        .letter: Profile(scale: 0.939, x: 0.01, y: -5.20),
        .drink: Profile(scale: 0.970, x: 0.25, y: 7.10),
        .celebration: Profile(scale: 0.939, x: 10.16, y: -9.50),
        .mirror: Profile(scale: 0.966, x: 0.33, y: -0.71),
        .infinity: Profile(scale: 0.860, x: 0.26, y: 0.25),
        .tears: Profile(scale: 1.067, x: 4.13, y: -13.00),
        .dream: Profile(scale: 0.932, x: 0.42, y: 8.50),
        .dance: Profile(scale: 0.973, x: 0.29, y: 3.34),
        .storm: Profile(scale: 1.047, x: -0.66, y: 2.20),
        .river: Profile(scale: 0.883, x: -10.84, y: 0.20),
        .smoke: Profile(scale: 0.860, x: -2.17, y: -0.28),
        .shadow: Profile(scale: 1.005, x: -13.00, y: -5.43),
        .fall: Profile(scale: 1.140, x: 3.45, y: -3.09),
        .touch: Profile(scale: 0.860, x: 0.26, y: -13.00),
        .window: Profile(scale: 1.018, x: -1.32, y: 2.04),
        .longing: Profile(scale: 1.150, x: 0.25, y: 0.25),
        .devotion: Profile(scale: 1.021, x: 0.25, y: 0.25),
        .trust: Profile(scale: 1.107, x: 0.25, y: 3.23),
        .betrayal: Profile(scale: 0.939, x: 0.25, y: -3.89),
        .healing: Profile(scale: 1.095, x: 0.25, y: 0.25),
        .courage: Profile(scale: 0.987, x: 0.25, y: 1.09),
        .surrender: Profile(scale: 0.906, x: 0.25, y: 0.24),
        .desire: Profile(scale: 1.063, x: 0.25, y: 1.80),
        .regret: Profile(scale: 1.113, x: 6.99, y: -4.07),
        .patience: Profile(scale: 1.107, x: 0.25, y: -1.70),
        .promise: Profile(scale: 1.090, x: 0.25, y: 0.49),
        .gratitude: Profile(scale: 1.065, x: -1.55, y: 7.45),
        .anger: Profile(scale: 1.008, x: -0.97, y: 0.51),
        .sadness: Profile(scale: 1.117, x: 0.25, y: -13.00),
        .confusion: Profile(scale: 1.080, x: 2.87, y: 4.03),
        .discovery: Profile(scale: 1.053, x: 0.25, y: 0.25),
        .sunrise: Profile(scale: 1.002, x: 0.25, y: 2.21),
        .sunset: Profile(scale: 0.950, x: 0.25, y: -13.00),
        .desert: Profile(scale: 1.002, x: -2.13, y: -11.49),
        .island: Profile(scale: 1.015, x: 0.86, y: -0.70),
        .garden: Profile(scale: 1.078, x: -2.70, y: -3.80),
        .seed: Profile(scale: 1.087, x: 0.25, y: -8.76),
        .roots: Profile(scale: 1.013, x: 0.25, y: 0.31),
        .rainbow: Profile(scale: 0.941, x: 0.25, y: 4.42),
        .eclipse: Profile(scale: 1.078, x: 10.35, y: -8.70),
        .comet: Profile(scale: 1.015, x: 11.16, y: -13.00),
        .cloud: Profile(scale: 0.988, x: -3.94, y: 13.00),
        .horizon: Profile(scale: 0.941, x: 0.54, y: -7.43),
        .stone: Profile(scale: 1.054, x: 2.49, y: -5.78),
        .pearl: Profile(scale: 0.961, x: 0.25, y: 12.95),
        .fruit: Profile(scale: 0.980, x: -0.40, y: -3.64),
        .wolf: Profile(scale: 1.033, x: 0.25, y: -4.12),
        .bridge: Profile(scale: 1.015, x: 0.25, y: -5.24),
        .stairs: Profile(scale: 1.071, x: 1.01, y: -6.47),
        .ladder: Profile(scale: 0.919, x: 0.25, y: 0.25),
        .cage: Profile(scale: 1.032, x: 0.25, y: 0.04),
        .anchor: Profile(scale: 1.018, x: 0.25, y: -13.00),
        .rope: Profile(scale: 1.033, x: -0.46, y: -4.54),
        .thread: Profile(scale: 0.993, x: -11.85, y: 1.12),
        .needle: Profile(scale: 0.938, x: -1.46, y: -13.00),
        .mask: Profile(scale: 1.030, x: 0.25, y: -13.00),
        .candle: Profile(scale: 0.929, x: 0.27, y: 5.62),
        .lantern: Profile(scale: 1.150, x: 0.25, y: -13.00),
        .balloon: Profile(scale: 0.942, x: 0.25, y: 3.34),
        .umbrella: Profile(scale: 1.021, x: -0.14, y: -1.36),
        .guitar: Profile(scale: 1.035, x: 11.10, y: -2.11),
        .vinyl: Profile(scale: 1.002, x: 0.25, y: 0.25),
        .hourglass: Profile(scale: 0.950, x: 0.25, y: -1.33),
        .signatureAperture: Profile(scale: 1.037, x: 0.25, y: 0.25),
        .signatureRosette: Profile(scale: 0.969, x: 0.25, y: 0.25),
        .signatureBraid: Profile(scale: 0.938, x: 0.25, y: 0.25),
        .signatureFold: Profile(scale: 1.002, x: 13.00, y: -8.19),
        .signaturePrism: Profile(scale: 0.995, x: -13.00, y: -5.42),
        .signatureRipple: Profile(scale: 0.936, x: 7.64, y: -1.07),
        .signatureSpiral: Profile(scale: 1.150, x: -4.00, y: -13.00),
        .signatureLattice: Profile(scale: 1.046, x: 0.25, y: 0.22),
        .signatureBalance: Profile(scale: 1.138, x: 0.25, y: 0.25),
        .signatureRibbon: Profile(scale: 1.020, x: 0.79, y: -9.98),
        .signatureOrbitals: Profile(scale: 0.989, x: 0.25, y: 0.25),
        .signatureMonolith: Profile(scale: 0.914, x: -4.15, y: -1.10),
        .signatureFacets: Profile(scale: 0.975, x: 0.25, y: 0.25),
        .signaturePendulum: Profile(scale: 1.140, x: -3.82, y: -10.85),
        .signatureFan: Profile(scale: 0.923, x: 5.92, y: 13.00),
        .signatureHelix: Profile(scale: 0.890, x: -5.55, y: -1.80),
        .cosmos: Profile(scale: 1.078, x: -3.99, y: 6.04),
        .nebula: Profile(scale: 1.083, x: 3.51, y: -0.48),
        .constellation: Profile(scale: 1.150, x: 8.35, y: 7.61),
        .aurora: Profile(scale: 1.117, x: 3.84, y: -13.00),
        .stardust: Profile(scale: 1.000, x: 0.00, y: 0.00),
        .supernova: Profile(scale: 1.021, x: -0.55, y: 3.05),
        .satellite: Profile(scale: 1.032, x: 0.25, y: 0.25),
        .telescope: Profile(scale: 1.075, x: -0.17, y: -13.00),
        .solarSystem: Profile(scale: 0.995, x: -0.13, y: 0.15),
        .crescent: Profile(scale: 1.099, x: 13.00, y: -9.30),
        .orbit: Profile(scale: 1.015, x: 0.15, y: -0.27),
        .blackHole: Profile(scale: 1.042, x: 0.21, y: 0.09),
        .gravity: Profile(scale: 1.082, x: 0.32, y: -13.00),
        .rocket: Profile(scale: 0.992, x: 0.25, y: -7.08),
        .asteroid: Profile(scale: 1.077, x: -3.28, y: 0.99),
        .zodiac: Profile(scale: 1.071, x: 0.25, y: 0.25),
        .beach: Profile(scale: 0.903, x: -1.61, y: -13.00),
        .coast: Profile(scale: 1.101, x: 13.00, y: -3.36),
        .cliff: Profile(scale: 1.087, x: 13.00, y: -5.17),
        .valley: Profile(scale: 0.978, x: 1.71, y: -13.00),
        .canyon: Profile(scale: 1.037, x: 0.23, y: -2.35),
        .cave: Profile(scale: 1.078, x: 0.02, y: -6.75),
        .meadow: Profile(scale: 1.071, x: 0.98, y: -13.00),
        .field: Profile(scale: 1.023, x: 0.25, y: -9.25),
        .waterfall: Profile(scale: 1.005, x: 0.77, y: -5.57),
        .lake: Profile(scale: 0.975, x: 0.25, y: -13.00),
        .pond: Profile(scale: 1.059, x: 1.45, y: 5.44),
        .volcano: Profile(scale: 1.049, x: 0.20, y: 0.49),
        .glacier: Profile(scale: 0.997, x: 2.04, y: -1.27),
        .prairie: Profile(scale: 1.086, x: 0.43, y: -13.00),
        .oasis: Profile(scale: 1.075, x: -2.18, y: 2.77),
        .marsh: Profile(scale: 0.964, x: -0.89, y: 5.02),
        .lily: Profile(scale: 1.042, x: 0.25, y: 0.24),
        .lotus: Profile(scale: 1.075, x: 0.25, y: 7.46),
        .daisy: Profile(scale: 1.056, x: 0.25, y: 0.25),
        .tulip: Profile(scale: 1.084, x: -2.30, y: 2.87),
        .sunflower: Profile(scale: 1.037, x: 0.85, y: 1.06),
        .orchid: Profile(scale: 1.079, x: 0.25, y: 7.66),
        .jasmine: Profile(scale: 1.086, x: -1.35, y: 10.27),
        .lavender: Profile(scale: 1.093, x: 0.23, y: -2.88),
        .vine: Profile(scale: 1.099, x: 6.49, y: 0.34),
        .ivy: Profile(scale: 1.088, x: 10.19, y: -13.00),
        .thorn: Profile(scale: 1.065, x: 13.00, y: 2.36),
        .petal: Profile(scale: 1.041, x: 0.25, y: 0.25),
        .branch: Profile(scale: 1.025, x: 7.95, y: -0.42),
        .moss: Profile(scale: 1.037, x: 0.43, y: -13.00),
        .fern: Profile(scale: 1.037, x: 0.25, y: -5.27),
        .cactus: Profile(scale: 1.117, x: -0.23, y: 3.98),
        .lion: Profile(scale: 1.016, x: 3.32, y: -4.02),
        .tiger: Profile(scale: 1.077, x: 0.25, y: -0.24),
        .fox: Profile(scale: 1.019, x: -11.14, y: -5.93),
        .deer: Profile(scale: 1.062, x: -13.00, y: -2.13),
        .rabbit: Profile(scale: 1.090, x: -0.09, y: -2.54),
        .horse: Profile(scale: 1.014, x: -8.41, y: -6.56),
        .elephant: Profile(scale: 1.146, x: 10.19, y: -13.00),
        .cat: Profile(scale: 1.137, x: 13.00, y: -13.00),
        .dog: Profile(scale: 1.150, x: -11.68, y: -13.00),
        .snake: Profile(scale: 1.097, x: -13.00, y: -13.00),
        .fish: Profile(scale: 1.060, x: -1.46, y: 3.93),
        .dolphin: Profile(scale: 1.063, x: 2.57, y: -4.40),
        .whale: Profile(scale: 1.032, x: -2.29, y: 3.60),
        .swan: Profile(scale: 1.113, x: -7.64, y: -12.68),
        .eagle: Profile(scale: 1.002, x: -1.76, y: -7.88),
        .owl: Profile(scale: 1.077, x: 0.25, y: -4.89),
        .sandcastle: Profile(scale: 1.059, x: 0.25, y: -3.60),
        .frost: Profile(scale: 1.008, x: 0.25, y: 0.25),
        .hail: Profile(scale: 1.150, x: 0.25, y: 1.33),
        .mist: Profile(scale: 0.920, x: 0.02, y: 13.00),
        .fog: Profile(scale: 1.082, x: -4.46, y: 3.85),
        .dew: Profile(scale: 1.030, x: 0.25, y: 0.25),
        .spark: Profile(scale: 0.998, x: -0.01, y: 0.44),
        .ember: Profile(scale: 1.087, x: -0.84, y: -13.00),
        .ash: Profile(scale: 1.097, x: -0.93, y: 3.77),
        .dust: Profile(scale: 1.117, x: 0.26, y: -6.27),
        .crystal: Profile(scale: 1.003, x: -2.68, y: 2.05),
        .marble: Profile(scale: 1.023, x: 0.21, y: 0.23),
        .glass: Profile(scale: 1.150, x: 0.22, y: 6.08),
        .steel: Profile(scale: 1.107, x: 0.25, y: 0.25),
        .rust: Profile(scale: 1.059, x: 0.25, y: 0.54),
        .clay: Profile(scale: 1.044, x: 0.25, y: -13.00),
        .morning: Profile(scale: 0.978, x: 0.25, y: 13.00),
        .evening: Profile(scale: 1.015, x: 10.53, y: -2.41),
        .midday: Profile(scale: 1.015, x: 0.25, y: 0.25),
        .midwinter: Profile(scale: 1.133, x: 0.25, y: -12.25),
        .spring: Profile(scale: 1.016, x: -0.95, y: 10.38),
        .summer: Profile(scale: 1.039, x: 0.25, y: -3.61),
        .autumn: Profile(scale: 1.150, x: 13.00, y: 2.65),
        .season: Profile(scale: 1.059, x: 0.25, y: 0.25),
        .calendar: Profile(scale: 1.009, x: 0.25, y: 3.20),
        .weekend: Profile(scale: 1.037, x: 0.25, y: -1.20),
        .tomorrow: Profile(scale: 1.150, x: 0.84, y: 1.85),
        .yesterday: Profile(scale: 1.150, x: -0.45, y: 1.70),
        .anniversary: Profile(scale: 1.150, x: 0.25, y: -8.37),
        .deadline: Profile(scale: 1.117, x: -0.09, y: -0.64),
        .countdown: Profile(scale: 1.056, x: -4.91, y: -2.62),
        .age: Profile(scale: 1.123, x: -5.49, y: -13.00),
        .face: Profile(scale: 1.026, x: -1.56, y: -2.75),
        .shoulder: Profile(scale: 1.016, x: 0.25, y: -5.33),
        .foot: Profile(scale: 0.997, x: 4.99, y: -3.66),
        .footprint: Profile(scale: 1.051, x: -3.29, y: 9.91),
        .skin: Profile(scale: 1.023, x: 0.25, y: 0.25),
        .blood: Profile(scale: 1.054, x: 0.25, y: 1.07),
        .breath: Profile(scale: 1.035, x: 0.25, y: 8.04),
        .heartbeat: Profile(scale: 1.112, x: 0.25, y: -13.00),
        .pulse: Profile(scale: 1.023, x: 0.34, y: -0.56),
        .blush: Profile(scale: 1.019, x: 0.25, y: 4.00),
        .hair: Profile(scale: 1.003, x: 0.30, y: 4.92),
        .backbone: Profile(scale: 1.113, x: 0.25, y: 0.31),
        .bones: Profile(scale: 1.015, x: 0.25, y: 0.25),
        .scar: Profile(scale: 1.099, x: 0.19, y: -3.83),
        .fingerprint: Profile(scale: 1.056, x: -0.83, y: 3.41),
        .fist: Profile(scale: 1.107, x: 7.06, y: 9.00),
        .child: Profile(scale: 1.082, x: 0.25, y: -8.28),
        .mother: Profile(scale: 1.081, x: 1.03, y: -6.94),
        .father: Profile(scale: 1.023, x: 13.00, y: -7.47),
        .family: Profile(scale: 0.995, x: 0.25, y: -13.00),
        .friend: Profile(scale: 1.133, x: 0.25, y: -9.43),
        .stranger: Profile(scale: 1.093, x: 0.25, y: -7.70),
        .hero: Profile(scale: 1.131, x: -0.89, y: -8.16),
        .soldier: Profile(scale: 1.097, x: 0.27, y: -5.77),
        .angel: Profile(scale: 1.016, x: 0.25, y: 6.64),
        .devil: Profile(scale: 1.067, x: 0.25, y: 0.95),
        .ghost: Profile(scale: 1.107, x: 0.46, y: -2.88),
        .statue: Profile(scale: 1.052, x: 0.25, y: -5.74),
        .couple: Profile(scale: 1.124, x: 0.25, y: -4.51),
        .crowd: Profile(scale: 0.988, x: 0.25, y: -11.14),
        .pilgrim: Profile(scale: 1.042, x: -5.80, y: -3.78),
        .guardian: Profile(scale: 1.041, x: 0.25, y: 0.75),
        .castle: Profile(scale: 1.016, x: 0.25, y: 1.78),
        .tower: Profile(scale: 0.985, x: -0.16, y: -4.36),
        .roof: Profile(scale: 1.008, x: 0.20, y: -10.41),
        .wall: Profile(scale: 1.023, x: 0.25, y: -0.15),
        .fence: Profile(scale: 0.956, x: 0.25, y: 3.19),
        .balcony: Profile(scale: 1.005, x: 0.25, y: -10.74),
        .tunnel: Profile(scale: 1.071, x: 0.25, y: 2.61),
        .arch: Profile(scale: 0.973, x: 0.25, y: 6.62),
        .temple: Profile(scale: 1.078, x: 0.25, y: -5.92),
        .church: Profile(scale: 1.063, x: 0.25, y: 1.03),
        .mosque: Profile(scale: 1.009, x: 0.25, y: -0.48),
        .palace: Profile(scale: 1.058, x: 0.25, y: -4.87),
        .cabin: Profile(scale: 1.030, x: 0.25, y: -3.91),
        .lighthouse: Profile(scale: 0.989, x: 0.25, y: -1.10),
        .ruin: Profile(scale: 1.059, x: 0.62, y: -8.73),
        .courtyard: Profile(scale: 1.023, x: 0.25, y: 0.25),
        .street: Profile(scale: 1.037, x: 0.25, y: -10.36),
        .path: Profile(scale: 1.109, x: 13.00, y: 0.53),
        .crossroads: Profile(scale: 1.009, x: 0.25, y: 0.25),
        .railroad: Profile(scale: 1.039, x: 0.25, y: -3.36),
        .bus: Profile(scale: 1.059, x: 0.25, y: -13.00),
        .bicycle: Profile(scale: 0.979, x: -0.13, y: -13.00),
        .motorcycle: Profile(scale: 1.011, x: -1.24, y: -13.00),
        .truck: Profile(scale: 1.009, x: 3.89, y: -13.00),
        .submarine: Profile(scale: 1.002, x: -0.24, y: 1.85),
        .harbor: Profile(scale: 1.023, x: 0.25, y: -6.42),
        .dock: Profile(scale: 0.982, x: 0.66, y: -13.00),
        .suitcase: Profile(scale: 1.065, x: 0.25, y: -3.97),
        .map: Profile(scale: 1.037, x: 0.16, y: -1.24),
        .ticket: Profile(scale: 0.995, x: 0.25, y: 0.25),
        .wheel: Profile(scale: 0.995, x: 0.25, y: 0.23),
        .trail: Profile(scale: 1.018, x: 10.91, y: -3.93),
        .lock: Profile(scale: 1.017, x: 0.25, y: -2.18),
        .locket: Profile(scale: 1.133, x: 0.25, y: -8.65),
        .ring: Profile(scale: 1.078, x: 0.25, y: 13.00),
        .bracelet: Profile(scale: 0.983, x: 0.44, y: 1.75),
        .necklace: Profile(scale: 1.028, x: 0.25, y: -4.91),
        .ribbon: Profile(scale: 0.992, x: 9.62, y: -6.18),
        .bow: Profile(scale: 0.998, x: 3.49, y: 0.25),
        .knot: Profile(scale: 1.033, x: 0.31, y: 0.22),
        .scissors: Profile(scale: 1.054, x: 0.25, y: -8.62),
        .pen: Profile(scale: 1.150, x: -6.50, y: 1.05),
        .ink: Profile(scale: 1.067, x: 0.25, y: 6.26),
        .scroll: Profile(scale: 1.005, x: 0.27, y: 0.60),
        .diary: Profile(scale: 1.059, x: -6.44, y: 0.15),
        .stamp: Profile(scale: 1.002, x: 0.25, y: -0.11),
        .seal: Profile(scale: 1.093, x: 0.25, y: -10.58),
        .medal: Profile(scale: 1.048, x: 0.25, y: 0.10),
        .chair: Profile(scale: 1.002, x: 0.25, y: -2.38),
        .table: Profile(scale: 1.056, x: 0.25, y: -13.00),
        .bed: Profile(scale: 1.016, x: 0.25, y: -13.00),
        .pillow: Profile(scale: 1.059, x: 0.25, y: 0.18),
        .blanket: Profile(scale: 1.043, x: 0.03, y: 0.48),
        .curtain: Profile(scale: 0.938, x: 0.25, y: 13.00),
        .couch: Profile(scale: 0.988, x: 0.25, y: -1.80),
        .lamp: Profile(scale: 1.060, x: 0.25, y: 4.52),
        .chandelier: Profile(scale: 1.039, x: 0.25, y: 13.00),
        .cup: Profile(scale: 0.982, x: -10.56, y: -13.00),
        .teapot: Profile(scale: 0.959, x: -8.80, y: -13.00),
        .plate: Profile(scale: 1.086, x: 0.25, y: 0.25),
        .spoon: Profile(scale: 1.150, x: 11.24, y: 7.96),
        .fork: Profile(scale: 1.105, x: -11.58, y: 11.82),
        .bowl: Profile(scale: 1.023, x: 0.25, y: -13.00),
        .vase: Profile(scale: 1.079, x: 0.25, y: -6.62),
        .piano: Profile(scale: 1.030, x: 0.42, y: -10.38),
        .violin: Profile(scale: 1.010, x: -13.00, y: -13.00),
        .cello: Profile(scale: 0.962, x: 0.25, y: -11.61),
        .trumpet: Profile(scale: 1.041, x: -8.69, y: -8.82),
        .saxophone: Profile(scale: 1.076, x: 0.16, y: 7.05),
        .drum: Profile(scale: 1.052, x: 0.45, y: 13.00),
        .flute: Profile(scale: 1.150, x: 1.86, y: 1.46),
        .harp: Profile(scale: 1.123, x: -2.36, y: 3.70),
        .microphone: Profile(scale: 1.101, x: -12.87, y: 2.32),
        .headphones: Profile(scale: 1.071, x: 0.25, y: 13.00),
        .speaker: Profile(scale: 1.009, x: 0.25, y: 2.03),
        .radio: Profile(scale: 1.002, x: -2.60, y: -0.63),
        .cassette: Profile(scale: 1.016, x: 0.25, y: -2.23),
        .equalizer: Profile(scale: 0.973, x: -0.29, y: 13.00),
        .metronome: Profile(scale: 1.117, x: -0.40, y: -1.76),
        .concert: Profile(scale: 1.016, x: 0.25, y: -1.10),
        .resilience: Profile(scale: 1.069, x: 13.00, y: 2.38),
        .ambition: Profile(scale: 1.150, x: 5.79, y: -11.04),
        .pride: Profile(scale: 1.030, x: 0.25, y: -9.02),
        .shame: Profile(scale: 1.089, x: 2.09, y: -2.91),
        .envy: Profile(scale: 1.101, x: -9.60, y: 13.00),
        .jealousy: Profile(scale: 1.077, x: 0.25, y: -2.75),
        .peace: Profile(scale: 1.097, x: -9.78, y: -0.09),
        .chaos: Profile(scale: 1.015, x: -13.00, y: 3.04),
        .despair: Profile(scale: 1.097, x: 3.47, y: 0.25),
        .comfort: Profile(scale: 1.087, x: 0.25, y: -13.00),
        .forgiveness: Profile(scale: 0.959, x: 0.25, y: 0.25),
        .temptation: Profile(scale: 1.026, x: -6.29, y: 13.00),
        .obsession: Profile(scale: 0.969, x: 0.24, y: 0.39),
        .belonging: Profile(scale: 1.062, x: 0.25, y: -5.36),
        .goodbye: Profile(scale: 1.150, x: -13.00, y: -8.08),
        .reunion: Profile(scale: 0.958, x: 0.25, y: 0.25),
        .signatureCrescentWeave: Profile(scale: 0.952, x: 0.25, y: 0.25),
        .signatureEclipseGate: Profile(scale: 1.078, x: 0.25, y: 0.27),
        .signatureFoldedHalo: Profile(scale: 0.998, x: 0.06, y: 1.39),
        .signatureLoopKnot: Profile(scale: 1.023, x: 0.26, y: 0.25),
        .signatureLanternFold: Profile(scale: 0.995, x: 0.25, y: 0.29),
        .signatureRosetteCrown: Profile(scale: 1.009, x: 0.25, y: 6.25),
        .signatureSplitDisc: Profile(scale: 0.975, x: 0.25, y: 0.25),
        .signatureOffsetArches: Profile(scale: 1.082, x: 7.47, y: 3.46),
        .signatureWovenBands: Profile(scale: 1.002, x: 0.25, y: 0.25),
        .signatureCantilever: Profile(scale: 1.150, x: 1.02, y: -6.23),
        .signatureCrownFold: Profile(scale: 1.097, x: 0.25, y: -2.65),
        .signatureTessellation: Profile(scale: 1.150, x: 0.25, y: 0.25),
        .signatureCutPaper: Profile(scale: 1.099, x: 0.25, y: 0.25),
        .signatureBloomFan: Profile(scale: 0.884, x: 0.25, y: -5.00),
        .signatureStoneStack: Profile(scale: 1.052, x: 4.19, y: 4.23),
        .signatureSailFold: Profile(scale: 1.090, x: -4.77, y: -2.08),
        .signatureMobius: Profile(scale: 1.026, x: 0.25, y: 0.25),
        .signatureDoubleSpiral: Profile(scale: 1.046, x: 0.25, y: 0.25),
        .signatureLensStack: Profile(scale: 1.037, x: 0.25, y: -3.48),
        .signatureOrigami: Profile(scale: 1.021, x: 2.47, y: 0.18),
        .signatureOrbitalGate: Profile(scale: 1.002, x: 0.25, y: 0.25),
        .signatureRippleVessel: Profile(scale: 1.019, x: 0.25, y: -8.79),
        .signaturePetalWheel: Profile(scale: 1.018, x: 0.25, y: 0.25),
        .signatureRibbonSpool: Profile(scale: 1.087, x: -11.56, y: -0.55),
        .signaturePrismStack: Profile(scale: 1.121, x: 0.25, y: 0.25),
        .signatureDiamondWeave: Profile(scale: 1.028, x: 0.25, y: 0.25),
        .signatureSineSculpture: Profile(scale: 0.973, x: 0.25, y: 0.25),
        .signatureArchedFold: Profile(scale: 1.061, x: 0.02, y: 2.57),
        .signatureNestedVessels: Profile(scale: 1.129, x: 0.25, y: 13.00),
        .signatureSunburstFold: Profile(scale: 1.025, x: 0.25, y: 0.25),
        .signatureAngularWave: Profile(scale: 1.008, x: 0.25, y: -0.19),
        .signatureThreadOrbit: Profile(scale: 1.067, x: 0.26, y: 0.25),
    ]
}
