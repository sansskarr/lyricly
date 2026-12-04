import SwiftUI
import AppKit
import ImageIO
import UniformTypeIdentifiers

@main struct RenderCueQA {
    @MainActor static func main() throws {
        let directory = URL(fileURLWithPath: CommandLine.arguments[1])
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try VisualCoverageProbe.run(input: URL(fileURLWithPath: "Tests/LyriclyTests/Fixtures/VisualCoverage.json"),
                                    output: directory.appendingPathComponent("coverage.json"))
        let cases: [(String, String, Int, Double, CGFloat, CGFloat)] = [
            ("reading-many", "sun moon rain fire rose tree star heart", 3, 3.5, 720, 405),
            ("reading-action-before", "the sun will rise", 1, 1.5, 720, 405),
            ("reading-action-during", "the sun will rise", 3, 3.5, 720, 405),
            ("native-action", "दिल की धड़कती आवाज़ सुनो", 2, 2.5, 720, 405),
            ("phrase-sunflower", "sun flower", 1, 1.5, 720, 405),
            ("unrelated-broken", "broken clock but my heart is open", 5, 5.5, 720, 405),
            ("distinct-objects", "tea and coffee", 2, 2.5, 720, 405),
            ("hold-start", "keep your heart open", 0, 0, 720, 405),
            ("hold-end", "keep your heart open", 3, 12, 720, 405),
            ("hold-reading-start", "keep your heart open", 0, 0, 720, 405),
            ("hold-reading-end", "keep your heart open", 3, 12, 720, 405),
            ("reading", "Let the rain come softly", 2, 2.65, 720, 405),
            ("reduced", "A feather drifts", 1, 1.4, 720, 405),
            ("palette", "Keep your heart open", 2, 2.65, 720, 405),
            ("hindi", "बारिश की रात में", 0, 0.65, 720, 405),
            ("hinglish", "dil ki baat सुनो", 0, 0.65, 720, 405),
            ("urdu", "تم میرے ساتھ رہو", 2, 2.35, 720, 405),
            ("japanese", "君と夜を歩く", 0, 0.35, 720, 405),
            ("ultrawide", "Keep your heart open", 2, 2.65, 1720, 720),
            ("narrow-preview", "let the rain come softly", 2, 2.65, 360, 240),
            ("instrumental", "", 0, 0, 720, 405),
            ("feel-preview", "Is it anything like I feel? (Let me know)", 5, 5.35, 720, 405),
            ("aside-live", "Is it anything like I feel? (Let me know)", 7, 7.35, 1440, 900),
            ("night", "the moon is listening", 1, 1.65, 720, 405),
            ("heart", "keep your heart open", 2, 2.65, 1440, 810),
            ("rain", "let the rain come softly", 2, 2.65, 720, 405),
            ("rain-after", "let the rain come softly", 4, 4.9, 720, 405),
            ("false-positive", "let the brain work softly", 2, 2.35, 720, 405),
            ("long-line", "Somewhere between the midnight radio and the morning light we found our way back home", 3, 3.35, 720, 405),
            ("time", "We have all the time", 4, 4.4, 720, 405),
            ("time-idiom", "And every time I leave", 2, 2.35, 720, 405),
            ("highway", "They think this thing is a highway", 6, 6.4, 1200, 675),
            ("connection", "Lost in the internet", 3, 3.4, 1200, 675),
            ("flight", "Let me fly with you", 2, 2.7, 1200, 675),
            ("broken-heart", "You left my heart broken", 3, 3.5, 1200, 675)
            ,("distance", "You are miles away", 2, 2.5, 720, 405)
            ,("together", "We found each other", 2, 2.5, 720, 405)
            ,("freedom", "Just let me go", 2, 2.4, 720, 405)
            ,("sequence-rain", "Night turns to rain outside my home", 3, 3.5, 720, 405)
            ,("sequence-home", "Night turns to rain outside my home", 6, 6.4, 720, 405)
            ,("new-camera", "Keep this photograph", 2, 2.4, 720, 405)
            ,("new-mountain", "Beyond the mountains", 2, 2.4, 1440, 900)
            ,("long-hindi", "दिल की धड़कनों में तुम्हारा इंतज़ार हमेशा ज़िंदा है", 5, 5.4, 720, 405)
            ,("long-word", "supercalifragilisticexpialidocious forever", 0, 0.5, 720, 405)
            ,("tears-preview", "I hide these tears", 3, 3.4, 720, 405)
            ,("dream-preview", "This dream stays with me", 1, 1.4, 720, 405)
            ,("dance-live", "We dance until morning", 1, 1.4, 1440, 900)
            ,("storm-preview", "A storm is coming", 1, 1.4, 720, 405)
            ,("river-preview", "Across the river", 2, 2.4, 720, 405)
            ,("smoke-preview", "Smoke fills the room", 0, 0.4, 720, 405)
            ,("shadow-preview", "A shadow follows me", 1, 1.4, 720, 405)
            ,("fall-preview", "Watch me fall", 2, 2.4, 720, 405)
            ,("touch-live", "When we touch", 2, 2.4, 1440, 900)
            ,("window-preview", "Through my window", 2, 2.4, 720, 405)
            ,("signature-preview", "nothing else matters to me", 1, 1.1, 720, 405)
            ,("signature-compact", "oh oh oh", 0, 0.5, 360, 240)
            ,("signature-live", "anything at all", 1, 1.1, 1440, 900)
            ,("signature-long", "one two three four five six seven eight nine ten eleven twelve", 6, 6.4, 720, 405)
            ,("trust-preview", "You can count on me", 2, 2.4, 720, 405)
            ,("garden-preview", "The garden wakes at sunrise", 1, 1.4, 720, 405)
            ,("bridge-live", "We cross this bridge", 3, 3.4, 1440, 900)
            ,("candle-preview", "A candle against the dark", 1, 1.4, 720, 405)
            ,("aurora-live", "Under the northern lights", 2, 2.4, 1440, 900)
            ,("flower-unfold", "The lotus opens", 1, 1.4, 720, 405)
            ,("feather-drift", "A feather drifts", 1, 1.4, 720, 405)
            ,("piano-preview", "The piano sings softly", 1, 1.4, 360, 240)
            ,("family-live", "This family keeps me close", 1, 1.4, 1440, 900)
            ,("resilience-phrase", "We never give up", 1, 1.4, 720, 405)
            ,("black-hole", "Into the black hole", 2, 2.4, 720, 405)
            ,("hindi-heartbeat", "दिल की धड़कन सुनो", 1, 1.4, 720, 405)
            ,("signature-ultrawide", "nothing else matters to me", 1, 1.1, 1720, 720)
            ,("negated-fall", "The flower never falls", 1, 1.4, 720, 405)
        ]
        for (name, line, index, position, width, height) in cases {
            var settings=StudioSettings()
            if name.hasPrefix("reading") || name.hasPrefix("hold-reading") { settings.composition = .reading }
            let scene = SculptureScene(previous: "", current: line, next: "",
                                       activeWord: index, wordPosition: position, playing: false,
                                       typography: .modern, density: .balanced,
                                       wordBoundaries: (0...line.split(whereSeparator: \.isWhitespace).count).map { Double($0) * 0.7 },
                                       playbackTime: position * 0.7,
                                       palette: name == "palette" ? .electric : .album, settings:settings,
                                       motionAmount: name == "reduced" ? 0 : 1)
                .frame(width: width, height: height)
                .background(Color(red: 0.025, green: 0.023, blue: 0.032))
            try save(scene, name: name, directory: directory)
        }
        if CommandLine.arguments.contains("--word-library") { try wordLibrary(directory:directory) }
        if CommandLine.arguments.contains("--motion") { try motionPreview(directory:directory) }
        if CommandLine.arguments.contains("--scenes-only") { print("PASS: \(cases.count) native lyric compositions"); return }
        var failures: [String] = []
        let atlasOnly = CommandLine.arguments.contains("--atlas-only")
        if !atlasOnly {
        for motif in VisualMotif.allCases {
            for (suffix, progress, elapsed) in [("enter", 0.08, 0.1), ("quarter", 0.25, 0.4), ("hold", 0.42, 0.6), ("late", 0.75, 1.4), ("exit", 0.94, 2.2), ("expired", 0.42, 2.5)] {
                let cue = VisualCue(motif: motif, anchor: 0, end: 2, broken: false)
                let art = VisualCueArtwork(cue: cue, progress: progress, elapsed: elapsed, reducedMotion: false)
                    .padding(30).background(Color(red: 0.025, green: 0.023, blue: 0.032))
                try save(art, name: "motif-\(motif.rawValue)-\(suffix)", directory: directory)
                if ["quarter", "hold", "late"].contains(suffix) {
                    do { try auditArtwork(directory.appendingPathComponent("motif-\(motif.rawValue)-\(suffix).png"), motif: motif) }
                    catch { failures.append("\(motif.rawValue)-\(suffix): \(error.localizedDescription)") }
                }
                if suffix == "expired" { try auditExpired(directory.appendingPathComponent("motif-\(motif.rawValue)-expired.png")) }
            }
            let still = VisualCueArtwork(cue: VisualCue(motif: motif, anchor: 0, end: 2, broken: false), progress: 0.42, elapsed: 0.6, reducedMotion: true)
                .padding(30).background(Color(red: 0.025, green: 0.023, blue: 0.032))
            try save(still, name: "motif-\(motif.rawValue)-reduced", directory: directory)
            do { try auditArtwork(directory.appendingPathComponent("motif-\(motif.rawValue)-reduced.png"), motif: motif) }
            catch { failures.append("\(motif.rawValue)-reduced: \(error.localizedDescription)") }
        }
        for motif in VisualPerformanceScore.signatures {
            for seed in 0..<7 {
                for progress in [0.25, 0.75] {
                    let name = "variant-\(motif.rawValue)-\(seed)-\(Int(progress * 100))"
                    let art = VisualCueArtwork(cue: VisualCue(motif: motif, anchor: 0, end: 2, broken: false, variation: UInt64(seed)),
                                               progress: progress, elapsed: 1, reducedMotion: false)
                        .padding(30).background(Color(red: 0.025, green: 0.023, blue: 0.032))
                    try save(art, name: name, directory: directory)
                    do { try auditArtwork(directory.appendingPathComponent(name + ".png"), motif: motif) }
                    catch { failures.append("\(name): \(error.localizedDescription)") }
                }
            }
        }
        let actionSubjects: [VisualMotif] = [.river, .flight, .tension, .rain, .signatureFan,
            .aurora, .canyon, .fern, .lion, .elephant, .frost, .age, .fingerprint, .crowd,
            .fence, .railroad, .necklace, .curtain, .flute, .forgiveness,
            .signatureBloomFan, .signatureAngularWave, .signatureOrigami, .signatureStoneStack]
        for motif in actionSubjects {
            for action in VisualAction.allCases {
                for (pose, progress, reduced) in [("start", 0.25, false), ("end", 0.75, false), ("reduced", 0.42, true)] {
                    let name = "action-\(motif.rawValue)-\(action.rawValue)-\(pose)"
                    let art = VisualCueArtwork(cue: VisualCue(motif: motif, anchor: 0, end: 2, broken: false, action: action),
                                               progress: progress, elapsed: 1, reducedMotion: reduced)
                        .padding(30).background(Color(red: 0.025, green: 0.023, blue: 0.032))
                    try save(art, name: name, directory: directory)
                    do { try auditArtwork(directory.appendingPathComponent(name + ".png"), motif: motif, minimumArea: 1_700) }
                    catch { failures.append("\(name): \(error.localizedDescription)") }
                }
            }
        }
        var imageOwners: [Data: VisualMotif] = [:]
        for motif in VisualMotif.allCases {
            let data = try Data(contentsOf: directory.appendingPathComponent("motif-\(motif.rawValue)-hold.png"))
            if let other = imageOwners[data] { failures.append("Identical hold artwork: \(other.rawValue), \(motif.rawValue)") }
            imageOwners[data] = motif
        }
        for palette in StudioPalette.allCases {
            for motif in VisualMotif.allCases {
                let name = "palette-\(palette.rawValue)-\(motif.rawValue)"
                let art = VisualCueArtwork(cue: VisualCue(motif: motif, anchor: 0, end: 2, broken: false),
                                           progress: 0.42, elapsed: 0.6, reducedMotion: true, palette: palette)
                    .padding(30).background(Color(red: 0.025, green: 0.023, blue: 0.032))
                try save(art, name: name, directory: directory)
                do { try auditPalette(directory.appendingPathComponent(name + ".png")) }
                catch { failures.append("\(name): \(error.localizedDescription)") }
            }
        }
        }
        let motifs = VisualMotif.allCases
        let board = VStack(spacing: 8) {
            ForEach(0..<((motifs.count + 3) / 4), id: \.self) { row in
                HStack(spacing: 8) {
                    ForEach(0..<4) { column in
                        if row * 4 + column < motifs.count {
                        let motif = motifs[row * 4 + column]
                        VStack(spacing: 4) {
                            VisualCueArtwork(cue: VisualCue(motif: motif, anchor: 0, end: 2, broken: false),
                                             progress: 0.42, elapsed: 0.6, reducedMotion: false)
                                .scaleEffect(0.46).frame(width: 205, height: 205)
                            Text(motif.rawValue).foregroundStyle(.white).font(.system(size: 13))
                        }
                        }
                    }
                }
            }
        }.padding(20).background(Color(red: 0.025, green: 0.023, blue: 0.032))
        if motifs.count <= 128 { try save(board, name: "all-motifs", directory: directory) }
        for volume in 0..<((motifs.count + 15) / 16) {
            let page = Array(motifs[(volume * 16)..<min(motifs.count, (volume + 1) * 16)])
            let sheet = VStack(alignment: .leading, spacing: 16) {
                Text("LYRICLY / VISUAL LIBRARY / \(volume + 1)").font(.system(size: 15, weight: .semibold)).foregroundStyle(Color(red: 0.95, green: 0.93, blue: 0.9))
                ForEach(0..<4, id: \.self) { row in
                    HStack(spacing: 10) {
                        ForEach(0..<4, id: \.self) { column in
                            let motif = page[row * 4 + column]
                            VStack(spacing: 5) {
                                VisualCueArtwork(cue: VisualCue(motif: motif, anchor: 0, end: 2, broken: false), progress: 0.42, elapsed: 0.8, reducedMotion: false)
                                    .scaleEffect(0.47).frame(width: 206, height: 205)
                                Text(motif.title).font(.system(size: 13)).foregroundStyle(Color(red: 0.95, green: 0.93, blue: 0.9))
                            }
                        }
                    }
                }
            }.padding(22).background(Color(red: 0.025, green: 0.023, blue: 0.032))
            try save(sheet, name: "library-volume-\(volume + 1)", directory: directory)
        }
        if !failures.isEmpty {
            try failures.joined(separator: "\n").write(to: directory.appendingPathComponent("audit-failures.txt"), atomically: true, encoding: .utf8)
            for failure in failures { print("FAIL: " + failure) }
            throw NSError(domain: "VisualQA-LibraryBounds", code: 7, userInfo: [NSLocalizedDescriptionKey: "\(failures.count) artwork bounds audits failed"])
        }
        if atlasOnly { print("PASS: \(cases.count) composed scenes and \((motifs.count + 15) / 16) atlas pages"); return }
        let words = "Night turns to rain outside my home".split(separator: " ").map(String.init)
        _ = VisualCueScore.cues(words: words, range: words.indices)
        let started = Date()
        for _ in 0..<10_000 { _ = VisualCueScore.cues(words: words, range: words.indices) }
        print(String(format: "Cached scoring: %.2f microseconds/call (10,000 calls; not a GPU frame-rate measurement)", Date().timeIntervalSince(started) * 100))
        print("PASS: \(cases.count) compositions, \(VisualMotif.allCases.count * 7) lifecycle/reduced-motion frames, \(VisualPerformanceScore.signatures.count * 14) signature variants, 864 contextual action poses, \(VisualMotif.allCases.count * StudioPalette.allCases.count) palette frames; catalog v\(VisualCueScore.catalogVersion)")
    }

    private static func pixelBuffer(_ url: URL) throws -> (width: Int, height: Int, pixels: [UInt8]) {
        guard let data = try? Data(contentsOf: url), let bitmap = NSBitmapImageRep(data: data), let image = bitmap.cgImage else {
            throw NSError(domain: "VisualQA-MissingArtwork", code: 3)
        }
        let width = image.width, height = image.height
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        let rendered = pixels.withUnsafeMutableBytes { bytes -> Bool in
            guard let context = CGContext(data: bytes.baseAddress, width: width, height: height,
                                          bitsPerComponent: 8, bytesPerRow: width * 4,
                                          space: CGColorSpaceCreateDeviceRGB(),
                                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard rendered else { throw NSError(domain: "VisualQA-PixelDecode", code: 8) }
        return (width, height, pixels)
    }

    static func auditExpired(_ url: URL) throws {
        let bitmap = try pixelBuffer(url)
        for y in stride(from: 0, to: bitmap.height, by: 8) {
            for x in stride(from: 0, to: bitmap.width, by: 8) {
                let offset = (y * bitmap.width + x) * 4
                if max(bitmap.pixels[offset], bitmap.pixels[offset + 1], bitmap.pixels[offset + 2]) > 12 {
                    throw NSError(domain: "VisualQA-ExpiredArtworkVisible", code: 6)
                }
            }
        }
    }

    /// Catch clipping and extreme optical sizes with the same thresholds as v5.
    /// Decode a device-RGB buffer once instead of allocating a colour per sample.
    static func auditArtwork(_ url: URL, motif: VisualMotif, minimumArea: Int = 2_500) throws {
        let bitmap = try pixelBuffer(url)
        var minX = bitmap.width, minY = bitmap.height, maxX = 0, maxY = 0, samples = 0
        for y in stride(from: 0, to: bitmap.height, by: 4) {
            for x in stride(from: 0, to: bitmap.width, by: 4) {
                let offset = (y * bitmap.width + x) * 4
                let red = Double(bitmap.pixels[offset]) / 255
                let green = Double(bitmap.pixels[offset + 1]) / 255
                let blue = Double(bitmap.pixels[offset + 2]) / 255
                guard red > 0.27, red > green * 1.30, red > blue * 1.15 else { continue }
                minX = min(minX, x); maxX = max(maxX, x)
                minY = min(minY, y); maxY = max(maxY, y)
                samples += 1
            }
        }
        let margin = 90
        guard samples > minimumArea, samples < 23_000,
              minX >= margin, minY >= margin,
              maxX < bitmap.width - margin, maxY < bitmap.height - margin else {
            throw NSError(domain: "VisualQA-UnsafeBounds-\(motif.rawValue)", code: 4,
                          userInfo: [NSLocalizedDescriptionKey: "\(motif.rawValue): \(minX),\(minY)–\(maxX),\(maxY), area \(samples)"])
        }
    }

    static func auditPalette(_ url: URL) throws {
        let bitmap = try pixelBuffer(url)
        var samples = 0, outside = 0
        for y in stride(from: 0, to: bitmap.height, by: 4) {
            for x in stride(from: 0, to: bitmap.width, by: 4) {
                let offset = (y * bitmap.width + x) * 4
                guard max(bitmap.pixels[offset], bitmap.pixels[offset + 1], bitmap.pixels[offset + 2]) > 45 else { continue }
                samples += 1
                if x < 82 || y < 82 || x >= bitmap.width - 82 || y >= bitmap.height - 82 { outside += 1 }
            }
        }
        guard samples > 1_500, outside == 0 else {
            throw NSError(domain: "VisualQA-Palette", code: 9,
                          userInfo: [NSLocalizedDescriptionKey: "Visible area \(samples); \(outside) samples outside safe area"])
        }
    }

    @MainActor static func wordLibrary(directory:URL) throws {
        struct Record:Codable { let word:String; let category:String; let artwork:String? }
        var records:[Record]=[]
        var drawings:[(String,String,VisualWordArt.Mark)]=[]
        var seen=Set<String>()
        for word in VisualCueScore.aliasOwners.keys.sorted() {
            let cue=VisualCueScore.cues(words:[word],range:0..<1).first
            let mark=cue.flatMap { VisualWordArt.mark(for:$0,words:[word]) }
            let name:String?
            switch mark {
            case .symbol(let value):name="SF Symbol: "+value
            case .emoji(let value):name="Emoji: "+value
            case nil:name=nil
            }
            let category=cue?.motif.rawValue ?? "suppressed"
            records.append(Record(word:word,category:category,artwork:name))
            if let name,let mark,seen.insert(name).inserted { drawings.append((word,category,mark)) }
        }
        let encoder=JSONEncoder();encoder.outputFormatting=[.prettyPrinted,.sortedKeys]
        try encoder.encode(records).write(to:directory.appendingPathComponent("word-library.json"))
        for page in 0..<((drawings.count+23)/24) {
            let entries=Array(drawings[(page*24)..<min(drawings.count,(page+1)*24)])
            let sheet=VStack(spacing:12) {
                ForEach(0..<6,id:\.self) { row in
                    HStack(spacing:12) {
                        ForEach(0..<4,id:\.self) { col in
                            let index=row*4+col
                            VStack(spacing:5) {
                                if index<entries.count {
                                    Canvas { context,_ in
                                        VisualWordArt.draw(entries[index].2,in:context,rect:CGRect(x:48,y:5,width:104,height:104),color:StudioPalette.roseNoir.accent,weight:.bold)
                                    }.frame(width:200,height:114)
                                    Text(entries[index].0).font(.system(size:15,weight:.semibold)).foregroundStyle(.white)
                                    Text(entries[index].1).font(.system(size:11)).foregroundStyle(.white.opacity(0.75))
                                }
                            }.frame(width:200,height:158)
                        }
                    }
                }
            }.padding(24).background(Color(red:0.04,green:0.035,blue:0.045))
            try save(sheet,name:"word-library-\(page+1)",directory:directory)
        }
        for (index,entry) in VisualLiteralLexicon.entries.enumerated() {
            guard let word=entry.words.split(separator:" ").first else { continue }
            let line="Here is \(word)"
            let scene=SculptureScene(previous:"",current:line,next:"",activeWord:2,wordPosition:2.45,
                playing:false,typography:.modern,density:.balanced,wordBoundaries:[0,1,2,3],playbackTime:2.45)
                .frame(width:720,height:405).background(Color(red:0.04,green:0.035,blue:0.045))
            try save(scene,name:"literal-scene-\(index+1)",directory:directory)
        }
        print("Native library: \(drawings.count) distinct marks, \(records.filter{$0.artwork != nil}.count) pictured tokens / \(records.count) registered tokens; \(VisualLiteralLexicon.entries.count) exact-object scenes")
    }

    /// Render the shipping scene at successive absolute word times. No storyboard substitute.
    @MainActor static func motionPreview(directory:URL) throws {
        let lines=["Let the rain come softly", "Keep your heart open", "A rose in the sunlight", "Nothing else matters to me"]
        let framesPerLine=64, fps=16.0
        let url=directory.appendingPathComponent("visual-playback.gif")
        guard let destination=CGImageDestinationCreateWithURL(url as CFURL,UTType.gif.identifier as CFString,lines.count*framesPerLine,nil) else {
            throw NSError(domain:"VisualQA-MotionDestination",code:1)
        }
        CGImageDestinationSetProperties(destination,[kCGImagePropertyGIFDictionary:[kCGImagePropertyGIFLoopCount:0]] as CFDictionary)
        for line in lines {
            let count=line.split(whereSeparator: \.isWhitespace).count
            let boundaries=(0...count).map { Double($0)*4/Double(count) }
            for frame in 0..<framesPerLine {
                try autoreleasepool {
                    let time=Double(frame)/fps
                    let position=time*Double(count)/4
                    let scene=SculptureScene(previous:"",current:line,next:"",activeWord:min(count-1,Int(position)),
                        wordPosition:position,playing:false,typography:.modern,density:.balanced,
                        wordBoundaries:boundaries,playbackTime:time)
                        .frame(width:720,height:405).background(Color(red:0.025,green:0.023,blue:0.032))
                    let renderer=ImageRenderer(content:scene);renderer.scale=1
                    guard let image=renderer.cgImage else { throw NSError(domain:"VisualQA-MotionFrame",code:2) }
                    CGImageDestinationAddImage(destination,image,[kCGImagePropertyGIFDictionary:[kCGImagePropertyGIFDelayTime:1/fps]] as CFDictionary)
                }
            }
        }
        guard CGImageDestinationFinalize(destination) else { throw NSError(domain:"VisualQA-MotionFinalize",code:3) }
        print("PASS: 256 playback frames from the shipping renderer")
    }

    @MainActor static func save<V: View>(_ view: V, name: String, directory: URL) throws {
        let renderer = ImageRenderer(content: view)
        renderer.scale = 2
        guard let image = renderer.cgImage,
              let data = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else {
            throw NSError(domain: "VisualQA", code: 1)
        }
        try data.write(to: directory.appendingPathComponent(name + ".png"))
    }
}
