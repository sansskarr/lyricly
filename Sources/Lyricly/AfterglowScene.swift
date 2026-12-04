import SwiftUI
import AppKit
import CoreText

/// Playback-time rendering shared by dashboard, Live View and saver. Glyph
/// textures are cached at phrase entry; frames only transform and composite.
struct AfterglowScene: View {
    let lines: [AfterglowLine]
    let playbackTime: Double
    let typography: StudioTypography
    let density: StudioDensity
    let typeScale: CGFloat
    let palette: StudioPalette
    let settings: StudioSettings
    let motionAmount: Double

    var body: some View {
        let phrases = AfterglowScore.visible(AfterglowScore.phrases(lines: lines, fullLine: settings.composition == .reading), at: playbackTime)
        let paintings = phrases.map {
            AfterglowGlyphCache.painting(for: $0, typography: typography, density: density,
                scale: typeScale, palette: palette, settings: settings)
        }
        Canvas(rendersAsynchronously: true) { context, size in
            context.withCGContext { cg in
                cg.saveGState()
                // SwiftUI is top-down, CoreText and the approved study are up.
                cg.translateBy(x: 0, y: size.height)
                cg.scaleBy(x: 1, y: -1)
                let fit = min(size.width / 1280, size.height / 720)
                cg.translateBy(x: (size.width - 1280 * fit) / 2, y: (size.height - 720 * fit) / 2)
                cg.scaleBy(x: fit, y: fit)
                cg.clip(to: CGRect(x: 0, y: 0, width: 1280, height: 720))
                AfterglowPainting.drawFrame(phrases: phrases, paintings: paintings, in: cg, time: playbackTime, motion: motionAmount)
                cg.restoreGState()
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(phrases.last(where: { playbackTime < $0.end })?.words.joined(separator: " ") ?? "")
    }
}

@MainActor private enum AfterglowGlyphCache {
    private struct Key: Hashable {
        let text: [String]
        let typography: StudioTypography
        let density: StudioDensity
        let scale: CGFloat
        let palette: StudioPalette
        let spacing: StudioLetterSpacing
        let letterCase: StudioLetterCase
        let fullLine: Bool
    }
    private static var entries: [Key: AfterglowPainting] = [:]
    private static var order: [Key] = []
    static func painting(for phrase: AfterglowPhrase, typography: StudioTypography, density: StudioDensity,
                         scale: CGFloat, palette: StudioPalette, settings: StudioSettings) -> AfterglowPainting {
        let key = Key(text: phrase.words, typography: typography, density: density, scale: scale,
                      palette: palette, spacing: settings.letterSpacing, letterCase: settings.letterCase,
                      fullLine: settings.composition == .reading)
        if let found = entries[key] { return found }
        let painting = AfterglowPainting(words: phrase.words, typography: typography, density: density,
                                         scale: scale, palette: palette, settings: settings)
        entries[key] = painting
        order.append(key)
        // A byte budget as well as a count bound protects long-script rows.
        while order.count > 12 || entries.values.reduce(0, { $0 + $1.byteCost }) > 32 * 1024 * 1024 && order.count > 1 {
            entries.removeValue(forKey: order.removeFirst())
        }
        return painting
    }
}

/// CoreText uses fallback fonts and complete shaped rows for non-Latin lyrics.
/// Readable glyph paths never deform. Only their retiring copies are stretched.
final class AfterglowPainting {
    struct Unit {
        let path: CGPath
        let box: CGRect
        let origin: CGPoint
        let range: Range<Int>
        let edge: CGImage?
        let bloom: CGImage?
        let textureRect: CGRect
        let sharp: CGImage?
        let emitters: [CGPoint]
    }
    let units: [Unit]
    let ink: CGColor
    let accent: CGColor
    let light: CGColor
    let filamentGradient: CGGradient?
    var byteCost: Int { units.reduce(0) { $0 + ($1.edge.map { $0.bytesPerRow * $0.height } ?? 0) + ($1.bloom.map { $0.bytesPerRow * $0.height } ?? 0) + ($1.sharp.map { $0.bytesPerRow * $0.height } ?? 0) } }
    var readingBounds: CGRect { units.reduce(CGRect.null) { $0.union($1.box.offsetBy(dx: $1.origin.x, dy: $1.origin.y)) } }

    @MainActor init(words: [String], typography: StudioTypography, density: StudioDensity,
                   scale: CGFloat, palette: StudioPalette, settings: StudioSettings) {
        let accentColor = NSColor(palette.accent).usingColorSpace(.deviceRGB) ?? .systemPink
        accent = accentColor.cgColor
        ink = NSColor(palette.lyricInk).cgColor
        let lightColor = accentColor.blended(withFraction: 0.72, of: NSColor(palette.lyricInk)) ?? accentColor
        light = lightColor.cgColor
        filamentGradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
            colors: [accentColor.withAlphaComponent(0).cgColor, accentColor.cgColor, lightColor.cgColor] as CFArray,
            locations: [0, 0.55, 1])
        let text = words.map { settings.letterCase.apply($0) }
        let native = KineticPhrase.needsNativeShaping(text.joined(separator: " "))
        let densityScale: CGFloat = density == .compact ? 0.92 : density == .monumental ? 1.08 : 1
        let safeScale = (scale.isFinite ? min(1.4, max(0.65, scale)) : 1) * densityScale
        let styledFont: (CGFloat) -> NSFont = { typography.nativeFont(size: $0) }
        func line(_ string: String, size: CGFloat) -> CTLine {
            CTLineCreateWithAttributedString(NSAttributedString(string: string, attributes: [
                .font: styledFont(size), .kern: native ? 0 : size * settings.letterSpacing.em,
                NSAttributedString.Key(kCTForegroundColorFromContextAttributeName as String): true
            ]))
        }
        func width(_ string: String, size: CGFloat) -> CGFloat { CGFloat(CTLineGetTypographicBounds(line(string, size: size), nil, nil, nil)) }
        var source: [(line: CTLine, origin: CGPoint, range: Range<Int>)] = []
        let full = settings.composition == .reading || native || words.count > 7
        if full {
            let string = text.joined(separator: " ")
            var size: CGFloat = 94 * safeScale
            var rows: [CTLine] = []
            for _ in 0..<24 {
                let attributed = NSAttributedString(string: string, attributes: [
                    .font: styledFont(size), .kern: native ? 0 : size * settings.letterSpacing.em,
                    NSAttributedString.Key(kCTForegroundColorFromContextAttributeName as String): true
                ])
                let typesetter = CTTypesetterCreateWithAttributedString(attributed)
                rows = []
                var start = 0
                while start < attributed.length {
                    let count = max(1, CTTypesetterSuggestLineBreak(typesetter, start, 960))
                    rows.append(CTTypesetterCreateLine(typesetter, CFRange(location: start, length: min(count, attributed.length - start))))
                    start += count
                }
                if CGFloat(rows.count) * size * 1.26 <= 380 && rows.allSatisfy({ CTLineGetTypographicBounds($0, nil, nil, nil) <= 960 }) { break }
                size *= 0.85
            }
            for (index, row) in rows.enumerated() {
                let advance = CGFloat(CTLineGetTypographicBounds(row, nil, nil, nil))
                let y = 350 + CGFloat(rows.count - 1) * size * 0.63 - CGFloat(index) * size * 1.26
                let stringRange = CTLineGetStringRange(row)
                var offset = 0
                let rowWords = text.indices.filter { word in
                    let start = offset
                    offset += text[word].utf16.count + 1
                    return start < stringRange.location + stringRange.length && offset > stringRange.location
                }
                let range = (rowWords.first ?? 0)..<((rowWords.last ?? max(0, words.count - 1)) + 1)
                source.append((row, CGPoint(x: 640 - advance / 2, y: y), range))
            }
        } else {
            let bottomCount = text.count == 1 ? 1 : (text.count >= 4 && text[text.count - 2].lowercased() == "like" ? 2 : 1)
            let split = text.count - bottomCount
            let rows = split == 0 ? [text.indices] : [0..<split, split..<text.count]
            for (index, range) in rows.enumerated() {
                let bottom = index == rows.count - 1
                let nominal: CGFloat = (bottom ? 142 : 76) * safeScale
                let gap = nominal * 0.21
                let measured = range.reduce(CGFloat(0)) { $0 + width(text[$1], size: nominal) } + CGFloat(max(0, range.count - 1)) * gap
                let fit = min(1, 960 / max(1, measured))
                let size = nominal * fit
                let advances = range.map { width(text[$0], size: size) }
                let total = advances.reduce(0, +) + CGFloat(max(0, range.count - 1)) * gap * fit
                var x = 640 - total / 2
                for (offset, word) in range.enumerated() {
                    source.append((line(text[word], size: size), CGPoint(x: x, y: rows.count == 1 ? 300 : bottom ? 237 : 401), word..<(word + 1)))
                    x += advances[offset] + gap * fit
                }
            }
        }
        let inkColor = ink
        units = source.map { line, origin, range in
            let path = Self.path(line)
            let bitmap = Self.needsBitmap(line)
            let box = bitmap ? CTLineGetBoundsWithOptions(line, .useOpticalBounds) : path.boundingBoxOfPath
            let rect = box.insetBy(dx: -48, dy: -48)
            return Unit(path: path, box: box, origin: origin, range: range,
                        edge: Self.texture(path: path, rect: rect, color: lightColor.cgColor, edge: true),
                        bloom: Self.texture(path: path, rect: rect, color: accentColor.cgColor, edge: false, line: bitmap ? line : nil, diffuse: true), textureRect: rect,
                        sharp: bitmap ? Self.texture(path: path, rect: rect, color: inkColor, edge: false, line: line, blurred: false) : nil,
                        emitters: Self.emitters(path, box: box))
        }
    }

    /// A bounded set of actual glyph contour points becomes the light's roots.
    /// This works for complete shaped rows as well as individual Latin words.
    private static func emitters(_ path: CGPath, box: CGRect) -> [CGPoint] {
        guard !box.isNull, !box.isEmpty else { return [] }
        var points: [CGPoint] = []
        path.applyWithBlock { element in
            let e = element.pointee
            switch e.type {
            case .moveToPoint, .addLineToPoint: points.append(e.points[0])
            case .addQuadCurveToPoint: points.append(e.points[1])
            case .addCurveToPoint: points.append(e.points[2])
            case .closeSubpath: break
            @unknown default: break
            }
        }
        // Colour glyphs have no outline: retain their optical bounds as roots.
        if points.isEmpty {
            return (0..<8).map { CGPoint(x: box.minX + box.width * CGFloat($0) / 7, y: box.midY) }
        }
        points.sort { $0.x == $1.x ? $0.y < $1.y : $0.x < $1.x }
        let count = min(28, max(10, Int(box.width / 18)))
        return (0..<count).map { points[min(points.count - 1, $0 * points.count / count)] }
    }

    private static func path(_ line: CTLine) -> CGPath {
        let result = CGMutablePath()
        for run in CTLineGetGlyphRuns(line) as! [CTRun] {
            let count = CTRunGetGlyphCount(run)
            var glyphs = [CGGlyph](repeating: 0, count: count)
            var points = [CGPoint](repeating: .zero, count: count)
            CTRunGetGlyphs(run, CFRange(location: 0, length: count), &glyphs)
            CTRunGetPositions(run, CFRange(location: 0, length: count), &points)
            let font = (CTRunGetAttributes(run) as NSDictionary)[kCTFontAttributeName] as! CTFont
            for index in 0..<count {
                if let glyph = CTFontCreatePathForGlyph(font, glyphs[index], nil) {
                    result.addPath(glyph, transform: CGAffineTransform(translationX: points[index].x, y: points[index].y))
                }
            }
        }
        return result
    }

    private static func needsBitmap(_ line: CTLine) -> Bool {
        (CTLineGetGlyphRuns(line) as! [CTRun]).contains { run in
            let font = (CTRunGetAttributes(run) as NSDictionary)[kCTFontAttributeName] as! CTFont
            return CTFontGetSymbolicTraits(font).contains(.traitColorGlyphs)
        }
    }

    private static func texture(path: CGPath, rect: CGRect, color: CGColor, edge: Bool, line: CTLine? = nil, blurred: Bool = true, diffuse: Bool = false) -> CGImage? {
        guard !rect.isNull, rect.width.isFinite, rect.height.isFinite, rect.width > 0, rect.height > 0,
              rect.width < 1500, rect.height < 600,
              let c = CGContext(data: nil, width: Int(ceil(rect.width * (diffuse ? 0.5 : 1))), height: Int(ceil(rect.height * (diffuse ? 0.5 : 1))),
                bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        // Diffuse light contains no sharp detail; half-resolution caching
        // reduces both compositing bandwidth and the retained texture budget.
        if diffuse { c.scaleBy(x: 0.5, y: 0.5) }
        c.translateBy(x: -rect.minX, y: -rect.minY)
        if diffuse {
            // Cache only the soft shadow. Move the source outside the bitmap,
            // then bring its light back with a matching shadow offset.
            let displacement = rect.width + 100
            c.setShadow(offset: CGSize(width: displacement * 0.5, height: 0), blur: 11, color: color.copy(alpha: 0.85))
            c.translateBy(x: -displacement, y: 0)
        } else if blurred { c.setShadow(offset: .zero, blur: edge ? 4 : 8, color: color.copy(alpha: 0.8)) }
        if let line {
            c.setFillColor(color); c.textPosition = .zero; CTLineDraw(line, c)
            return c.makeImage()
        }
        c.addPath(path)
        if edge { c.setStrokeColor(color); c.setLineWidth(1.2); c.strokePath() }
        else { c.setFillColor(color); c.fillPath() }
        return c.makeImage()
    }

    /// One compositing path serves the app, saver and offline motion review.
    static func drawFrame(phrases: [AfterglowPhrase], paintings: [AfterglowPainting],
                          in c: CGContext, time: Double, motion: Double) {
        let visible = AfterglowScore.visible(phrases, at: time)
        let pairs = zip(phrases, paintings).filter { visible.contains($0.0) }
        // Light always sits behind the untouched native text face. Avoid a
        // rectangular exclusion mask, which cuts visible holes in the ribbon.
        let incoming = pairs.last(where: { time < $0.0.end })?.0
        for (phrase, painting) in pairs {
            // Ease old light into the background as the new lyric settles.
            // A phrase leaving into silence keeps its full luminous release.
            let handoff = incoming.map { $0.start >= phrase.end ? AfterglowScore.smooth((time - $0.start) / 0.55) : 0 } ?? 0
            painting.drawTrails(phrase, in: c, time: time, motion: motion, intensity: 1 - handoff * 0.55)
        }
        for (phrase, painting) in pairs {
            painting.drawWords(phrase, in: c, time: time, motion: motion)
        }
    }

    func drawWords(_ phrase: AfterglowPhrase, in c: CGContext, time: Double, motion: Double) {
        for (index, unit) in units.enumerated() {
            let intro = phrase.entrance(at: time, unit: index)
            let alpha = phrase.sharpOpacity(at: time, unit: index)
            guard alpha > 0 else { continue }
            let begin = phrase.boundaries[unit.range.lowerBound]
            let end = phrase.boundaries[unit.range.upperBound]
            let sung = AfterglowScore.smooth((time - begin) / 0.18)
            let past = AfterglowScore.smooth((time - end) / 0.3)
            c.saveGState()
            c.translateBy(x: unit.origin.x + CGFloat(phrase.centre - 640) + CGFloat((1 - intro) * 18 * motion),
                          y: unit.origin.y - CGFloat((1 - intro) * 9 * motion))
            if motion > 0, let bloom = unit.bloom {
                c.saveGState()
                c.setBlendMode(.screen)
                let focus = sung * (1 - past)
                c.setAlpha(CGFloat(alpha * (intro * (1 - intro) * 0.7 + focus * 0.22) * motion))
                c.draw(bloom, in: unit.textureRect)
                c.restoreGState()
            }
            c.setAlpha(CGFloat(alpha * (0.78 + sung * 0.22 - past * 0.10)))
            c.setShadow(offset: .zero, blur: 3, color: NSColor.black.withAlphaComponent(0.45).cgColor)
            if let sharp = unit.sharp { c.draw(sharp, in: unit.textureRect) }
            else { c.setFillColor(ink); c.addPath(unit.path); c.fillPath() }
            c.restoreGState()
        }
    }

    func drawTrails(_ phrase: AfterglowPhrase, in c: CGContext, time: Double, motion: Double, intensity: Double = 1) {
        guard motion > 0 else { return }
        let rootBudget = min(1.0, 66.0 / Double(max(1, units.reduce(0) { $0 + $1.emitters.count })))
        let flight = phrase.flight
        let bounds = readingBounds.offsetBy(dx: CGFloat(phrase.centre - 640), dy: 0)
        let centre = AfterglowPoint(x: Double(bounds.midX), y: Double(bounds.midY))
        for (index, unit) in units.enumerated() {
            let age = time - phrase.departure(unit: index)
            let hero = phrase.final && index == units.count - 1
            let lifetime = hero ? 2.55 : phrase.lifetime
            guard age >= 0, age < lifetime, !unit.box.isNull else { continue }
            let life = pow(1 - AfterglowScore.clamp(age / lifetime), hero ? 1.1 : 1.45)
            let entry = AfterglowScore.smooth(age / 0.17)
            if let edge = unit.edge {
                let held = AfterglowScore.smooth(age / 0.075) * (1 - AfterglowScore.smooth((age - 0.12) / 0.36))
                c.saveGState(); c.setBlendMode(.screen); c.setAlpha(CGFloat(held * 0.78 * motion * intensity))
                c.translateBy(x: unit.origin.x + CGFloat(phrase.centre - 640), y: unit.origin.y + CGFloat(age * 7 * motion))
                c.draw(edge, in: unit.textureRect); c.restoreGState()
            }
            // A single dissolving contour gives way to curved light. No stack
            // of readable copies competes with the incoming phrase.
            let dissolve = 1 - AfterglowScore.smooth(age / 0.5)
            if let bloom = unit.bloom, dissolve > 0 {
                c.saveGState()
                c.setBlendMode(.screen)
                c.setAlpha(CGFloat(entry * dissolve * 0.65 * motion * intensity))
                c.translateBy(x: unit.origin.x + CGFloat(phrase.centre - 640), y: unit.origin.y + CGFloat(age * 65 * flight.vertical * motion))
                c.draw(bloom, in: unit.textureRect)
                c.restoreGState()
            }
            // Each phrase selects its own trajectory and timing. All roots
            // still share that field, so the departing text becomes a ribbon.
            for (strand, root) in unit.emitters.enumerated() {
                let lane = Double(strand) / Double(max(1, unit.emitters.count - 1))
                let origin = CGPoint(x: unit.origin.x + CGFloat(phrase.centre - 640) + root.x,
                                     y: unit.origin.y + root.y)
                func position(_ clock: Double) -> CGPoint {
                    let point = flight.position(origin: AfterglowPoint(x: Double(origin.x), y: Double(origin.y)),
                        centre: centre, age: clock, lane: lane, hero: hero, motion: motion)
                    return CGPoint(x: point.x, y: point.y)
                }
                let window = flight.shutter * (hero ? 1.2 : 1)
                let head = position(age)
                let tail = position(max(0, age - window))
                let ribbon = CGMutablePath()
                ribbon.move(to: tail)
                for step in 1...24 {
                    let clock = max(0, age - window) + min(age, window) * Double(step) / 24
                    ribbon.addLine(to: position(clock))
                }
                let energy = life * entry * motion * intensity * rootBudget * (0.65 + 0.35 * sin(lane * .pi))
                c.saveGState()
                c.setBlendMode(.screen)
                c.setLineCap(.round)
                // Wide translucent bands merge into a luminous sheet. A thin
                // inner filament gives it a silk-like specular edge, without
                // per-frame blur or full-stage image compositing.
                for (width, opacity) in [(38.0, 0.028), (16.0, 0.065), (2.4, 0.19)] {
                    c.setLineWidth(CGFloat(width * (hero ? 1.25 : 1) * motion))
                    c.setStrokeColor(accent)
                    c.setAlpha(CGFloat(energy * opacity))
                    c.addPath(ribbon); c.strokePath()
                }
                c.setLineWidth(CGFloat((strand % 7 == 0 ? 1.15 : 0.55) * motion))
                c.setStrokeColor(light)
                c.setAlpha(CGFloat(energy * (strand % 7 == 0 ? 0.62 : 0.12)))
                c.addPath(ribbon)
                c.replacePathWithStrokedPath(); c.clip()
                if let gradient = filamentGradient {
                    c.drawLinearGradient(gradient, start: tail, end: head, options: [])
                }
                c.restoreGState()
            }
        }
    }
}
