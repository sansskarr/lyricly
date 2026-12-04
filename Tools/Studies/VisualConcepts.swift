import SwiftUI
import AppKit

/// Three candidate directions for Visual, drawn as real frames for an owner decision.
/// Study code: not part of the shipping target.
struct ConceptInput {
    let previous: String
    let current: String
    let next: String
    let clock: SongClock
    let activeWord: Int
    let backdrop: CGImage
    let cover: CGImage
    let title: String
    let artist: String
}

/// Two working colours taken from a cover: a deep field and a vivid accent that is not the same hue.
struct CoverPalette {
    let field: Color
    let accent: Color
    let ink = Color(red: 0.985, green: 0.965, blue: 0.91)

    init(_ image: CGImage) {
        let side = 12
        var pixels = [UInt8](repeating: 0, count: side * side * 4)
        let context = CGContext(data: &pixels, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side * 4,
                                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        context?.draw(image, in: CGRect(x: 0, y: 0, width: side, height: side))
        var samples: [(h: CGFloat, s: CGFloat, b: CGFloat)] = []
        for index in stride(from: 0, to: pixels.count, by: 4) {
            let color = NSColor(deviceRed: CGFloat(pixels[index]) / 255, green: CGFloat(pixels[index + 1]) / 255,
                                blue: CGFloat(pixels[index + 2]) / 255, alpha: 1)
            var h: CGFloat = 0, s: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
            color.getHue(&h, saturation: &s, brightness: &b, alpha: &a)
            samples.append((h, s, b))
        }
        // The field is the cover's most common hue; the accent is its most vivid colour of a different hue.
        var bins = [Double](repeating: 0, count: 12)
        for sample in samples { bins[min(11, Int(sample.h * 12))] += Double(sample.s * (0.3 + sample.b)) }
        // A darkened orange or yellow is brown. If the cover holds a blue, violet or magenta worth using, the field takes that.
        let strongest = bins.max() ?? 1
        let cool = (6...10).filter { bins[$0] > strongest * 0.18 }.max { bins[$0] < bins[$1] }
        let home = CGFloat(cool ?? bins.indices.max { bins[$0] < bins[$1] } ?? 0) / 12 + 1 / 24
        func distance(_ a: CGFloat, _ b: CGFloat) -> CGFloat { min(abs(a - b), 1 - abs(a - b)) }
        let vivid = samples.filter { distance($0.h, home) > 0.10 }.max { $0.s * $0.b < $1.s * $1.b }
        field = Color(hue: Double(home), saturation: 0.78, brightness: 0.27)
        accent = Color(hue: Double(vivid?.h ?? (home + 0.5).truncatingRemainder(dividingBy: 1)), saturation: 0.82, brightness: 1.0)
    }
}

@MainActor enum ConceptKit {
    struct Item { let path: Path; let frame: CGRect; let index: Int; let symbol: String?; let symbolRect: CGRect }
    struct Block { var items: [Item] = []; var size: CGFloat = 0; var height: CGFloat = 0; var width: CGFloat = 0 }

    static func face(_ size: CGFloat, _ weight: NSFont.Weight) -> NSFont { NSFont.systemFont(ofSize: size, weight: weight) }

    static func symbols(_ words: [String]) -> [Int: String] {
        var result: [Int: String] = [:]
        for cue in VisualCueScore.cues(words: words, range: words.indices).sorted(by: { $0.anchor < $1.anchor }) {
            guard result.count < 2, !result.keys.contains(where: { abs($0 - cue.anchor) < 2 }) else { continue }
            if case .symbol(let name)? = VisualWordArt.mark(for: cue, words: words), VisualWordArt.nativeImage(name) != nil {
                let filled = name.hasSuffix(".fill") ? name : name + ".fill"
                result[cue.anchor] = VisualWordArt.nativeImage(filled) != nil ? filled : name
            }
        }
        return result
    }

    /// Balanced rows. `leading` true sets rows from x = 0; otherwise each row is centred on x = 0. Vertically centred on y = 0.
    static func block(_ line: String, size start: CGFloat, weight: NSFont.Weight, maxWidth: CGFloat, maxRows: Int,
                      symbolEm: CGFloat, withSymbols: Bool, leading: Bool = false, leadingEm: CGFloat = 1.10) -> Block {
        let words = line.split(whereSeparator: \.isWhitespace).map(String.init)
        guard !words.isEmpty else { return Block() }
        let marks = withSymbols ? symbols(words) : [:]
        var size = start
        for _ in 0..<10 {
            let font = face(size, weight)
            let shapes = words.map { GlyphOutline.shape($0, font: font) }
            let symbolSide = size * symbolEm, symbolGap = size * 0.16, gap = size * 0.27, lineHeight = size * leadingEm
            let widths = words.indices.map { shapes[$0].width + (marks[$0] == nil ? 0 : symbolGap + symbolSide) }
            let rows = StyleKit.balancedWrap(widths, gap: gap, limit: maxWidth)
            let widest = rows.map { row in row.reduce(CGFloat.zero) { $0 + widths[$1] } + CGFloat(row.count - 1) * gap }.max() ?? 0
            if rows.count > maxRows || widest > maxWidth + 1 { size *= 0.90; continue }
            var result = Block(size: size, height: CGFloat(rows.count) * lineHeight, width: widest)
            for (rowIndex, row) in rows.enumerated() {
                let width = row.reduce(CGFloat.zero) { $0 + widths[$1] } + CGFloat(row.count - 1) * gap
                var x = leading ? 0 : -width / 2
                let baseline = -result.height / 2 + CGFloat(rowIndex) * lineHeight + size * 0.84
                for index in row {
                    let frame = CGRect(x: x, y: baseline - size * 0.76, width: shapes[index].width, height: size * 0.96)
                    let slot = CGRect(x: x + shapes[index].width + symbolGap, y: baseline - size * 0.36 - symbolSide / 2, width: symbolSide, height: symbolSide)
                    // Heavy system faces are built from overlapping pieces; merge them so an edge is one clean line.
                    let outline = Path(shapes[index].path.cgPath.normalized(using: .winding)).offsetBy(dx: x, dy: baseline)
                    result.items.append(Item(path: outline, frame: frame, index: index,
                                             symbol: marks[index], symbolRect: slot))
                    x += widths[index] + gap
                }
            }
            return result
        }
        return Block()
    }
}

// MARK: 1 · Glass

/// Lyrics as glass lettering over the living cover. Unsung words are clear glass that bends the
/// cover's colours; sung words fill with light from inside; symbols are glass medallions.
struct GlassConcept: View {
    let input: ConceptInput

    var body: some View {
        Canvas { c, size in
            let full = CGRect(origin: .zero, size: size)
            c.draw(Image(decorative: input.backdrop, scale: 1), in: full)
            c.fill(Path(full), with: .color(.black.opacity(0.16)))
            c.fill(Path(full), with: .radialGradient(Gradient(colors: [.clear, .black.opacity(0.36)]),
                center: CGPoint(x: size.width / 2, y: size.height / 2), startRadius: 220, endRadius: 760))
            let now = ConceptKit.block(input.current, size: 112, weight: .heavy, maxWidth: 960, maxRows: 3, symbolEm: 0.86, withSymbols: true, leadingEm: 1.14)
            let before = ConceptKit.block(input.previous, size: 44, weight: .bold, maxWidth: 900, maxRows: 1, symbolEm: 0, withSymbols: false)
            let after = ConceptKit.block(input.next, size: 44, weight: .bold, maxWidth: 900, maxRows: 1, symbolEm: 0, withSymbols: false)
            let centre = CGPoint(x: 600, y: 337.5)
            for (block, y) in [(before, centre.y - now.height / 2 - 64), (after, centre.y + now.height / 2 + 64)] {
                var quiet = c
                quiet.translateBy(x: centre.x, y: y)
                for item in block.items { pane(quiet, item.path, in: full, origin: CGPoint(x: centre.x, y: y), strength: 0.55, lit: 0, edge: nil) }
            }
            var stage = c
            stage.translateBy(x: centre.x, y: centre.y)
            for item in now.items {
                let progress = input.clock.progress(item.index)
                let active = input.clock.since(item.index) >= 0 && progress < 1
                let span = item.symbol == nil ? item.frame : item.frame.union(item.symbolRect)
                let edge: CGFloat? = active ? span.minX + span.width * progress : nil
                pane(stage, item.path, in: full, origin: centre, strength: 1, lit: progress, edge: edge)
                guard let name = item.symbol else { continue }
                // A glass medallion carries the symbol; it takes the same light as its word.
                let disc = Path(ellipseIn: item.symbolRect)
                pane(stage, disc, in: full, origin: centre, strength: 1, lit: progress, edge: edge)
                let filled = progress >= 1 || (edge.map { $0 > item.symbolRect.midX } ?? false)
                let glyph = stage.resolve(Text(Image(systemName: name)).font(.system(size: item.symbolRect.width * 0.50, weight: .bold))
                    .foregroundColor(filled ? Color(red: 0.10, green: 0.09, blue: 0.14) : .white.opacity(0.92)))
                stage.draw(glyph, at: CGPoint(x: item.symbolRect.midX, y: item.symbolRect.midY), anchor: .center)
            }
        }
        .frame(width: 1200, height: 675)
    }

    /// One piece of glass. `lit` 0…1 is how much light is inside; `edge` is where the light has reached, while it is pouring.
    private func pane(_ c: GraphicsContext, _ shape: Path, in full: CGRect, origin: CGPoint, strength: Double, lit: Double, edge: CGFloat?) {
        let box = shape.boundingRect
        // It floats above the cover.
        c.drawLayer { layer in
            layer.addFilter(.blur(radius: 14)); layer.opacity = 0.34 * strength
            layer.fill(shape.offsetBy(dx: 0, dy: 10), with: .color(.black))
        }
        // The cover seen through it: enlarged, shifted and brighter, as a thick lens would show it.
        var inside = c
        inside.clip(to: shape)
        var bent = inside
        bent.translateBy(x: box.midX, y: box.midY)
        bent.scaleBy(x: 1.22, y: 1.22)
        bent.translateBy(x: -box.midX - origin.x - 14, y: -box.midY - origin.y - 10)
        bent.draw(Image(decorative: input.backdrop, scale: 1), in: full)
        inside.fill(shape, with: .color(.white.opacity(0.13 * strength)))
        inside.fill(shape, with: .linearGradient(Gradient(colors: [.white.opacity(0.34 * strength), .white.opacity(0.02)]),
                                                 startPoint: CGPoint(x: 0, y: box.minY), endPoint: CGPoint(x: 0, y: box.minY + box.height * 0.62)))
        // Light inside the glass.
        if lit > 0 {
            // The glow belongs only to the part that is lit; blur after clipping so it has no hard edge.
            c.drawLayer { layer in
                layer.blendMode = .plusLighter
                layer.addFilter(.blur(radius: 20)); layer.opacity = 0.50
                var part = layer
                if let edge { part.clip(to: Path(CGRect(x: box.minX - 4, y: box.minY - 20, width: max(0, edge - box.minX + 4), height: box.height + 40))) }
                part.fill(shape, with: .color(.white))
            }
            var filled = inside
            if let edge { filled.clip(to: Path(CGRect(x: box.minX - 4, y: box.minY - 20, width: edge - box.minX + 4, height: box.height + 40))) }
            filled.fill(shape, with: .linearGradient(Gradient(colors: [.white, Color(red: 0.985, green: 0.97, blue: 0.93)]),
                                                     startPoint: CGPoint(x: 0, y: box.minY), endPoint: CGPoint(x: 0, y: box.maxY)))
            // The front of the light is brighter than the light itself.
            if let edge {
                inside.drawLayer { layer in
                    layer.blendMode = .plusLighter
                    layer.addFilter(.blur(radius: 7))
                    layer.fill(Path(CGRect(x: edge - 5, y: box.minY - 10, width: 12, height: box.height + 20)), with: .color(.white))
                }
            }
        }
        // The polished edge: bright where the room's light meets it, dark underneath.
        c.stroke(shape, with: .linearGradient(Gradient(stops: [.init(color: .white.opacity(0.95 * strength), location: 0),
                                                              .init(color: .white.opacity(0.30 * strength), location: 0.5),
                                                              .init(color: .white.opacity(0.10 * strength), location: 1)]),
                                              startPoint: CGPoint(x: box.minX, y: box.minY), endPoint: CGPoint(x: box.maxX, y: box.maxY)), lineWidth: 1.8)
        var under = c
        under.clip(to: shape)
        under.stroke(shape.offsetBy(dx: 0, dy: -2.5), with: .color(.black.opacity(0.14 * strength)), lineWidth: 2.4)
    }
}

// MARK: 2 · Poster

/// Every line set as a poster in the cover's own two colours: rows scaled to one column width,
/// the sung word on a block of accent, symbols at full word size.
struct PosterConcept: View {
    let input: ConceptInput

    var body: some View {
        Canvas { c, size in
            let palette = CoverPalette(input.cover)
            let full = CGRect(origin: .zero, size: size)
            c.fill(Path(full), with: .color(palette.field))
            // One large, quiet shape gives the field depth without becoming a picture.
            c.fill(Path(ellipseIn: CGRect(x: 640, y: 250, width: 900, height: 900)), with: .color(.white.opacity(0.045)))
            c.fill(Path(ellipseIn: CGRect(x: -420, y: -520, width: 820, height: 820)), with: .color(.black.opacity(0.16)))

            let words = input.current.split(whereSeparator: \.isWhitespace).map(String.init)
            let marks = ConceptKit.symbols(words)
            let reference: CGFloat = 100
            let font = ConceptKit.face(reference, .black)
            let shapes = words.map { GlyphOutline.shape($0.uppercased(), font: font) }
            let gap = reference * 0.24, symbolEm: CGFloat = 0.80
            let widths = words.indices.map { shapes[$0].width + (marks[$0] == nil ? 0 : reference * (symbolEm + 0.14)) }
            let total = widths.reduce(0, +) + CGFloat(words.count - 1) * gap
            let wanted = CGFloat(min(4, max(2, Int((Double(words.count) / 2).rounded(.up)))))
            let rows = StyleKit.balancedWrap(widths, gap: gap, limit: max(widths.max() ?? 0, total / wanted * 1.12))
            // Every row is scaled to the same measure: the block is the composition.
            let measure: CGFloat = 900
            let rowWidths = rows.map { row in row.reduce(CGFloat.zero) { $0 + widths[$1] } + CGFloat(row.count - 1) * gap }
            var scales = rowWidths.map { min(2.3, measure / max(1, $0)) }
            let heights = scales.map { reference * $0 * 0.84 }
            let fit = min(1, 500 / max(1, heights.reduce(0, +) + CGFloat(rows.count - 1) * 14))
            scales = scales.map { $0 * fit }
            let blockHeight = scales.reduce(CGFloat.zero) { $0 + reference * $1 * 0.84 } + CGFloat(rows.count - 1) * 14
            var y = 337.5 - blockHeight / 2 + 10
            for (rowIndex, row) in rows.enumerated() {
                let k = scales[rowIndex]
                let rowHeight = reference * k * 0.84
                var x = 600 - rowWidths[rowIndex] * k / 2
                for index in row {
                    let progress = input.clock.progress(index)
                    let sung = input.clock.since(index) >= 0
                    let active = sung && progress < 1
                    var word = c
                    word.translateBy(x: x, y: y + rowHeight * 0.92)
                    word.scaleBy(x: k, y: k)
                    let frame = CGRect(x: 0, y: -reference * 0.76, width: widths[index], height: reference * 0.86)
                    if active {
                        // The word being sung sits on a block of the accent, set a degree off square.
                        var plate = word
                        plate.translateBy(x: frame.midX, y: frame.midY); plate.rotate(by: .degrees(-1.6)); plate.translateBy(x: -frame.midX, y: -frame.midY)
                        plate.fill(Path(roundedRect: frame.insetBy(dx: -reference * 0.10, dy: -reference * 0.07), cornerRadius: reference * 0.10), with: .color(palette.accent))
                    }
                    let ink: Color = active ? StyleKit.mix(palette.field, .black, 0.45) : (sung ? palette.ink : palette.ink.opacity(0.20))
                    word.fill(shapes[index].path, with: .color(ink))
                    if let name = marks[index] {
                        let side = reference * symbolEm
                        let glyph = word.resolve(Text(Image(systemName: name)).font(.system(size: side * 0.86, weight: .black))
                            .foregroundColor(active ? StyleKit.mix(palette.field, .black, 0.45) : (sung ? palette.accent : palette.ink.opacity(0.20))))
                        word.draw(glyph, at: CGPoint(x: shapes[index].width + reference * 0.14 + side / 2, y: -reference * 0.34), anchor: .center)
                    }
                    x += (widths[index] + gap) * k
                }
                y += rowHeight + 14
            }
            // The poster's small print.
            let credit = c.resolve(Text("\(input.title)  \u{2014}  \(input.artist)".uppercased()).font(.system(size: 12, weight: .bold)).tracking(2.4)
                .foregroundColor(palette.ink.opacity(0.62)))
            c.draw(credit, at: CGPoint(x: 150, y: 46), anchor: .leading)
            c.fill(Path(CGRect(x: 150, y: 628, width: 900, height: 2)), with: .color(palette.ink.opacity(0.16)))
            let line = min(1, max(0, input.clock.since(0) / (Double(words.count) * 0.55)))
            c.fill(Path(CGRect(x: 150, y: 628, width: 900 * line, height: 2)), with: .color(palette.accent))
        }
        .frame(width: 1200, height: 675)
    }
}

// MARK: 3 · Cover as hero

/// The album cover large and lit on the left, the lyric running beside it.
struct CoverConcept: View {
    let input: ConceptInput

    var body: some View {
        Canvas { c, size in
            let full = CGRect(origin: .zero, size: size)
            c.draw(Image(decorative: input.backdrop, scale: 1), in: full)
            c.fill(Path(full), with: .color(.black.opacity(0.36)))
            c.fill(Path(full), with: .radialGradient(Gradient(colors: [.clear, .black.opacity(0.40)]),
                center: CGPoint(x: size.width / 2, y: size.height / 2), startRadius: 240, endRadius: 780))

            // The sleeve.
            let sleeve = CGRect(x: 104, y: 122, width: 372, height: 372)
            let shape = Path(roundedRect: sleeve, cornerRadius: 26, style: .continuous)
            c.drawLayer { layer in
                layer.addFilter(.blur(radius: 38)); layer.opacity = 0.62
                layer.fill(shape.offsetBy(dx: 0, dy: 30), with: .color(.black))
            }
            var art = c
            art.clip(to: shape)
            art.draw(Image(decorative: input.cover, scale: 1), in: sleeve)
            art.fill(shape, with: .linearGradient(Gradient(colors: [.white.opacity(0.22), .white.opacity(0), .black.opacity(0.16)]),
                                                  startPoint: CGPoint(x: sleeve.minX, y: sleeve.minY), endPoint: CGPoint(x: sleeve.maxX, y: sleeve.maxY)))
            c.stroke(shape, with: .linearGradient(Gradient(colors: [.white.opacity(0.55), .white.opacity(0.08)]),
                                                  startPoint: CGPoint(x: sleeve.minX, y: sleeve.minY), endPoint: CGPoint(x: sleeve.maxX, y: sleeve.maxY)), lineWidth: 1.4)
            // Its reflection in a dark, polished surface.
            var mirror = c
            mirror.clipToLayer { mask in
                mask.fill(Path(CGRect(x: sleeve.minX, y: sleeve.maxY + 8, width: sleeve.width, height: 110)), with: .linearGradient(
                    Gradient(colors: [.black.opacity(0.34), .black.opacity(0)]), startPoint: CGPoint(x: 0, y: sleeve.maxY + 8), endPoint: CGPoint(x: 0, y: sleeve.maxY + 118)))
            }
            mirror.translateBy(x: 0, y: sleeve.maxY * 2 + 8)
            mirror.scaleBy(x: 1, y: -1)
            mirror.clip(to: shape)
            mirror.addFilter(.blur(radius: 3))
            mirror.draw(Image(decorative: input.cover, scale: 1), in: sleeve)

            c.draw(c.resolve(Text(input.title).font(.system(size: 23, weight: .bold)).foregroundColor(.white.opacity(0.96))),
                   at: CGPoint(x: sleeve.minX + 2, y: 596), anchor: .leading)
            c.draw(c.resolve(Text(input.artist).font(.system(size: 18, weight: .medium)).foregroundColor(.white.opacity(0.62))),
                   at: CGPoint(x: sleeve.minX + 2, y: 624), anchor: .leading)

            // The lyric, set from the left beside the sleeve.
            let column: CGFloat = 560, left: CGFloat = 548
            let now = ConceptKit.block(input.current, size: 84, weight: .bold, maxWidth: column, maxRows: 3, symbolEm: 0.72, withSymbols: true, leading: true)
            let before = ConceptKit.block(input.previous, size: 40, weight: .bold, maxWidth: column, maxRows: 2, symbolEm: 0, withSymbols: false, leading: true)
            let after = ConceptKit.block(input.next, size: 40, weight: .bold, maxWidth: column, maxRows: 2, symbolEm: 0, withSymbols: false, leading: true)
            let centreY: CGFloat = 318
            for (block, y) in [(before, centreY - now.height / 2 - 44 - before.height / 2), (after, centreY + now.height / 2 + 44 + after.height / 2)] {
                var union = Path()
                for item in block.items { union.addPath(item.path) }
                c.drawLayer { layer in
                    layer.addFilter(.blur(radius: 1.4)); layer.opacity = 0.36
                    layer.translateBy(x: left, y: y)
                    layer.fill(union, with: .color(.white))
                }
            }
            var stage = c
            stage.translateBy(x: left, y: centreY)
            for item in now.items {
                let progress = input.clock.progress(item.index)
                let sung = input.clock.since(item.index) >= 0
                let active = sung && progress < 1
                let span = item.symbol == nil ? item.frame : item.frame.union(item.symbolRect)
                let shading: GraphicsContext.Shading
                if active {
                    let edge = span.minX + span.width * progress, feather = max(14, span.width * 0.09)
                    shading = .linearGradient(Gradient(colors: [.white.opacity(0.98), .white.opacity(0.38)]),
                                              startPoint: CGPoint(x: edge - feather, y: 0), endPoint: CGPoint(x: edge + feather, y: 0))
                } else { shading = .color(.white.opacity(sung ? 0.98 : 0.38)) }
                stage.fill(item.path, with: shading)
                guard let name = item.symbol else { continue }
                var glyph = stage.resolve(Text(Image(systemName: name)).font(.system(size: now.size * 0.58, weight: .bold)))
                glyph.shading = .color(.white.opacity(progress >= 1 ? 0.98 : 0.38))
                stage.draw(glyph, at: CGPoint(x: item.symbolRect.midX, y: item.symbolRect.midY), anchor: .center)
            }
        }
        .frame(width: 1200, height: 675)
    }
}
