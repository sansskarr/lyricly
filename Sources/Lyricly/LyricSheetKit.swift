import SwiftUI
import AppKit

/// Shared setting for the lyric-sheet styles (Visual and Sleeve): words in balanced rows, each with a
/// fixed slot, and a reserved place beside any word that carries a symbol.
@MainActor enum LyricSheetKit {
    struct Item {
        let path: Path
        let frame: CGRect
        let index: Int
        let symbol: String?
        /// Where the symbol sits: a square beside the word, centred on the lettering.
        let symbolRect: CGRect
        /// The word and its symbol as one unit, for light that crosses both.
        var span: CGRect { symbol == nil ? frame : frame.union(symbolRect) }
    }

    struct Block {
        var items: [Item] = []
        var size: CGFloat = 0
        var height: CGFloat = 0
        var width: CGFloat = 0
        var union: Path {
            var path = Path()
            for item in items { path.addPath(item.path) }
            return path
        }
    }

    /// Typography shared by the sheet styles: bold system faces by design, or the listener's named face.
    static func face(_ typography: StudioTypography, size: CGFloat, weight: NSFont.Weight = .bold) -> NSFont {
        let key = "\(typography.rawValue)|\(size)|\(weight.rawValue)"
        if let kept = faces[key] { return kept }
        let font = makeFace(typography, size: size, weight: weight)
        if faces.count > 96 { faces.removeAll(keepingCapacity: true) }
        faces[key] = font
        return font
    }

    private static var faces: [String: NSFont] = [:]

    private static func makeFace(_ typography: StudioTypography, size: CGFloat, weight: NSFont.Weight) -> NSFont {
        if [.condensed, .didone, .slab, .script].contains(typography) { return typography.nativeFont(size: size) }
        let base = NSFont.systemFont(ofSize: size, weight: weight)
        let design: NSFontDescriptor.SystemDesign = typography == .rounded ? .rounded
            : (typography == .editorial ? .serif : (typography == .mono ? .monospaced : .default))
        return base.fontDescriptor.withDesign(design).flatMap { NSFont(descriptor: $0, size: size) } ?? base
    }

    /// Sets a line. Rows are balanced; `leading` sets them from x = 0, otherwise each is centred on x = 0.
    /// The block is centred vertically on y = 0. Type shrinks until it fits the measure and row limit.
    static func block(_ line: String, font: (CGFloat) -> NSFont, size start: CGFloat, maxWidth: CGFloat, maxRows: Int,
                      symbols: [Int: String] = [:], symbolEm: CGFloat = 0.84, leading: Bool = false,
                      leadingEm: CGFloat = 1.12, letterCase: StudioLetterCase = .original) -> Block {
        let words = line.split(whereSeparator: \.isWhitespace).map { letterCase.apply(String($0)) }
        guard !words.isEmpty else { return Block() }
        // Setting a line means measuring every glyph and balancing rows. A line is on screen for seconds
        // and is asked for sixty times in each of them, so the result is kept.
        let probe = font(start)
        let key = Key(words: words, face: probe.fontName, traits: "\(probe.fontDescriptor.symbolicTraits.rawValue)|\(probe.fontDescriptor.object(forKey: .traits) ?? "")",
                      start: start, maxWidth: maxWidth, maxRows: maxRows, symbols: symbols, symbolEm: symbolEm, leading: leading, leadingEm: leadingEm)
        if let kept = kept[key] { return kept }
        let block = compose(words, font: font, size: start, maxWidth: maxWidth, maxRows: maxRows, symbols: symbols,
                            symbolEm: symbolEm, leading: leading, leadingEm: leadingEm)
        if kept.count > 48 { kept.removeAll(keepingCapacity: true) }
        kept[key] = block
        return block
    }

    private struct Key: Hashable {
        let words: [String]; let face: String; let traits: String
        let start: CGFloat; let maxWidth: CGFloat; let maxRows: Int
        let symbols: [Int: String]; let symbolEm: CGFloat; let leading: Bool; let leadingEm: CGFloat
    }
    private static var kept: [Key: Block] = [:]

    private static func compose(_ words: [String], font: (CGFloat) -> NSFont, size start: CGFloat, maxWidth: CGFloat, maxRows: Int,
                                symbols: [Int: String], symbolEm: CGFloat, leading: Bool, leadingEm: CGFloat) -> Block {
        var size = start
        for _ in 0..<12 {
            let face = font(size)
            let shapes = words.map { GlyphOutline.shape($0, font: face) }
            let symbolSide = size * symbolEm, symbolGap = size * 0.15, gap = size * 0.27, lineHeight = size * leadingEm
            let widths = words.indices.map { shapes[$0].width + (symbols[$0] == nil ? 0 : symbolGap + symbolSide) }
            let rows = StyleKit.balancedWrap(widths, gap: gap, limit: maxWidth)
            let widest = rows.map { row in row.reduce(CGFloat.zero) { $0 + widths[$1] } + CGFloat(row.count - 1) * gap }.max() ?? 0
            if rows.count > maxRows || widest > maxWidth + 1 { size *= 0.90; continue }
            var result = Block(size: size, height: CGFloat(rows.count) * lineHeight, width: widest)
            for (rowIndex, row) in rows.enumerated() {
                let width = row.reduce(CGFloat.zero) { $0 + widths[$1] } + CGFloat(row.count - 1) * gap
                var x = leading ? 0 : -width / 2
                let baseline = -result.height / 2 + CGFloat(rowIndex) * lineHeight + size * 0.86
                for index in row {
                    let frame = CGRect(x: x, y: baseline - size * 0.76, width: shapes[index].width, height: size * 0.96)
                    let slot = CGRect(x: x + shapes[index].width + symbolGap, y: baseline - size * 0.355 - symbolSide / 2,
                                      width: symbolSide, height: symbolSide)
                    // Heavy system faces are drawn from overlapping pieces; merge them so an edge is one clean line.
                    let outline = Path(shapes[index].path.cgPath.normalized(using: .winding)).offsetBy(dx: x, dy: baseline)
                    result.items.append(Item(path: outline, frame: frame, index: index, symbol: symbols[index], symbolRect: slot))
                    x += widths[index] + gap
                }
            }
            return result
        }
        return Block()
    }
}
