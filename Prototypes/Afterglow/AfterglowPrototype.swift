import AppKit
import AVFoundation
import CoreText

// Standalone design study. Does not import LyricPlayer, read preferences,
// touch the playback handoff, or replace any production scene.
private enum Study {
    case original, relay
    var duration: Double { self == .original ? 16 : 20 }
}
private enum Departure { case drift, sweep, unfurl }
private let frameRate: Int32 = 60
private let stage = CGSize(width: 1280, height: 720)
private func clamp(_ x: Double) -> Double { min(1, max(0, x)) }
private func ease(_ x: Double) -> Double { 1 - pow(1 - clamp(x), 4) }
private func smooth(_ x: Double) -> Double { let p = clamp(x); return p * p * (3 - 2 * p) }
private func colour(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: r, green: g, blue: b, alpha: a)
}
private enum PrototypeError: Error { case context, image, buffer, writer(String), validation(String) }

private struct Phrase {
    let start: Double
    let end: Double
    let top: [String]
    let bottom: [String]
    let centre: CGFloat
    let direction: Double
    var gesture: Departure = .sweep
}

private struct Word {
    let path: CGPath
    let bounds: CGRect
    let origin: CGPoint
    let begin: Double
    let appear: Double
    let next: Double
    let depart: Double
    let direction: Double
    let index: Int
    let phrase: Int
    let gesture: Departure
    let hero: Bool
    let trail: CGImage
    let edge: CGImage
    let trailRect: CGRect
}

private final class AfterglowPainter {
    // Deliberately original fixture lyrics. Their boundaries drive all motion.
    private let study: Study
    private let phrases: [Phrase]
    private static let originalPhrases = [
        Phrase(start: 0.9, end: 4.0, top: ["let", "the", "room"], bottom: ["breathe."], centre: 596, direction: 1),
        Phrase(start: 4.0, end: 7.1, top: ["stay", "a", "little"], bottom: ["longer."], centre: 672, direction: -1),
        Phrase(start: 7.1, end: 10.2, top: ["we", "move"], bottom: ["like", "light."], centre: 600, direction: 1),
        Phrase(start: 10.2, end: 13.5, top: ["into", "the"], bottom: ["afterglow."], centre: 658, direction: -1)
    ]
    private static let relayPhrases = [
        Phrase(start: 0.9, end: 4.9, top: ["let", "the", "room"], bottom: ["breathe."], centre: 596, direction: 1, gesture: .drift),
        Phrase(start: 4.9, end: 9.0, top: ["stay", "a", "little"], bottom: ["longer."], centre: 672, direction: -1, gesture: .sweep),
        Phrase(start: 9.0, end: 13.15, top: ["we", "move"], bottom: ["like", "light."], centre: 600, direction: 1, gesture: .unfurl),
        Phrase(start: 13.15, end: 17.25, top: ["into", "the"], bottom: ["afterglow."], centre: 658, direction: -1, gesture: .drift)
    ]
    private var words: [Word] = []
    private var background: CGImage!
    private var chrome: CGImage!

    init(study: Study) throws {
        self.study = study
        phrases = study == .original ? Self.originalPhrases : Self.relayPhrases
        for (phraseIndex, phrase) in phrases.enumerated() {
            let count = phrase.top.count + phrase.bottom.count
            let step = (phrase.end - phrase.start - 0.5) / Double(count)
            var index = 0
            for (row, texts) in [phrase.top, phrase.bottom].enumerated() {
                let size: CGFloat = row == 0 ? 76 : 142
                let items = texts.map { makePath($0, size: size) }
                let spacing: CGFloat = row == 0 ? 21 : 27
                let width = items.reduce(CGFloat(0)) { $0 + $1.advance } + CGFloat(texts.count - 1) * spacing
                var x = phrase.centre - width / 2
                for item in items {
                    let box = item.path.boundingBoxOfPath
                    let textureBox = box.insetBy(dx: -25, dy: -25)
                    let texture = try makeTrail(item.path, box: textureBox)
                    let edge = try makeEdge(item.path, box: textureBox)
                    let begin = phrase.start + Double(index) * step
                    words.append(Word(path: item.path, bounds: box,
                        origin: CGPoint(x: x, y: row == 0 ? 401 : 237),
                        begin: begin, appear: study == .original ? begin : phrase.start + Double(index) * 0.025,
                        next: begin + step,
                        depart: phrase.end - (study == .original ? 0.22 : 0.28) + Double(index) * (study == .original ? 0.055 : 0.045),
                        direction: phrase.direction, index: phraseIndex * 6 + index,
                        phrase: phraseIndex, gesture: phrase.gesture,
                        hero: study == .relay && phraseIndex == 3 && row == 1,
                        trail: texture, edge: edge, trailRect: textureBox))
                    x += item.advance + spacing
                    index += 1
                }
            }
        }
        background = try makeBackground()
        chrome = try makeChrome()
        try validateScore()
    }

    private func makePath(_ text: String, size: CGFloat) -> (path: CGPath, advance: CGFloat) {
        let font = NSFont.systemFont(ofSize: size, weight: .semibold)
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: text,
            attributes: [.font: font, .kern: -size * 0.04]))
        let result = CGMutablePath()
        for run in CTLineGetGlyphRuns(line) as! [CTRun] {
            let count = CTRunGetGlyphCount(run)
            var glyphs = [CGGlyph](repeating: 0, count: count)
            var positions = [CGPoint](repeating: .zero, count: count)
            CTRunGetGlyphs(run, CFRange(location: 0, length: count), &glyphs)
            CTRunGetPositions(run, CFRange(location: 0, length: count), &positions)
            let attributes = CTRunGetAttributes(run) as NSDictionary
            let runFont = attributes[kCTFontAttributeName] as! CTFont
            for i in 0..<count {
                if let glyph = CTFontCreatePathForGlyph(runFont, glyphs[i], nil) {
                    result.addPath(glyph, transform: CGAffineTransform(translationX: positions[i].x, y: positions[i].y))
                }
            }
        }
        return (result, CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil)))
    }

    private func bitmap(_ size: CGSize) throws -> CGContext {
        guard let c = CGContext(data: nil, width: Int(ceil(size.width)), height: Int(ceil(size.height)),
            bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { throw PrototypeError.context }
        return c
    }

    private func makeTrail(_ path: CGPath, box: CGRect) throws -> CGImage {
        let c = try bitmap(box.size)
        c.translateBy(x: -box.minX, y: -box.minY)
        c.setShadow(offset: .zero, blur: 7, color: colour(0.96, 0.22, 0.39, 0.8))
        c.setFillColor(colour(0.96, 0.22, 0.39))
        c.addPath(path)
        c.fillPath()
        // Cache the feathered glyph once; no per-frame full-screen blur.
        guard let image = c.makeImage() else { throw PrototypeError.image }
        return image
    }

    private func makeBackground() throws -> CGImage {
        let c = try bitmap(stage)
        c.setFillColor(colour(0.035, 0.027, 0.035)); c.fill(CGRect(origin: .zero, size: stage))
        let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
            colors: [colour(0.19, 0.052, 0.087, 0.56), colour(0.047, 0.028, 0.036, 0)] as CFArray,
            locations: [0, 1])!
        c.drawRadialGradient(gradient, startCenter: CGPoint(x: 870, y: 325), startRadius: 0,
            endCenter: CGPoint(x: 870, y: 325), endRadius: 780, options: [])
        guard let image = c.makeImage() else { throw PrototypeError.image }
        return image
    }

    private func makeEdge(_ path: CGPath, box: CGRect) throws -> CGImage {
        let c = try bitmap(box.size)
        c.translateBy(x: -box.minX, y: -box.minY)
        c.setShadow(offset: .zero, blur: 5, color: colour(0.97, 0.32, 0.49, 0.7))
        c.setStrokeColor(colour(0.98, 0.71, 0.74))
        c.setLineWidth(1.2)
        c.addPath(path); c.strokePath()
        guard let image = c.makeImage() else { throw PrototypeError.image }
        return image
    }

    private func label(_ text: String, at point: CGPoint, size: CGFloat, colour: CGColor, in c: CGContext) {
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [
            .font: NSFont.systemFont(ofSize: size, weight: .medium),
            .foregroundColor: NSColor(cgColor: colour)!
        ]))
        c.textPosition = point
        CTLineDraw(line, c)
    }

    private func makeChrome() throws -> CGImage {
        let c = try bitmap(stage)
        label("lyricly", at: CGPoint(x: 48, y: 665), size: 20, colour: colour(0.94, 0.90, 0.89, 0.9), in: c)
        label(study == .original ? "AFTERGLOW / MOTION STUDY" : "AFTERGLOW / STUDY 02", at: CGPoint(x: 49, y: 42), size: 11, colour: colour(0.75, 0.65, 0.67, 0.65), in: c)
        label("SAMPLE LYRICS · SILENT DEMO", at: CGPoint(x: 1023, y: 42), size: 10, colour: colour(0.75, 0.65, 0.67, 0.65), in: c)
        guard let image = c.makeImage() else { throw PrototypeError.image }
        return image
    }

    // Playback position is the only clock. Fresh frames, pause and backward
    // seeks therefore cannot accumulate particles or restart expired text.
    func paint(in c: CGContext, size: CGSize, time: Double, reducedMotion: Bool = false) {
        c.saveGState()
        c.setFillColor(colour(0.035, 0.027, 0.035)); c.fill(CGRect(origin: .zero, size: size))
        let scale = min(size.width / stage.width, size.height / stage.height)
        c.translateBy(x: (size.width - stage.width * scale) / 2, y: (size.height - stage.height * scale) / 2)
        c.scaleBy(x: scale, y: scale)
        c.clip(to: CGRect(origin: .zero, size: stage))
        c.draw(background, in: CGRect(origin: .zero, size: stage))
        if !reducedMotion {
            for word in words {
                if study == .original { paintTrail(word, in: c, time: time) }
                else { paintRelayTrail(word, in: c, time: time) }
            }
        }
        for word in words { paintWord(word, in: c, time: time, reducedMotion: reducedMotion) }
        c.draw(chrome, in: CGRect(origin: .zero, size: stage))
        c.restoreGState()
    }

    private func paintTrail(_ word: Word, in c: CGContext, time: Double) {
        let age = time - word.depart
        guard age >= 0, age < 2.15 else { return }
        let life = pow(1 - clamp(age / 2.15), 1.4)
        let entry = smooth(age / 0.12)
        // A finite shutter history of the departing glyph, not free-floating
        // decorative ribbons. All paths originate at their source word.
        for sample in stride(from: 18, through: 0, by: -1) {
            let history = Double(sample) * 0.025
            let a = age - history
            guard a >= 0 else { continue }
            let p = clamp(a / 1.8)
            let spread = ease(p)
            let x = word.origin.x + word.bounds.midX + word.direction * (52 * a + 215 * a * a)
            let y = word.origin.y + word.bounds.midY + sin(a * 1.3 + Double(word.index) * 0.15) * 72 * spread + 86 * a * a
            c.saveGState()
            c.translateBy(x: x, y: y)
            c.rotate(by: word.direction * (0.09 * a + 0.11 * a * a))
            c.scaleBy(x: 1 + spread * 0.9, y: max(0.12, 1 - spread * 0.80))
            c.translateBy(x: -word.bounds.midX, y: -word.bounds.midY)
            c.setBlendMode(.screen)
            c.setAlpha(CGFloat(life * entry * (0.036 + 0.035 * (1 - Double(sample) / 18))))
            c.draw(word.trail, in: word.trailRect)
            c.restoreGState()
        }
    }

    private func paintWord(_ word: Word, in c: CGContext, time: Double, reducedMotion: Bool) {
        let intro = ease((time - word.appear) / (study == .original ? 0.52 : 0.48))
        let exit = 1 - smooth((time - word.depart) / (study == .original ? 0.22 : 0.18))
        guard intro > 0, exit > 0 else { return }
        let sung = smooth((time - word.begin) / 0.18)
        let past = smooth((time - word.next) / 0.3)
        let ink = CGFloat(0.56 + sung * 0.42 - past * 0.10)
        c.saveGState()
        c.translateBy(x: word.origin.x + (reducedMotion ? 0 : CGFloat((1 - intro) * (study == .original ? 62 : 18))),
            y: word.origin.y - (reducedMotion ? 0 : CGFloat((1 - intro) * (study == .original ? 32 : 9))))
        if study == .relay && !reducedMotion && word.phrase > 0 {
            // The next phrase resolves in the departing phrase's light, but
            // only after its scored entrance. No lyrics are revealed early.
            let previous = phrases[word.phrase - 1]
            let relay = 1 - smooth((time - previous.end) / 1.15)
            c.saveGState()
            c.setAlpha(CGFloat(relay * intro * (1 - intro) * 1.4))
            c.setBlendMode(.screen)
            c.draw(word.edge, in: word.trailRect)
            c.restoreGState()
        }
        c.setAlpha(CGFloat(intro * exit))
        // Active text is always a sharp vector run, never blurred or deformed.
        c.setFillColor(colour(ink, ink * 0.95, ink * 0.94))
        c.addPath(word.path); c.fillPath()
        c.restoreGState()
    }

    private func validateScore() throws {
        for word in words {
            let box = word.bounds.offsetBy(dx: word.origin.x, dy: word.origin.y)
            guard box.minX > 110, box.maxX < stage.width - 110,
                  box.minY > 160, box.maxY < stage.height - 140,
                  word.begin < word.next, word.next < word.depart + 0.2,
                  word.appear >= phrases[word.phrase].start,
                  word.depart + lifetime(word) < study.duration else {
                throw PrototypeError.validation("Unsafe phrase geometry or clock")
            }
        }
    }

    private func lifetime(_ word: Word) -> Double {
        if study == .original { return 2.15 }
        if word.hero { return 2.55 }
        switch word.gesture {
        case .drift: return 1.75
        case .sweep: return 1.95
        case .unfurl: return 2.25
        }
    }

    private func paintRelayTrail(_ word: Word, in c: CGContext, time: Double) {
        let age = time - word.depart
        let lifetime = lifetime(word)
        guard age >= 0, age < lifetime else { return }
        // First, a held outline: the solid body releases before the light does.
        let outline = smooth(age / 0.075) * (1 - smooth((age - 0.10) / 0.31))
        if outline > 0 {
            c.saveGState()
            c.translateBy(x: word.origin.x, y: word.origin.y + CGFloat(age * 7))
            c.setBlendMode(.screen)
            c.setAlpha(CGFloat(outline * 0.53))
            c.draw(word.edge, in: word.trailRect)
            c.restoreGState()
        }
        let progress = clamp(age / lifetime)
        let life = pow(1 - progress, word.hero ? 1.1 : 1.45)
        let entry = smooth(age / 0.17)
        let samples = word.hero ? 28 : 22
        for sample in stride(from: samples, through: 0, by: -1) {
            let a = age - Double(sample) * (word.hero ? 0.023 : 0.019)
            guard a >= 0 else { continue }
            let spread = ease(a / (word.hero ? 2.15 : 1.55))
            var x: Double, y: Double, rotation: Double, stretch: Double, thickness: Double
            if word.hero {
                // One broad, slow release. All light still comes from the final
                // word, not a separate decorative curve or particle emitter.
                x = -35 * a + 105 * sin(a * 1.4)
                y = 70 * a + 110 * sin(a * 1.15)
                rotation = -0.18 * a + 0.055 * a * a
                stretch = 1 + spread * 1.55
                thickness = max(0.10, 1 - spread * 0.88)
            } else {
                switch word.gesture {
                case .drift:
                    x = word.direction * (24 * a + 78 * a * a)
                    y = 64 * a + 22 * sin(a * 1.5)
                    rotation = word.direction * 0.11 * a
                    stretch = 1 + spread * 0.35
                    thickness = 1 - spread * 0.47
                case .sweep:
                    x = word.direction * (70 * a + 180 * a * a)
                    y = 30 * a + 87 * sin(a * 1.35)
                    rotation = word.direction * (0.12 * a + 0.09 * a * a)
                    stretch = 1 + spread * 0.80
                    thickness = max(0.15, 1 - spread * 0.78)
                case .unfurl:
                    x = word.direction * (20 * a + 100 * a * a)
                    y = 42 * a + 83 * sin(a * 1.45)
                    rotation = word.direction * (0.08 * a + 0.055 * a * a)
                    stretch = 1 + spread * 1.05
                    thickness = max(0.13, 1 - spread * 0.83)
                }
                if word.phrase + 1 < phrases.count {
                    x += Double(phrases[word.phrase + 1].centre - phrases[word.phrase].centre) * ease(a / 0.8) * 0.7
                }
            }
            c.saveGState()
            c.translateBy(x: word.origin.x + word.bounds.midX + CGFloat(x),
                y: word.origin.y + word.bounds.midY + CGFloat(y))
            c.rotate(by: rotation)
            c.scaleBy(x: stretch, y: thickness)
            c.translateBy(x: -word.bounds.midX, y: -word.bounds.midY)
            c.setBlendMode(.screen)
            let shutter = 1 - Double(sample) / Double(samples)
            c.setAlpha(CGFloat(life * entry * (word.hero ? 0.042 : 0.028) * (0.6 + shutter * 0.4)))
            c.draw(word.trail, in: word.trailRect)
            // A sharper leading contour and progressively softer, dimmer tail.
            // Cache both textures; don't add a full-screen blur per frame.
            if sample < 7 {
                c.setAlpha(CGFloat(life * entry * (0.035 + pow(shutter, 6) * 0.12)))
                c.draw(word.edge, in: word.trailRect)
            }
            c.restoreGState()
        }
    }

    func audit() throws {
        // A blank final state must contain exactly the background and chrome.
        let final = try still(time: study.duration - 0.05)
        let blank = try still(time: study.duration + 1)
        guard final.dataProvider?.data == blank.dataProvider?.data else {
            throw PrototypeError.validation("An afterimage survives the outro")
        }
        for (index, phrase) in phrases.enumerated() {
            // No incoming word may start before its phrase's scored boundary.
            guard words.filter({ $0.phrase == index })
                .allSatisfy({ $0.appear >= phrase.start }) else { throw PrototypeError.validation("Early lyric reveal") }
        }
    }

    func still(time: Double, size: CGSize = stage, reducedMotion: Bool = false) throws -> CGImage {
        let c = try bitmap(size)
        paint(in: c, size: size, time: time, reducedMotion: reducedMotion)
        guard let image = c.makeImage() else { throw PrototypeError.image }
        return image
    }
}

@main private struct AfterglowPrototype {
    static func main() async throws {
        guard CommandLine.arguments.count >= 2 else {
            print("Usage: AfterglowPrototype <output-directory> [--v2] [--stills]"); return
        }
        let output = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
        try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
        let study: Study = CommandLine.arguments.contains("--v2") ? .relay : .original
        let duration = study.duration
        let painter = try AfterglowPainter(study: study)
        try painter.audit()
        let checkpoints = study == .original
            ? [("phrase", 2.8), ("handoff", 4.55), ("trail", 7.8), ("final", 12.7), ("expired", 15.8)]
            : [("phrase", 3.4), ("outline", 4.78), ("handoff", 5.15), ("sweep", 9.35),
               ("unfurl", 13.75), ("final", 16.9), ("hero", 18.0), ("expired", 19.95)]
        for (name, time) in checkpoints {
            let image = try painter.still(time: time)
            let data = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])!
            try data.write(to: output.appendingPathComponent(name + ".png"))
        }
        for (name, size, reduced) in [("compact", CGSize(width: 640, height: 360), false),
                                      ("ultrawide", CGSize(width: 1600, height: 675), false),
                                      ("reduced-motion", stage, true)] {
            let image = try painter.still(time: study == .original ? 4.55 : 5.15, size: size, reducedMotion: reduced)
            try NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])!
                .write(to: output.appendingPathComponent(name + ".png"))
        }
        // Same timestamp, same pixels: no simulation history or view-local timer.
        let a = try painter.still(time: 7.8)
        _ = try painter.still(time: 12.7)
        let b = try painter.still(time: 7.8)
        guard a.dataProvider?.data == b.dataProvider?.data else { throw PrototypeError.validation("Nondeterministic seek") }
        print("PASS: phrase bounds, finite lifecycle, deterministic backward seek, no early phrase reveal, empty final state, compact/reduced-motion frames")
        if CommandLine.arguments.contains("--stills") { return }

        // New exports get unique names; never overwrite an existing review clip.
        let destination = output.appendingPathComponent("afterglow-\(study == .original ? "v1" : "v2")-\(Int(Date().timeIntervalSince1970)).mp4")
        let writer = try AVAssetWriter(outputURL: destination, fileType: .mp4)
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: Int(stage.width), AVVideoHeightKey: Int(stage.height),
            AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: 5_000_000,
                AVVideoExpectedSourceFrameRateKey: frameRate, AVVideoMaxKeyFrameIntervalKey: frameRate]
        ])
        input.expectsMediaDataInRealTime = false
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32ARGB,
            kCVPixelBufferWidthKey as String: Int(stage.width), kCVPixelBufferHeightKey as String: Int(stage.height),
            kCVPixelBufferCGImageCompatibilityKey as String: true,
            kCVPixelBufferCGBitmapContextCompatibilityKey as String: true
        ])
        guard writer.canAdd(input) else { throw PrototypeError.writer("Video input rejected") }
        writer.add(input)
        guard writer.startWriting() else { throw PrototypeError.writer(writer.error?.localizedDescription ?? "Cannot start") }
        writer.startSession(atSourceTime: .zero)
        let frames = Int(duration * Double(frameRate))
        for frame in 0..<frames {
            while !input.isReadyForMoreMediaData {
                guard writer.status == .writing else { throw PrototypeError.writer(writer.error?.localizedDescription ?? "Writer stopped") }
                try await Task.sleep(nanoseconds: 2_000_000)
            }
            try autoreleasepool {
                guard let pool = adaptor.pixelBufferPool else { throw PrototypeError.buffer }
                var pixel: CVPixelBuffer?
                guard CVPixelBufferPoolCreatePixelBuffer(nil, pool, &pixel) == kCVReturnSuccess, let pixel else { throw PrototypeError.buffer }
                CVPixelBufferLockBaseAddress(pixel, [])
                defer { CVPixelBufferUnlockBaseAddress(pixel, []) }
                guard let context = CGContext(data: CVPixelBufferGetBaseAddress(pixel), width: Int(stage.width), height: Int(stage.height),
                    bitsPerComponent: 8, bytesPerRow: CVPixelBufferGetBytesPerRow(pixel), space: CGColorSpaceCreateDeviceRGB(),
                    bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue) else { throw PrototypeError.context }
                painter.paint(in: context, size: stage, time: Double(frame) / Double(frameRate))
                guard adaptor.append(pixel, withPresentationTime: CMTime(value: Int64(frame), timescale: frameRate)) else {
                    throw PrototypeError.writer(writer.error?.localizedDescription ?? "Frame append failed")
                }
            }
            if frame % 180 == 0 { print("Rendered \(frame)/\(frames) frames") }
        }
        input.markAsFinished()
        writer.endSession(atSourceTime: CMTime(seconds: duration, preferredTimescale: frameRate))
        await writer.finishWriting()
        guard writer.status == .completed else { throw PrototypeError.writer(writer.error?.localizedDescription ?? "Export incomplete") }
        let asset = AVURLAsset(url: destination)
        let actual = try await asset.load(.duration)
        let tracks = try await asset.loadTracks(withMediaType: .video)
        guard let track = tracks.first else { throw PrototypeError.validation("No video track") }
        let size = try await track.load(.naturalSize)
        let fps = try await track.load(.nominalFrameRate)
        guard abs(actual.seconds - duration) < 0.05, size == stage, abs(fps - Float(frameRate)) < 0.1 else {
            throw PrototypeError.validation("Wrong video duration, size or frame rate")
        }
        print("PASS: \(actual.seconds)s, \(Int(size.width))×\(Int(size.height)), \(fps)fps; silent video")
        print(destination.path)
    }
}
