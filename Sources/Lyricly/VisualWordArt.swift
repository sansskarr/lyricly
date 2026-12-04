import SwiftUI
import AppKit

/// Small semantic companions to the lyric. Native artwork is credited as native;
/// subjects without an unambiguous mark remain expressive typography.
@MainActor enum VisualWordArt {
    enum Mark: Equatable {
        case symbol(String)
        case emoji(String)
    }

    static let symbols: [VisualMotif: String] = [
        .affection:"heart.fill", .flight:"bird", .journey:"road.lanes",
        .time:"clock", .rain:"cloud.rain", .ocean:"water.waves", .night:"moon.stars", .footprint:"shoeprints.fill",
        .light:"lightbulb", .flame:"flame", .connection:"phone", .home:"house",
        .eye:"eye", .music:"music.note", .together:"person.2",
        .freedom:"bird", .silence:"speaker.slash", .city:"building.2", .mountain:"mountain.2",
        .forest:"tree", .earth:"globe.americas", .stars:"sparkles", .snow:"snowflake",
        .wind:"wind", .lightning:"bolt", .hand:"hand.raised", .smile:"face.smiling",
        .voice:"waveform", .sleep:"zzz", .crown:"crown",
        .money:"banknote", .key:"key", .door:"door.left.hand.open", .chain:"link",
        .compass:"safari", .plane:"airplane", .boat:"sailboat", .car:"car",
        .train:"tram", .camera:"camera", .book:"book", .letter:"envelope",
        .drink:"wineglass", .celebration:"party.popper", .infinity:"infinity",
        .tears:"drop", .dance:"figure.dance", .storm:"cloud.bolt.rain", .river:"water.waves",
        .touch:"hand.point.up", .window:"window.vertical.closed", .healing:"bandage",
        .patience:"hourglass", .sunrise:"sunrise", .sunset:"sunset",
        .rainbow:"rainbow", .cloud:"cloud", .horizon:"sun.horizon", .stairs:"stairs",
        .balloon:"balloon", .umbrella:"umbrella", .guitar:"guitars", .vinyl:"opticaldisc",
        .hourglass:"hourglass", .constellation:"sparkles", .stardust:"sparkles",
        .crescent:"moon",
        .mist:"cloud.fog", .fog:"cloud.fog", .frost:"snowflake", .hail:"cloud.hail",
        .dew:"drop", .spark:"sparkles", .morning:"sunrise", .evening:"moon",
        .midday:"sun.max", .midwinter:"snowflake", .summer:"sun.max", .autumn:"leaf",
        .calendar:"calendar", .weekend:"calendar", .anniversary:"gift", .deadline:"calendar.badge.clock",
        .countdown:"timer", .blood:"drop.fill",
        .breath:"lungs", .heartbeat:"waveform.path.ecg", .pulse:"waveform.path.ecg",
        .fingerprint:"touchid", .child:"figure.child", .mother:"figure.and.child.holdinghands",
        .father:"figure.and.child.holdinghands", .family:"figure.2.and.child.holdinghands",
        .friend:"person.2", .stranger:"person", .couple:"person.2", .crowd:"person.3",
        .guardian:"checkmark.shield", .roof:"house", .cabin:"house", .street:"road.lanes",
        .crossroads:"arrow.triangle.branch", .bus:"bus", .bicycle:"bicycle", .motorcycle:"motorcycle",
        .truck:"truck.box", .suitcase:"suitcase", .map:"map", .ticket:"ticket",
        .lock:"lock", .scissors:"scissors", .pen:"pencil.tip", .scroll:"scroll",
        .diary:"book.closed", .medal:"medal", .chair:"chair", .table:"table.furniture",
        .bed:"bed.double", .couch:"sofa", .lamp:"lamp.desk", .chandelier:"chandelier",
        .cup:"cup.and.saucer", .fork:"fork.knife", .piano:"pianokeys",
        .microphone:"mic", .headphones:"headphones", .speaker:"hifispeaker",
        .radio:"radio", .equalizer:"slider.vertical.3",
        .metronome:"metronome", .concert:"music.mic", .goodbye:"hand.wave"
    ]

    static let emoji: [VisualMotif: String] = [
        .bloom:"🌸", .diamond:"💎", .teapot:"🫖", .seed:"🌱", .footprint:"👣", .butterfly:"🦋", .feather:"🪶", .fracture:"💔", .mirror:"🪞",
        .desert:"🏜️", .island:"🏝️", .fruit:"🍎", .wolf:"🐺",
        .anchor:"⚓", .thread:"🧵", .needle:"🪡", .candle:"🕯️", .telescope:"🔭",
        .rocket:"🚀", .beach:"🏖️", .volcano:"🌋", .lotus:"🪷", .daisy:"🌼",
        .tulip:"🌷", .sunflower:"🌻", .petal:"🌸", .cactus:"🌵",
        .lion:"🦁", .tiger:"🐯", .fox:"🦊", .deer:"🦌", .rabbit:"🐇", .horse:"🐎",
        .elephant:"🐘", .cat:"🐈", .dog:"🐕", .snake:"🐍", .fish:"🐟", .dolphin:"🐬",
        .whale:"🐋", .swan:"🦢", .eagle:"🦅", .owl:"🦉", .crystal:"💎",
        .foot:"🦶", .bones:"🦴", .fist:"✊", .ghost:"👻", .castle:"🏰",
        .temple:"🛕", .church:"⛪", .mosque:"🕌", .ring:"💍", .bow:"🏹",
        .knot:"🪢", .spoon:"🥄", .bowl:"🥣", .vase:"🏺", .violin:"🎻",
        .trumpet:"🎺", .saxophone:"🎷", .drum:"🥁", .flute:"🪈",
        .satellite:"🛰️", .comet:"☄️", .stone:"🪨", .ribbon:"🎀",
        .plate:"🍽️", .wall:"🧱", .devil:"😈", .angel:"👼", .mask:"🎭",
        .ladder:"🪜"
    ]

    // These exact-word refinements prevent broad category aliases changing the object.
    static let precise: [String: Mark] = {
        var result: [String:Mark] = [
        "daylight":.symbol("sun.max"), "chirag":.emoji("🪔"), "चिराग":.emoji("🪔"),
        "sun":.symbol("sun.max"), "sunlight":.symbol("sun.max"), "sunshine":.symbol("sun.max"),
        "सूरज":.symbol("sun.max"), "suraj":.symbol("sun.max"),
        "water":.symbol("drop"), "paani":.symbol("drop"), "pani":.symbol("drop"), "पानी":.symbol("drop"),
        "rose":.emoji("🌹"), "roses":.emoji("🌹"), "gulab":.emoji("🌹"), "गुलाब":.emoji("🌹"),
        "internet":.symbol("network"), "online":.symbol("network"), "connection":.symbol("network"),
        "message":.symbol("message"), "messages":.symbol("message"), "insta":.symbol("camera"),
        "tree":.symbol("tree"), "trees":.symbol("tree"), "leaf":.symbol("leaf"), "leaves":.symbol("leaf"),
        "पेड़":.symbol("tree"), "पत्ते":.symbol("leaf"),
        "cherry":.emoji("🍒"), "cherries":.emoji("🍒"), "apple":.emoji("🍎"), "apples":.emoji("🍎"),
        "bottle":.symbol("waterbottle"), "bottles":.symbol("waterbottle"), "champagne":.emoji("🍾"),
        "king":.symbol("crown"), "queen":.symbol("crown"), "lips":.emoji("👄"), "mouth":.emoji("👄")
        ]
        for entry in VisualLiteralLexicon.entries {
            guard let mark=entry.symbol.map(Mark.symbol) ?? entry.emoji.map(Mark.emoji) else { continue }
            for word in entry.words.split(separator:" ") { result[VisualCueScore.normalize(String(word))]=mark }
        }
        return result
    }()

    static func mark(for cue: VisualCue, words: [String]) -> Mark? {
        guard !cue.motif.isSignature, words.indices.contains(cue.anchor) else { return nil }
        let word=VisualCueScore.normalize(words[cue.anchor])
        if cue.broken && cue.motif == .affection { return .emoji("💔") }
        // Generic fracture is not automatically a broken heart.
        if cue.motif == .fracture {
            let evidence=words[max(0,cue.anchor-1)..<min(words.count,cue.anchor+2)].map(VisualCueScore.normalize)
            return evidence.contains(where: { ["heart","hearts","dil","दिल"].contains($0) }) ? .emoji("💔") : nil
        }
        if VisualCueScore.aliasOwners[word]?.contains(cue.motif) == true, let mark=precise[word] {
            if case .symbol(let name)=mark, nativeImage(name) == nil { return nil }
            return mark
        }
        if let name=symbols[cue.motif], nativeImage(name) != nil { return .symbol(name) }
        return emoji[cue.motif].map(Mark.emoji)
    }

    private static var images: [String:NSImage] = [:]
    private static var missing: Set<String> = []
    static func nativeImage(_ name: String) -> NSImage? {
        if let cached=images[name] { return cached }
        if missing.contains(name) { return nil }
        guard let image=NSImage(systemSymbolName:name,accessibilityDescription:nil)?
            .withSymbolConfiguration(.init(pointSize:96,weight:.regular)) else { missing.insert(name); return nil }
        image.isTemplate=true; images[name]=image; return image
    }

    static func draw(_ mark: Mark, in context: GraphicsContext, rect: CGRect, color: Color, weight: Font.Weight = .medium) {
        if let subject = authoredSubject(mark) {
            drawAuthored(subject, in: context, rect: rect, color: color)
            return
        }
        switch mark {
        case .symbol(let name):
            guard nativeImage(name) != nil else { return }
            let image=context.resolve(Text(Image(systemName:name)).font(.system(size:96,weight:weight)).foregroundColor(color))
            let measured=image.measure(in:CGSize(width:1000,height:1000))
            let fit=min(rect.width/max(1,measured.width),rect.height/max(1,measured.height))
            var layer=context
            layer.translateBy(x:rect.midX,y:rect.midY)
            layer.scaleBy(x:fit,y:fit)
            layer.draw(image,at:.zero)
        case .emoji(let value):
            context.draw(context.resolve(Text(value).font(.system(size:rect.height*0.9))),at:CGPoint(x:rect.midX,y:rect.midY))
        }
    }

    /// The first Lyricly collection: one contour language, optical inset and
    /// rounded terminals. Semantic identifiers remain independent of artwork.
    static func authoredSubject(_ mark: Mark) -> String? {
        switch mark {
        case .symbol("heart.fill"): return "heart"
        case .emoji("💔"): return "broken-heart"
        case .symbol("moon"), .symbol("moon.stars"): return "moon"
        case .symbol("sun.max"): return "sun"
        case .symbol("drop"), .symbol("drop.fill"): return "drop"
        case .symbol("water.waves"): return "waves"
        case .symbol("cloud.rain"): return "rain"
        case .symbol("flame"): return "flame"
        case .symbol("sparkles"): return "stars"
        default: return nil
        }
    }

    private static func drawAuthored(_ subject: String, in context: GraphicsContext, rect: CGRect, color: Color) {
        var c = context
        let side = min(rect.width, rect.height)
        c.translateBy(x: rect.midX - side / 2, y: rect.midY - side / 2)
        c.scaleBy(x: side / 100, y: side / 100)
        let stroke = StrokeStyle(lineWidth: 4.5, lineCap: .round, lineJoin: .round)
        func ink(_ path: Path) { c.stroke(path, with: .color(color), style: stroke) }
        func line(_ points: [CGPoint]) -> Path {
            Path { p in guard let first = points.first else { return }; p.move(to: first); for point in points.dropFirst() { p.addLine(to: point) } }
        }
        func star(_ x: CGFloat, _ y: CGFloat, _ radius: CGFloat) -> Path {
            Path { p in
                p.move(to: CGPoint(x:x,y:y-radius))
                p.addQuadCurve(to:CGPoint(x:x+radius,y:y),control:CGPoint(x:x+2,y:y-2))
                p.addQuadCurve(to:CGPoint(x:x,y:y+radius),control:CGPoint(x:x+2,y:y+2))
                p.addQuadCurve(to:CGPoint(x:x-radius,y:y),control:CGPoint(x:x-2,y:y+2))
                p.addQuadCurve(to:CGPoint(x:x,y:y-radius),control:CGPoint(x:x-2,y:y-2))
                p.closeSubpath()
            }
        }
        switch subject {
        case "heart", "broken-heart":
            let heart = Path { p in
                p.move(to:CGPoint(x:50,y:82))
                p.addCurve(to:CGPoint(x:16,y:36),control1:CGPoint(x:34,y:71),control2:CGPoint(x:10,y:53))
                p.addCurve(to:CGPoint(x:50,y:29),control1:CGPoint(x:20,y:13),control2:CGPoint(x:42,y:14))
                p.addCurve(to:CGPoint(x:84,y:36),control1:CGPoint(x:59,y:13),control2:CGPoint(x:81,y:14))
                p.addCurve(to:CGPoint(x:50,y:82),control1:CGPoint(x:91,y:53),control2:CGPoint(x:66,y:71))
            }
            ink(heart)
            if subject == "broken-heart" {
                ink(line([CGPoint(x:52,y:32),CGPoint(x:44,y:46),CGPoint(x:57,y:53),CGPoint(x:47,y:70)]))
            } else {
                var light = c; light.opacity = 0.16
                light.fill(heart, with: .color(color))
            }
        case "moon":
            ink(Path { p in
                p.move(to:CGPoint(x:62,y:14))
                p.addCurve(to:CGPoint(x:84,y:70),control1:CGPoint(x:30,y:39),control2:CGPoint(x:50,y:78))
                p.addCurve(to:CGPoint(x:62,y:14),control1:CGPoint(x:31,y:106),control2:CGPoint(x:4,y:30))
                p.closeSubpath()
            })
            c.fill(star(77,29,8),with:.color(color))
        case "sun":
            ink(Path(ellipseIn:CGRect(x:31,y:31,width:38,height:38)))
            for index in 0..<8 {
                let a = Double(index) * .pi / 4
                ink(line([CGPoint(x:50+cos(a)*30,y:50+sin(a)*30),CGPoint(x:50+cos(a)*39,y:50+sin(a)*39)]))
            }
        case "drop":
            ink(Path { p in
                p.move(to:CGPoint(x:50,y:12))
                p.addCurve(to:CGPoint(x:24,y:61),control1:CGPoint(x:43,y:30),control2:CGPoint(x:24,y:44))
                p.addCurve(to:CGPoint(x:76,y:61),control1:CGPoint(x:24,y:93),control2:CGPoint(x:76,y:93))
                p.addCurve(to:CGPoint(x:50,y:12),control1:CGPoint(x:76,y:44),control2:CGPoint(x:57,y:30))
                p.closeSubpath()
            })
            ink(Path { p in p.move(to:CGPoint(x:36,y:61)); p.addQuadCurve(to:CGPoint(x:47,y:74),control:CGPoint(x:35,y:72)) })
        case "waves":
            for y: CGFloat in [32,50,68] {
                ink(Path { p in p.move(to:CGPoint(x:12,y:y)); p.addCurve(to:CGPoint(x:50,y:y),control1:CGPoint(x:27,y:y-17),control2:CGPoint(x:35,y:y+17)); p.addCurve(to:CGPoint(x:88,y:y),control1:CGPoint(x:65,y:y-17),control2:CGPoint(x:73,y:y+17)) })
            }
        case "rain":
            ink(Path { p in
                p.move(to:CGPoint(x:27,y:56)); p.addLine(to:CGPoint(x:74,y:56))
                p.addCurve(to:CGPoint(x:70,y:30),control1:CGPoint(x:96,y:55),control2:CGPoint(x:91,y:28))
                p.addCurve(to:CGPoint(x:31,y:34),control1:CGPoint(x:65,y:7),control2:CGPoint(x:33,y:10))
                p.addCurve(to:CGPoint(x:27,y:56),control1:CGPoint(x:9,y:29),control2:CGPoint(x:8,y:54))
            })
            for x: CGFloat in [33,52,71] { ink(line([CGPoint(x:x,y:68),CGPoint(x:x-6,y:82)])) }
        case "flame":
            ink(Path { p in
                p.move(to:CGPoint(x:56,y:12)); p.addCurve(to:CGPoint(x:28,y:69),control1:CGPoint(x:57,y:39),control2:CGPoint(x:14,y:39))
                p.addCurve(to:CGPoint(x:77,y:61),control1:CGPoint(x:43,y:100),control2:CGPoint(x:88,y:82))
                p.addQuadCurve(to:CGPoint(x:68,y:39),control:CGPoint(x:75,y:48)); p.addQuadCurve(to:CGPoint(x:58,y:55),control:CGPoint(x:66,y:53))
                p.addQuadCurve(to:CGPoint(x:56,y:12),control:CGPoint(x:69,y:28)); p.closeSubpath()
            })
        case "stars":
            ink(star(43,52,28)); c.fill(star(78,23,10),with:.color(color)); c.fill(star(80,76,6),with:.color(color))
        default: break
        }
    }
}
