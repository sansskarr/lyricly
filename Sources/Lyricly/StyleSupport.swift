import SwiftUI
import AppKit

/// The song position as every self-contained style reads it. No view-local timers:
/// a seek, a pause or a fresh surface reconstructs the same frame.
struct SongClock {
    let playbackTime: Double?
    let boundaries: [Double]?
    let wordPosition: Double
    let activeWord: Int

    /// Seconds since a word began; negative before it is sung.
    func since(_ word: Int) -> Double {
        if let time = playbackTime, time.isFinite, let bounds = boundaries,
           bounds.indices.contains(word), bounds[word].isFinite { return time - bounds[word] }
        guard wordPosition.isFinite else { return -1 }
        return (wordPosition - Double(word)) * 0.45
    }

    /// 0 before a word, 0…1 while it is sung, 1 after.
    func progress(_ word: Int) -> Double {
        if let time = playbackTime, time.isFinite, let bounds = boundaries,
           bounds.indices.contains(word), bounds.indices.contains(word + 1),
           bounds[word].isFinite, bounds[word + 1] > bounds[word] {
            return min(1, max(0, (time - bounds[word]) / (bounds[word + 1] - bounds[word])))
        }
        guard wordPosition.isFinite else { return 0 }
        return min(1, max(0, wordPosition - Double(word)))
    }

    /// Seconds since a word finished; negative while it is still to come or being sung.
    func sinceEnd(_ word: Int) -> Double {
        if let time = playbackTime, time.isFinite, let bounds = boundaries,
           bounds.indices.contains(word + 1), bounds[word + 1].isFinite { return time - bounds[word + 1] }
        guard wordPosition.isFinite else { return -1 }
        return (wordPosition - Double(word + 1)) * 0.45
    }

    /// Seconds since the line began.
    var lineAge: Double { since(0) }
    /// A steady clock for ambient motion that still freezes on pause.
    var ambient: Double { playbackTime ?? wordPosition * 0.45 }
}

/// Shared helpers for styles that paint a complete room.
@MainActor enum StyleKit {
    /// Lettering for the rooms (Neon, Karaoke, Spotlight). Each room has a natural face; every other
    /// choice a listener can make is a genuinely different face, never a silent repeat of another.
    static func roomFace(_ typography: StudioTypography, size: CGFloat, weight: NSFont.Weight,
                         natural: NSFontDescriptor.SystemDesign) -> NSFont {
        // Asked for many times in every frame; building a font from a descriptor is not cheap.
        let key = "\(typography.rawValue)|\(size)|\(weight.rawValue)|\(natural.rawValue)"
        if let kept = faces[key] { return kept }
        let font = makeRoomFace(typography, size: size, weight: weight, natural: natural)
        if faces.count > 96 { faces.removeAll(keepingCapacity: true) }
        faces[key] = font
        return font
    }

    private static var faces: [String: NSFont] = [:]

    private static func makeRoomFace(_ typography: StudioTypography, size: CGFloat, weight: NSFont.Weight,
                                     natural: NSFontDescriptor.SystemDesign) -> NSFont {
        let named: String? = switch typography {
        case .condensed: "HelveticaNeue-CondensedBlack"
        case .didone: "Didot-Bold"
        case .slab: "Rockwell-Bold"
        case .script: "SnellRoundhand-Black"
        default: nil
        }
        if let named, let font = NSFont(name: named, size: size) { return font }
        let design: NSFontDescriptor.SystemDesign = switch typography {
        case .editorial, .didone, .slab, .script: .serif
        case .mono: .monospaced
        case .rounded: .rounded
        default: natural
        }
        let base = NSFont.systemFont(ofSize: size, weight: weight)
        return base.fontDescriptor.withDesign(design).flatMap { NSFont(descriptor: $0, size: size) } ?? base
    }

    /// True when a presentation identity names a sung lyric, not the waiting marks or the song's card.
    /// Symbols, which interpret meaning, belong only to lyrics. Lives here so the screen saver has it too.
    nonisolated static func isLyricIdentity(_ identity: String) -> Bool {
        guard let last = identity.split(separator: "|").last else { return true }
        return !(last.hasPrefix("card-") || last.hasPrefix("gap-") || last.hasPrefix("intro-"))
    }

    static func hash(_ index: Int, _ salt: Int = 0) -> Double {
        var value = UInt64(truncatingIfNeeded: index &* 2_654_435_761 &+ salt &* 40_503 &+ 977)
        value ^= value >> 13; value = value &* 1_274_126_177; value ^= value >> 16
        return Double(value % 10_000) / 10_000
    }

    static func ease(_ value: Double) -> Double {
        guard value.isFinite else { return 0 }
        return 1 - pow(1 - min(1, max(0, value)), 3)
    }

    // Laying a string out is the most expensive single thing a frame can do, and the rooms draw the same
    // strings in the same faces frame after frame: key caps, flap letters, the deck's display. Each is laid
    // out once, in its colour, and reused.
    private struct Laid: Hashable {
        let string: String; let font: Font; let tracking: CGFloat; var color: Color?
        // A layout belongs to the scale and turn it was made at: the same string in a larger window, or on
        // a letter hung at another angle, is laid out for itself so its edges land where they would have.
        var a: Int = 0, b: Int = 0, c: Int = 0, d: Int = 0
        init(string: String, font: Font, tracking: CGFloat, in context: GraphicsContext? = nil) {
            self.string = string; self.font = font; self.tracking = tracking
            if let t = context?.transform {
                a = Int((t.a * 2000).rounded()); b = Int((t.b * 2000).rounded())
                c = Int((t.c * 2000).rounded()); d = Int((t.d * 2000).rounded())
            }
        }
    }
    private static var laid: [Laid: GraphicsContext.ResolvedText] = [:]
    private static var laidWidths: [Laid: CGFloat] = [:]

    /// `color` nil leaves the text in the context's own foreground, for callers that shade it themselves.
    static func text(_ string: String, font: Font, tracking: CGFloat = 0, color: Color?, in c: GraphicsContext) -> GraphicsContext.ResolvedText {
        var key = Laid(string: string, font: font, tracking: tracking, in: c)
        key.color = color
        if let kept = laid[key] { return kept }
        var text = Text(string).font(font)
        if tracking != 0 { text = text.tracking(tracking) }
        if let color { text = text.foregroundColor(color) }
        let resolved = c.resolve(text)
        if laid.count > 1500 { laid.removeAll(keepingCapacity: true) }
        laid[key] = resolved
        return resolved
    }

    /// The width of a string on one line, measured once.
    static func textWidth(_ string: String, font: Font, tracking: CGFloat = 0, in c: GraphicsContext) -> CGFloat {
        let key = Laid(string: string, font: font, tracking: tracking)
        if let kept = laidWidths[key] { return kept }
        let width = text(string, font: font, tracking: tracking, color: nil, in: c).measure(in: CGSize(width: 4000, height: 600)).width
        if laidWidths.count > 2000 { laidWidths.removeAll(keepingCapacity: true) }
        laidWidths[key] = width
        return width
    }

    // Colours derived from a theme are asked for dozens of times in every frame, and each derivation goes
    // through AppKit's colour conversion. The answer for the same question never changes, so it is kept.
    private struct Turn: Hashable { let color: Color; let degrees: Double; let saturation: Double; let brightness: Double }
    private struct Blend: Hashable { let color: Color; let other: Color; let amount: Double }
    private static var turns: [Turn: Color] = [:]
    private static var blends: [Blend: Color] = [:]

    static func turned(_ color: Color, by degrees: Double, saturation: Double = 1, brightness: Double = 1) -> Color {
        let key = Turn(color: color, degrees: degrees, saturation: saturation, brightness: brightness)
        if let kept = turns[key] { return kept }
        let base = NSColor(color).usingColorSpace(.deviceRGB) ?? .systemPink
        var h: CGFloat = 0, s: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        base.getHue(&h, saturation: &s, brightness: &b, alpha: &a)
        let hue = (h + degrees / 360).truncatingRemainder(dividingBy: 1)
        let result = Color(hue: hue < 0 ? hue + 1 : hue, saturation: min(1, s * saturation), brightness: min(1, b * brightness))
        if turns.count > 512 { turns.removeAll(keepingCapacity: true) }
        turns[key] = result
        return result
    }

    static func mix(_ color: Color, _ other: Color, _ amount: Double) -> Color {
        // Animated blends pass a new amount every frame; rounding keeps the table small and is far below
        // anything visible (one part in five hundred).
        let key = Blend(color: color, other: other, amount: (amount * 500).rounded() / 500)
        if let kept = blends[key] { return kept }
        let base = NSColor(color)
        let result = Color(nsColor: base.blended(withFraction: key.amount, of: NSColor(other)) ?? base)
        if blends.count > 2048 { blends.removeAll(keepingCapacity: true) }
        blends[key] = result
        return result
    }

    struct PlacedWord { let path: Path; let frame: CGRect; let index: Int }

    /// Greedy rows of word indices that fit within a width.
    nonisolated static func wrap(_ widths: [CGFloat], gap: CGFloat, limit: CGFloat) -> [[Int]] {
        var rows: [[Int]] = [[]]
        var run: CGFloat = 0
        for index in widths.indices {
            let proposed = rows[rows.count - 1].isEmpty ? widths[index] : run + gap + widths[index]
            if proposed > limit, !rows[rows.count - 1].isEmpty { rows.append([]); run = widths[index] } else { run = proposed }
            rows[rows.count - 1].append(index)
        }
        return rows
    }

    /// The same number of rows as a greedy wrap, but evened out so no line ends on an orphan.
    nonisolated static func balancedWrap(_ widths: [CGFloat], gap: CGFloat, limit: CGFloat) -> [[Int]] {
        let greedy = wrap(widths, gap: gap, limit: limit)
        guard greedy.count > 1 else { return greedy }
        var low = widths.max() ?? 0, high = limit
        var best = greedy
        for _ in 0..<18 {
            let middle = (low + high) / 2
            let attempt = wrap(widths, gap: gap, limit: middle)
            if attempt.count <= greedy.count { best = attempt; high = middle } else { low = middle }
        }
        return best
    }

    /// Words as glyph outlines in centred rows, shrunk until they fit the given box.
    static func rows(_ words: [String], font: (CGFloat) -> NSFont, size start: CGFloat, maxWidth: CGFloat,
                     maxHeight: CGFloat, maxRows: Int = 3, centre: CGPoint, gapEm: CGFloat = 0.30,
                     leadingEm: CGFloat = 1.14, balanced: Bool = false) -> (words: [PlacedWord], size: CGFloat, box: CGRect) {
        guard !words.isEmpty else { return ([], start, .zero) }
        var size = start
        var rows: [[Int]] = []
        var shapes: [GlyphOutline.Shape] = []
        for _ in 0..<8 {
            let face = font(size)
            shapes = words.map { GlyphOutline.shape($0, font: face) }
            rows = [[]]
            var width: CGFloat = 0
            let gap = size * gapEm
            for index in words.indices {
                let proposed = rows[rows.count - 1].isEmpty ? shapes[index].width : width + gap + shapes[index].width
                if proposed > maxWidth, !rows[rows.count - 1].isEmpty { rows.append([]); width = shapes[index].width }
                else { width = proposed }
                rows[rows.count - 1].append(index)
            }
            let widest = rows.map { row in row.reduce(CGFloat.zero) { $0 + shapes[$1].width } + CGFloat(row.count - 1) * gap }.max() ?? 0
            if balanced { rows = balancedWrap(shapes.map(\.width), gap: gap, limit: maxWidth) }
            if rows.count <= maxRows, widest <= maxWidth, CGFloat(rows.count) * size * leadingEm <= maxHeight { break }
            size *= 0.88
        }
        let gap = size * gapEm, leading = size * leadingEm
        let top = centre.y - CGFloat(rows.count) * leading / 2
        var placed: [PlacedWord] = []
        var box = CGRect.null
        for (rowIndex, row) in rows.enumerated() {
            let width = row.reduce(CGFloat.zero) { $0 + shapes[$1].width } + CGFloat(row.count - 1) * gap
            var x = centre.x - width / 2
            let baseline = top + CGFloat(rowIndex) * leading + size * 0.86
            for index in row {
                let frame = CGRect(x: x, y: baseline - size * 0.78, width: shapes[index].width, height: size * 0.98)
                placed.append(PlacedWord(path: shapes[index].path.offsetBy(dx: x, dy: baseline), frame: frame, index: index))
                box = box.union(frame)
                x += shapes[index].width + gap
            }
        }
        return (placed, size, box)
    }
}
