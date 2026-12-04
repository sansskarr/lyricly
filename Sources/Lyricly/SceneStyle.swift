import SwiftUI
import AppKit

private extension Color {
    func studioMix(with other: Color, by amount: Double) -> Color {
        Color(nsColor: NSColor(self).blended(withFraction: amount, of: NSColor(other)) ?? NSColor(self))
    }
}

enum SceneStyle: String, CaseIterable, Identifiable, Codable {
    // "mercury" is a wire/preference value only. It was Y2K, then Afterglow, and is now Marquee;
    // keeping the value means an existing selection carries over instead of resetting.
    case ship, fisheye, mercury, visual, neon, flap, karaoke, stage, paper, sleeve
    // The edits: lyric videos as people cut them by hand, made live.
    case code, collage, poster, refrain, interface, groove, gather, scrawl, warp, focus
    // The immersive styles: pictures to be inside, not to look at.
    case kaleido, liquid, tunnel, bloom

    var id: String { rawValue }

    /// Ship and Fisheye are frozen: they keep their established intro, final-word and no-lyrics presentations.
    /// Every other style performs those moments in its own world.
    var usesLegacyStates: Bool { self == .ship || self == .fisheye }

    /// Styles that paint their own complete room and hold their own final frame.
    var ownsItsRoom: Bool { [.mercury, .neon, .flap, .karaoke, .stage, .paper, .code, .collage, .poster, .refrain, .interface, .groove, .gather, .scrawl, .warp, .focus].contains(self) || isImmersive }
    /// Styles made to fill the listener's whole view: continuous, turning, enveloping.
    var isImmersive: Bool { [.kaleido, .liquid, .tunnel, .bloom].contains(self) }
    /// Styles that already print the track inside their own world.
    /// The poster-like edits fill their whole sheet, often in light colours, and leave no corner for a credit.
    var printsTrackIdentity: Bool { [.mercury, .flap, .karaoke, .paper, .sleeve, .collage, .poster, .refrain, .interface, .groove, .gather, .scrawl, .warp].contains(self) }

    var name: String {
        switch self {
        case .ship: "Ship"
        case .fisheye: "Fisheye"
        case .mercury: "Marquee"
        case .visual: "Visual"
        case .neon: "Neon"
        case .flap: "Departures"
        case .karaoke: "Karaoke"
        case .stage: "Spotlight"
        case .paper: "Typewriter"
        case .sleeve: "Sleeve"
        case .code: "Source"
        case .collage: "Collage"
        case .poster: "Poster"
        case .refrain: "Refrain"
        case .interface: "Interface"
        case .groove: "Groove"
        case .gather: "Gather"
        case .scrawl: "Scrawl"
        case .warp: "Warp"
        case .focus: "Focus"
        case .kaleido: "Kaleidoscope"
        case .liquid: "Liquid"
        case .tunnel: "Tunnel"
        case .bloom: "Bloom"
        }
    }

    var badge: String {
        switch self {
        case .ship: "DEPTH WALL"
        case .fisheye: "LENS FOCUS"
        case .mercury: "NOW SHOWING"
        case .visual: "LIQUID GLASS"
        case .neon: "SIGN WRITING"
        case .flap: "SPLIT-FLAP"
        case .karaoke: "SING ALONG"
        case .stage: "LIVE STAGE"
        case .paper: "STRUCK IN INK"
        case .sleeve: "NOW PLAYING"
        case .code: "LIVE CODING"
        case .collage: "CUT AND PASTE"
        case .poster: "THREE INKS"
        case .refrain: "WORD PATTERNS"
        case .interface: "ON SCREEN"
        case .groove: "CUT IN RINGS"
        case .gather: "LETTERS ADRIFT"
        case .scrawl: "BY HAND"
        case .warp: "TWO INKS, BENT"
        case .focus: "ONE WORD"
        case .kaleido: "FOLDED COVER"
        case .liquid: "LIGHT SHOW"
        case .tunnel: "FREE FALL"
        case .bloom: "MANDALA"
        }
    }

    var sample: String {
        switch self {
        case .ship: "LYRIC WALL"
        case .fisheye: "LENS"
        case .mercury: "ONE NIGHT ONLY"
        case .visual: "A SONG IN PICTURES"
        case .neon: "OPEN LATE"
        case .flap: "NOW BOARDING"
        case .karaoke: "SING ALONG"
        case .stage: "ENCORE"
        case .paper: "DEAR LISTENER"
        case .sleeve: "SIDE ONE"
        case .code: "us.js"
        case .collage: "TORN PAGES"
        case .poster: "LOUD"
        case .refrain: "again, again"
        case .interface: "typing…"
        case .groove: "SPIN"
        case .gather: "come together"
        case .scrawl: "again!"
        case .warp: "WOW"
        case .focus: "now"
        case .kaleido: "TURN SLOWLY"
        case .liquid: "OIL AND LIGHT"
        case .tunnel: "KEEP FALLING"
        case .bloom: "OPEN"
        }
    }

    var description: String {
        switch self {
        case .ship: "A cinematic lyric wall drifting through depth."
        case .fisheye: "Lyrics wrap around a convex glass lens."
        case .mercury: "A theatre marquee at night. Letters go up as they are sung, inside a frame of chasing bulbs."
        case .visual: "The lyric as glass, lit from inside as it is sung, with a symbol that acts out each word it understands."
        case .neon: "A neon sign on a midnight wall. Each word strikes as it is sung."
        case .flap: "A split-flap departures board. Letters tumble into place word by word."
        case .karaoke: "A late-night karaoke tape. Outlined words fill with colour as they are sung, over a synth sunset."
        case .stage: "A live stage. A follow-spot finds each word as the crowd holds up its lights."
        case .paper: "A page in a typewriter. Every letter is struck as its word is sung."
        case .sleeve: "The album cover, large and lit, with the lyric running beside it."
        case .code: "The lyric typed as code, filmed close. A caret writes each word as it is sung and the lens swings to the next line."
        case .poster: "A printed poster that changes with every phrase: three inks, slabs of flat colour, type as large as the sheet allows."
        case .refrain: "An italic serif on flat colour, never simply written: words tumble, tile into wallpaper, run along the spokes of a sun."
        case .interface: "The lyric told through a phone: typed in a search bar, sent as a message, highlighted, spoken into a voice memo."
        case .groove: "Poster lettering cut from the grooves of a record. Every sung word sends a wave through the rings that shatters them into coloured dashes."
        case .gather: "Small coloured letters adrift on black. A word\u{2019}s letters slide together as it is sung, until the whole line has gathered."
        case .scrawl: "Scrawled by hand, every word in a different hand, written as it is sung and never holding still."
        case .warp: "A two-ink type poster that will not stay flat: halls of rows, words too large to fit, coils of outlines, letters thrown down as blocks."
        case .focus: "One word at a time, large and bright, over the cover seen through slow glass. The words just sung climb away above it; the next waits below."
        case .collage: "A sketchbook that will not sit still. The cover redrawn in pen, and every phrase lettered a different way as it is sung."
        case .kaleido: "The song's cover folded into a mandala that never repeats. Each sung word is caught in the glass and rings the circle."
        case .liquid: "A liquid light show: coloured oils drifting and joining over a lamp. Every word drops a ring into the dish."
        case .tunnel: "Falling slowly down a tunnel of light with no end. Each word leaves the page and comes toward you in echoes."
        case .bloom: "A mandala that opens with the line: every word lights the next ring of petals, until the whole flower is open."
        }
    }

    var colors: [Color] {
        switch self {
        case .ship:
            [Color(red: 0.38, green: 0.12, blue: 0.23), Color(red: 0.04, green: 0.06, blue: 0.11)]
        case .fisheye:
            [Color(red: 0.10, green: 0.12, blue: 0.17), Color(red: 0.04, green: 0.05, blue: 0.08)]
        case .mercury:
            [Color(red: 0.19, green: 0.052, blue: 0.087), Color(red: 0.035, green: 0.027, blue: 0.035)]
        case .visual:
            [Color(red: 0.15, green: 0.10, blue: 0.26), Color(red: 0.04, green: 0.07, blue: 0.10)]
        case .neon:
            [Color(red: 0.09, green: 0.04, blue: 0.10), Color(red: 0.02, green: 0.02, blue: 0.04)]
        case .flap:
            [Color(red: 0.10, green: 0.09, blue: 0.08), Color(red: 0.03, green: 0.03, blue: 0.035)]
        case .karaoke:
            [Color(red: 0.16, green: 0.05, blue: 0.22), Color(red: 0.02, green: 0.02, blue: 0.06)]
        case .stage:
            [Color(red: 0.06, green: 0.05, blue: 0.09), Color(red: 0.01, green: 0.01, blue: 0.02)]
        case .paper:
            [Color(red: 0.20, green: 0.13, blue: 0.08), Color(red: 0.05, green: 0.035, blue: 0.03)]
        case .sleeve:
            [Color(red: 0.14, green: 0.10, blue: 0.24), Color(red: 0.03, green: 0.04, blue: 0.08)]
        case .code:
            [Color(red: 0.08, green: 0.09, blue: 0.16), Color(red: 0.03, green: 0.03, blue: 0.05)]
        case .collage:
            [Color(red: 0.36, green: 0.16, blue: 0.06), Color(red: 0.08, green: 0.05, blue: 0.04)]
        case .poster:
            [Color(red: 0.50, green: 0.03, blue: 0.06), Color(red: 0.04, green: 0.04, blue: 0.04)]
        case .refrain:
            [Color(red: 0.26, green: 0.02, blue: 0.60), Color(red: 0.03, green: 0.02, blue: 0.06)]
        case .interface:
            [Color(red: 0.10, green: 0.22, blue: 0.42), Color(red: 0.04, green: 0.05, blue: 0.08)]
        case .groove:
            [Color(red: 0.42, green: 0.06, blue: 0.12), Color(red: 0.03, green: 0.03, blue: 0.04)]
        case .gather:
            [Color(red: 0.08, green: 0.08, blue: 0.20), Color(red: 0.02, green: 0.02, blue: 0.03)]
        case .scrawl:
            [Color(red: 0.14, green: 0.14, blue: 0.14), Color(red: 0.03, green: 0.03, blue: 0.03)]
        case .warp:
            [Color(red: 0.40, green: 0.26, blue: 0.22), Color(red: 0.05, green: 0.04, blue: 0.04)]
        case .focus:
            [Color(red: 0.16, green: 0.18, blue: 0.24), Color(red: 0.03, green: 0.03, blue: 0.05)]
        case .kaleido:
            [Color(red: 0.30, green: 0.08, blue: 0.34), Color(red: 0.03, green: 0.05, blue: 0.14)]
        case .liquid:
            [Color(red: 0.05, green: 0.20, blue: 0.36), Color(red: 0.20, green: 0.03, blue: 0.20)]
        case .tunnel:
            [Color(red: 0.26, green: 0.10, blue: 0.04), Color(red: 0.02, green: 0.02, blue: 0.08)]
        case .bloom:
            [Color(red: 0.22, green: 0.05, blue: 0.20), Color(red: 0.02, green: 0.06, blue: 0.10)]
        }
    }
}

enum StudioPalette: String, CaseIterable, Identifiable, Codable {
    case album, roseNoir, electric, monochrome, amber, ultraviolet, deepSea, moss

    var id: String { rawValue }
    /// Semantic roles, not a hue filter over the finished scene. Text stays
    /// neutral; graphics, focus planes and the receiver use coordinated accents.
    var accent: Color {
        self == .album ? Color(red: 0.98, green: 0.27, blue: 0.43) : colors[0]
    }
    var shadow: Color {
        self == .album ? Color(red: 0.10, green: 0.055, blue: 0.08) : colors[1]
    }
    var paper: Color { accent.studioMix(with: .white, by: 0.78) }
    var lyricInk: Color { Color(red: 0.97, green: 0.96, blue: 0.94) }
    var focusInk: Color { Color(red: 0.025, green: 0.025, blue: 0.04) }
    var receiverAccent: Color { accent.studioMix(with: .black, by: 0.58) }
    var name: String {
        switch self {
        case .album: "Album Adaptive"
        case .roseNoir: "Rose Noir"
        case .electric: "Electric Blue"
        case .monochrome: "Silver Screen"
        case .amber: "Amber Room"
        case .ultraviolet: "Ultraviolet"
        case .deepSea: "Deep Sea"
        case .moss: "Night Garden"
        }
    }
    var description: String {
        switch self {
        case .album: "Cover-art background with Lyricly's signature rose accents."
        case .roseNoir: "Warm crimson with a dark plum floor."
        case .electric: "Cool cobalt with a clear blue lift."
        case .monochrome: "Low-colour, high-contrast cinema."
        case .amber: "Honeyed highlights and tobacco shadow."
        case .ultraviolet: "Violet depth with a sharp lilac edge."
        case .deepSea: "Petrol blue fading into midnight teal."
        case .moss: "Muted green with an earthy black base."
        }
    }
    var colors: [Color] {
        switch self {
        case .album: [.clear, .clear]
        case .roseNoir: [Color(red: 0.95, green: 0.20, blue: 0.45), Color(red: 0.18, green: 0.03, blue: 0.15)]
        case .electric: [Color(red: 0.08, green: 0.55, blue: 1.0), Color(red: 0.04, green: 0.15, blue: 0.42)]
        case .monochrome: [Color(red: 0.84, green: 0.86, blue: 0.91), Color(red: 0.10, green: 0.11, blue: 0.14)]
        case .amber: [Color(red: 0.96, green: 0.57, blue: 0.18), Color(red: 0.22, green: 0.08, blue: 0.04)]
        case .ultraviolet: [Color(red: 0.62, green: 0.27, blue: 0.98), Color(red: 0.10, green: 0.04, blue: 0.25)]
        case .deepSea: [Color(red: 0.05, green: 0.56, blue: 0.66), Color(red: 0.02, green: 0.10, blue: 0.19)]
        case .moss: [Color(red: 0.35, green: 0.55, blue: 0.24), Color(red: 0.06, green: 0.12, blue: 0.07)]
        }
    }
    var hueRotation: Double {
        switch self {
        case .album, .roseNoir, .amber, .ultraviolet, .deepSea, .moss: 0
        case .electric: 28
        case .monochrome: 0
        }
    }
    var saturation: Double { self == .monochrome ? 0.08 : 1 }
    var overlayOpacity: Double {
        switch self {
        case .album: 0
        case .monochrome: 0.68
        case .roseNoir, .electric: 0.48
        case .amber, .ultraviolet, .deepSea, .moss: 0.54
        }
    }
}

enum StudioTypography: String, CaseIterable, Identifiable, Codable {
    // Retain all original preference values when adding new voices.
    case modern, rounded, editorial, mono, condensed, didone, slab, script

    var id: String { rawValue }
    var displayWeight: Font.Weight { self == .editorial || self == .script ? .semibold : .bold }
    var companionWeight: Font.Weight { self == .rounded ? .semibold : .medium }
    var name: String {
        switch self {
        case .modern: "Modern"
        case .rounded: "Soft Rounded"
        case .editorial: "Literary"
        case .mono: "Typewriter"
        case .condensed: "Poster"
        case .didone: "High Contrast"
        case .slab: "Slab Serif"
        case .script: "Roundhand"
        }
    }
    var description: String {
        switch self {
        case .modern: "A clear, contemporary sans."
        case .rounded: "Soft curves and generous forms."
        case .editorial: "Bookish serifs with an intimate rhythm."
        case .mono: "Fixed-width letters with a mechanical beat."
        case .condensed: "Tall, compressed letters with stage presence."
        case .didone: "Fine hairlines and dramatic serif contrast."
        case .slab: "Heavy square serifs with a warm, retro voice."
        case .script: "Flowing calligraphy for quieter songs."
        }
    }
    var fontDesign: Font.Design {
        switch self {
        case .modern, .condensed: .default
        case .rounded: .rounded
        case .editorial, .didone, .slab, .script: .serif
        case .mono: .monospaced
        }
    }
    var fontName: String? {
        switch self {
        case .modern, .rounded: nil
        case .editorial: "Baskerville"
        case .mono: "Menlo-Bold"
        case .condensed: "HelveticaNeue-CondensedBlack"
        case .didone: "Didot-Bold"
        case .slab: "Rockwell-Bold"
        case .script: "SnellRoundhand-Bold"
        }
    }
    func font(size: CGFloat, weight: Font.Weight? = nil) -> Font {
        if let fontName { return .custom(fontName, fixedSize: size) }
        return .system(size: size, weight: weight ?? displayWeight, design: fontDesign)
    }
    func nativeFont(size: CGFloat) -> NSFont {
        if let fontName, let font = NSFont(name: fontName, size: size) { return font }
        let base = NSFont.systemFont(ofSize: size, weight: .semibold)
        let design: NSFontDescriptor.SystemDesign = self == .rounded ? .rounded : self == .mono ? .monospaced : self == .modern || self == .condensed ? .default : .serif
        return base.fontDescriptor.withDesign(design).flatMap { NSFont(descriptor: $0, size: size) } ?? base
    }
    var y2kFontName: String { fontName ?? (self == .rounded ? "ArialRoundedMTBold" : "Rockwell-Bold") }
}

enum StudioBackground: String, CaseIterable, Identifiable, Codable {
    case artwork, wash, ink
    var id: String { rawValue }
    var name: String {
        switch self { case .artwork: "Cover art"; case .wash: "Colour wash"; case .ink: "Dark" }
    }
}

enum StudioComposition: String, CaseIterable, Identifiable, Codable {
    case expressive, reading
    var id: String { rawValue }
    var name: String { self == .expressive ? "Expressive" : "Full line" }
}

enum StudioLetterSpacing: String, CaseIterable, Identifiable, Codable {
    case tight, natural, airy
    var id: String { rawValue }
    var name: String { switch self { case .tight: "Tight"; case .natural: "Natural"; case .airy: "Airy" } }
    var em: CGFloat { switch self { case .tight: -0.035; case .natural: 0; case .airy: 0.055 } }
}

enum StudioLetterCase: String, CaseIterable, Identifiable, Codable {
    case original, uppercase
    var id: String { rawValue }
    var name: String { self == .original ? "As written" : "Uppercase" }
    func apply(_ text: String) -> String { self == .uppercase ? text.uppercased() : text }
}

enum StudioMotion: String, CaseIterable, Identifiable, Codable {
    case still, gentle, full
    var id: String { rawValue }
    var name: String { switch self { case .still: "Still"; case .gentle: "Gentle"; case .full: "Full" } }
    var amount: Double { switch self { case .still: 0; case .gentle: 0.45; case .full: 1 } }
}

enum StudioWordHighlight: String, CaseIterable, Identifiable, Codable {
    case none, colour, glow, sweep
    var id: String { rawValue }
    var name: String {
        switch self { case .none: "None"; case .colour: "Colour"; case .glow: "Glow"; case .sweep: "Light sweep" }
    }
}

/// One versioned customization payload shared by all presentation surfaces.
/// Older preferences/snapshots decode to defaults; corrupt slider values never
/// reach geometry, colour opacity or an animation clock.
struct StudioSettings: Codable, Equatable {
    var background: StudioBackground = .artwork
    var colourStrength: Double = 0.8
    var composition: StudioComposition = .expressive
    var letterSpacing: StudioLetterSpacing = .natural
    var letterCase: StudioLetterCase = .original
    var textScale: Double = 1
    var wordHighlight: StudioWordHighlight = .sweep
    var motion: StudioMotion = .full
    var atmosphereStrength: Double = 0.75

    init() {}
    enum CodingKeys: String, CodingKey {
        case background, colourStrength, composition, letterSpacing, letterCase, textScale, motion, atmosphereStrength, wordHighlight
    }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        background = (try? c.decode(StudioBackground.self, forKey: .background)) ?? .artwork
        colourStrength = (try? c.decode(Double.self, forKey: .colourStrength)) ?? 0.8
        composition = (try? c.decode(StudioComposition.self, forKey: .composition)) ?? .expressive
        letterSpacing = (try? c.decode(StudioLetterSpacing.self, forKey: .letterSpacing)) ?? .natural
        letterCase = (try? c.decode(StudioLetterCase.self, forKey: .letterCase)) ?? .original
        textScale = (try? c.decode(Double.self, forKey: .textScale)) ?? 1
        motion = (try? c.decode(StudioMotion.self, forKey: .motion)) ?? .full
        atmosphereStrength = (try? c.decode(Double.self, forKey: .atmosphereStrength)) ?? 0.75
        wordHighlight = (try? c.decode(StudioWordHighlight.self, forKey: .wordHighlight)) ?? .sweep
        self = normalized
    }
    var normalized: Self {
        var value = self
        value.colourStrength = Self.clamp(colourStrength, to: 0...1, fallback: 0.8)
        value.textScale = Self.clamp(textScale, to: 0.8...1.2, fallback: 1)
        value.atmosphereStrength = Self.clamp(atmosphereStrength, to: 0...1, fallback: 0.75)
        return value
    }
    private static func clamp(_ value: Double, to range: ClosedRange<Double>, fallback: Double) -> Double {
        value.isFinite ? min(range.upperBound, max(range.lowerBound, value)) : fallback
    }
    func motionAmount(for atmosphere: StudioAtmosphere, reducedMotion: Bool) -> Double {
        reducedMotion || atmosphere == .still ? 0 : motion.amount
    }

    /// Album Adaptive controls the artwork's colour presence; curated palettes
    /// blend their colour field over it. Both are shared by app and saver.
    func artworkOpacity(for palette: StudioPalette) -> Double {
        switch background {
        case .ink: 0.12
        case .wash: 0.18
        case .artwork: palette == .album ? 0.25 + normalized.colourStrength * 0.75 : 1
        }
    }

    func artworkSaturation(for palette: StudioPalette, atmosphere: StudioAtmosphere) -> Double {
        guard palette != .monochrome else { return 0 }
        let base = atmosphere == .afterDark ? 0.4 : 0.9
        return palette == .album ? base * normalized.colourStrength : base * 0.8
    }

    func colourOverlayOpacity(for palette: StudioPalette) -> Double {
        switch background {
        case .wash: 0.92
        case .ink: palette == .album ? 0 : 0.12
        case .artwork: palette == .album ? 0 : normalized.colourStrength * 0.72
        }
    }
}

enum StudioDensity: String, CaseIterable, Identifiable, Codable {
    case compact, balanced, monumental

    var id: String { rawValue }
    var name: String {
        switch self {
        case .compact: "More context"
        case .balanced: "Balanced"
        case .monumental: "Headline"
        }
    }
    var description: String {
        switch self {
        case .compact: "Smaller type, more surrounding lyrics."
        case .balanced: "The scene's intended composition."
        case .monumental: "Fewer words at a commanding scale."
        }
    }
    var scale: CGFloat {
        switch self {
        case .compact: 0.84
        case .balanced: 1
        case .monumental: 1.16
        }
    }
    var contextRadius: Int {
        switch self {
        case .compact: 6
        case .balanced: 4
        case .monumental: 3
        }
    }

    func readingWindow(wordCount: Int, activeWord: Int) -> Range<Int> {
        guard wordCount > 0 else { return 0..<0 }
        let focus = min(max(0, activeWord), wordCount - 1)
        let radius = self == .compact ? 3 : self == .balanced ? 2 : 1
        return max(0, focus - radius)..<min(wordCount, focus + radius + 1)
    }
}

enum StudioAtmosphere: String, CaseIterable, Identifiable, Codable {
    case still, soft, cinematic, film, halo, afterDark

    var id: String { rawValue }
    var name: String {
        switch self {
        case .still: "Still"
        case .soft: "Drift"
        case .cinematic: "Cinema"
        case .film: "Film Grain"
        case .halo: "Halo"
        case .afterDark: "After Dark"
        }
    }
    var description: String {
        switch self {
        case .still: "Minimal movement for focused work."
        case .soft: "Slow motion with softened depth."
        case .cinematic: "Full depth, contrast, and movement."
        case .film: "Crisp image with tactile analogue grain."
        case .halo: "A luminous centre with gentle movement."
        case .afterDark: "Deeper blacks and restrained colour."
        }
    }
    var motionRate: Double {
        switch self {
        case .still: 0
        case .soft: 0.68
        case .cinematic: 1.18
        case .film: 0.44
        case .halo: 0.58
        case .afterDark: 0.28
        }
    }
    var backdropBlur: CGFloat {
        switch self {
        case .still: 22
        case .soft: 34
        case .cinematic: 46
        case .film: 12
        case .halo: 28
        case .afterDark: 20
        }
    }
    var vignetteOpacity: Double {
        switch self {
        case .still: 0.54
        case .soft: 0.68
        case .cinematic: 0.78
        case .film: 0.62
        case .halo: 0.50
        case .afterDark: 0.86
        }
    }
    var grainOpacity: Double {
        switch self {
        case .still: 0.015
        case .soft: 0.035
        case .cinematic: 0.075
        case .film: 0.17
        case .halo: 0.025
        case .afterDark: 0.065
        }
    }
    var glowOpacity: Double {
        switch self {
        case .still: 0.05
        case .soft: 0.12
        case .cinematic: 0.18
        case .film: 0.04
        case .halo: 0.34
        case .afterDark: 0.09
        }
    }
    var contrast: Double {
        switch self {
        case .still: 1.0
        case .soft: 1.04
        case .cinematic: 1.12
        case .film: 1.20
        case .halo: 1.03
        case .afterDark: 1.18
        }
    }
}

/// Everything a listener can change about one style. Each style keeps its own, so a look tuned for
/// Neon never leaks into Typewriter.
struct StyleLook: Codable, Equatable {
    var palette: StudioPalette = .album
    var typography: StudioTypography = .modern
    var atmosphere: StudioAtmosphere = .soft
    var settings = StudioSettings()

    init() {}
    init(palette: StudioPalette, typography: StudioTypography, atmosphere: StudioAtmosphere, settings: StudioSettings) {
        self.palette = palette; self.typography = typography; self.atmosphere = atmosphere; self.settings = settings.normalized
    }
    enum CodingKeys: String, CodingKey { case palette, typography, atmosphere, settings }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        palette = (try? c.decode(StudioPalette.self, forKey: .palette)) ?? .album
        typography = (try? c.decode(StudioTypography.self, forKey: .typography)) ?? .modern
        atmosphere = (try? c.decode(StudioAtmosphere.self, forKey: .atmosphere)) ?? .soft
        settings = (try? c.decode(StudioSettings.self, forKey: .settings)) ?? StudioSettings()
    }

    /// A look with anything the style does not offer put back to that style's own choice.
    func fitted(to style: SceneStyle) -> StyleLook {
        let offer = style.options
        var look = self
        if !offer.palettes.contains(palette) { look.palette = .album }
        if !offer.fonts.contains(typography) { look.typography = .modern }
        if !offer.lighting.contains(atmosphere) { look.atmosphere = .soft }
        if !offer.motion.contains(settings.motion) { look.settings.motion = .full }
        if !offer.size { look.settings.textScale = 1 }
        if !offer.uppercase { look.settings.letterCase = .original }
        if !offer.spacing { look.settings.letterSpacing = .natural }
        if !offer.highlight { look.settings.wordHighlight = .sweep }
        if !offer.background { look.settings.background = .artwork; look.settings.colourStrength = 0.8 }
        if offer.lighting.isEmpty { look.settings.atmosphereStrength = 0.75 }
        look.settings.composition = .expressive
        return look
    }
}

/// What a style really lets a listener change. Only options that visibly change the picture are listed;
/// `CustomisationAuditTests` renders every one and fails if an offered option does nothing.
struct StyleOptions: Equatable {
    var palettes: [StudioPalette]
    var fonts: [StudioTypography] = []
    /// Shown in place of the font choices when a style's lettering is part of its character.
    var letteringNote = ""
    var size = false
    var uppercase = false
    var spacing = false
    var highlight = false
    var background = false
    var motion: [StudioMotion] = [.still, .full]
    var lighting: [StudioAtmosphere] = []
}

extension SceneStyle {
    /// True when the style's default colours come from the song's cover.
    var usesArtwork: Bool { [.ship, .fisheye, .visual, .sleeve, .kaleido, .focus].contains(self) }

    var options: StyleOptions {
        // In the rooms, the style's own colour is rose, so Rose Noir would be a second copy of it.
        let roomPalettes = StudioPalette.allCases.filter { $0 != .roseNoir }
        let moods: [StudioAtmosphere] = [.soft, .cinematic, .film, .halo, .afterDark]
        let roundedByNature = StudioTypography.allCases.filter { $0 != .rounded }
        switch self {
        case .ship:
            return StyleOptions(palettes: StudioPalette.allCases, fonts: StudioTypography.allCases, size: true, uppercase: true, spacing: true,
                                background: true, motion: StudioMotion.allCases, lighting: moods)
        case .fisheye:
            // The lens has no separate motion control; "Still" is one of its lighting moods.
            return StyleOptions(palettes: StudioPalette.allCases, fonts: StudioTypography.allCases, size: true, motion: [],
                                lighting: [.still] + moods)
        case .visual, .sleeve:
            // Film Grain is all but invisible beside Sleeve's cover, so Sleeve does not offer it.
            return StyleOptions(palettes: StudioPalette.allCases, fonts: StudioTypography.allCases, size: true, uppercase: true, highlight: true,
                                background: true, motion: StudioMotion.allCases, lighting: self == .sleeve ? moods.filter { $0 != .film } : moods)
        case .mercury:
            return StyleOptions(palettes: roomPalettes, letteringNote: "Marquee letters are always the theatre's own.")
        case .flap:
            return StyleOptions(palettes: roomPalettes, letteringNote: "The board has one set of flaps, like the real thing.")
        case .paper:
            return StyleOptions(palettes: roomPalettes, letteringNote: "The machine types in its own face.", size: true, uppercase: true)
        case .neon, .karaoke:
            return StyleOptions(palettes: roomPalettes, fonts: roundedByNature, size: true, uppercase: true)
        case .stage:
            return StyleOptions(palettes: roomPalettes, fonts: StudioTypography.allCases, size: true, uppercase: true)
        case .code:
            return StyleOptions(palettes: roomPalettes, letteringNote: "Code is set in the editor's own face.", size: true)
        case .collage:
            return StyleOptions(palettes: roomPalettes, letteringNote: "Every phrase is lettered differently, and sized to fill its page.")
        case .poster:
            return StyleOptions(palettes: roomPalettes, letteringNote: "A poster is set in its own three faces.")
        case .refrain:
            return StyleOptions(palettes: roomPalettes, letteringNote: "Always the same italic serif. The patterns are the variety.")
        case .interface:
            return StyleOptions(palettes: roomPalettes, letteringNote: "Set in the system's own face, as a phone would.")
        case .groove:
            return StyleOptions(palettes: roomPalettes, letteringNote: "Poster faces, chosen phrase by phrase.")
        case .gather:
            return StyleOptions(palettes: roomPalettes, letteringNote: "Always the same small serif. The colours are the variety.")
        case .scrawl:
            return StyleOptions(palettes: roomPalettes, letteringNote: "Every word is in a different hand. That is the style.")
        case .warp:
            return StyleOptions(palettes: roomPalettes, letteringNote: "One heavy condensed face, bent every way it will go.")
        case .focus:
            return StyleOptions(palettes: StudioPalette.allCases, fonts: StudioTypography.allCases, size: true, uppercase: true)
        case .kaleido, .liquid, .tunnel, .bloom:
            // Their own colour is the cover (Kaleidoscope) or the whole spectrum; a theme narrows it to one family.
            return StyleOptions(palettes: StudioPalette.allCases, fonts: StudioTypography.allCases, size: true, uppercase: true,
                                motion: StudioMotion.allCases)
        }
    }

    /// The first colour choice is the style as designed: the cover's own colours, or the room's own rose.
    var originalPaletteName: String { usesArtwork ? "Album colours" : (isImmersive ? "Spectrum" : "Signature") }
    var originalPaletteDescription: String {
        usesArtwork ? "Colours taken from each song's cover."
            : (isImmersive ? "Every colour, slowly turning." : "The colours this style was designed in.")
    }
}
