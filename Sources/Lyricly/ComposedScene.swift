import SwiftUI
import AppKit

/// Authored, phrase-scoped illustrations for Visual mode. Each scene performs
/// the meaning of its lyric on the song clock: it enters with the phrase, plays
/// its beat when the evidence word is sung, and leaves with the phrase.
/// Three palette roles only (accent, ink, dim) keep the collection coherent.
enum ComposedScene: String, CaseIterable {
    case heart, home, drive, skyline, music, dawn, dusk, moon, rain, storm, ocean
    case flame, stars, clock, flight, together, apart, bloom, eye, tears, door, mountain, snow
    /// Ambient scenes carry lines with no clear subject. They keep time with every word and claim no meaning.
    case bokeh, silk, orbit, petals

    static let ambient: [ComposedScene] = [.bokeh, .silk, .orbit, .petals]
    var isAmbient: Bool { Self.ambient.contains(self) }

    /// The same line always gets the same room, on every surface and after every seek.
    static func ambient(for line: String) -> ComposedScene {
        var hash: UInt64 = 1_469_598_103_934_665_603
        for byte in line.lowercased().utf8 { hash = (hash ^ UInt64(byte)) &* 1_099_511_628_211 }
        // Finalise so near-identical lines still spread across the rooms.
        hash ^= hash >> 33; hash = hash &* 0xff51_afd7_ed55_8ccd; hash ^= hash >> 33
        hash = hash &* 0xc4ce_b9fe_1a85_ec53; hash ^= hash >> 33
        return ambient[Int(hash % UInt64(ambient.count))]
    }

    /// The scene a cue may perform. The exact sung token narrows broad motifs,
    /// so "light" stays typography while "sunlight" earns a sunrise.
    static func scene(for motif: VisualMotif, token: String) -> ComposedScene? {
        switch motif {
        case .affection, .heartbeat: return .heart
        case .home, .cabin: return .home
        case .journey, .car, .street: return .drive
        case .city: return .skyline
        case .music, .speaker, .radio: return .music
        case .sunrise, .morning: return .dawn
        case .light:
            return ["sun", "sunlight", "sunshine", "daylight", "suraj", "सूरज"].contains(token) ? .dawn : nil
        case .sunset, .evening: return .dusk
        case .night, .crescent: return .moon
        case .rain: return .rain
        case .storm, .lightning: return .storm
        case .ocean:
            return ["water", "paani", "pani", "पानी"].contains(token) ? nil : .ocean
        case .boat: return .ocean
        case .flame, .candle: return .flame
        case .stars, .constellation: return .stars
        case .time: return .clock
        case .flight, .freedom: return .flight
        case .together, .reunion: return .together
        case .distance: return .apart
        case .bloom, .garden: return .bloom
        case .eye: return .eye
        case .tears: return .tears
        case .door: return .door
        case .mountain: return .mountain
        case .snow: return .snow
        default: return nil
        }
    }

    /// Concrete places and objects outrank ambient subjects, so
    /// "let the night take us home" becomes a home, with its own moon.
    var rank: Int {
        switch self {
        case .home: 9
        case .drive, .skyline, .door: 8
        case .bloom, .flame, .music, .storm: 7
        case .clock, .rain, .ocean, .mountain, .snow, .flight, .tears: 6
        case .eye, .stars, .dawn, .dusk, .together, .apart: 5
        case .heart: 4
        case .moon: 3
        case .bokeh, .silk, .orbit, .petals: 0
        }
    }

    /// Scenes whose directing verb is visibly performed, and so highlighted.
    var performsAction: Bool { self == .heart || self == .door }

    static func select(cues: [VisualCue], words: [String]) -> (scene: ComposedScene, cue: VisualCue)? {
        var best: (scene: ComposedScene, cue: VisualCue)?
        for cue in cues where words.indices.contains(cue.anchor) {
            let token = VisualCueScore.normalize(words[cue.anchor])
            guard let scene = scene(for: cue.motif, token: token) else { continue }
            if let current = best, current.scene.rank > scene.rank { continue }
            best = (scene, cue)
        }
        return best
    }
}

/// Everything a scene may know. No view-local clocks: a fresh surface or a
/// seek reconstructs the same frame from the song position.
struct ComposedStage {
    /// Seconds since the phrase began.
    var t: Double
    /// Seconds since the evidence word began; negative before it is sung.
    var beat: Double
    /// Seconds since a directing verb ("open", "break") began, when one exists.
    var actionBeat: Double?
    var action: VisualAction?
    var broken = false
    var token = ""
    /// Every normalized word in the phrase, for details a scene may add.
    var context: Set<String> = []
    var still = false
    var accent: Color
    var ink: Color
    var dim: Color
    var deep: Color
    /// Lit and shaded sides of the accent, and the shaded side of the dim, so
    /// every solid has one light direction (above, slightly left).
    var accentLight: Color
    var accentDeep: Color
    var dimDeep: Color
    /// A neighbouring hue for two-tone light, and the word being sung (for ambient scenes).
    var alt: Color = .white
    var word = 0

    static func ease(_ value: Double) -> Double {
        guard value.isFinite else { return 0 }
        return 1 - pow(1 - min(1, max(0, value)), 3)
    }
    /// A looping 0..<1 phase that freezes in Still.
    func loop(_ rate: Double, offset: Double = 0) -> Double {
        let value = (still ? 0.37 : t * rate) + offset
        return value - floor(value)
    }
    func wave(_ rate: Double, offset: Double = 0) -> Double { still ? 0 : sin(t * rate + offset) }
    var hit: Double { Self.ease(beat / 0.6) }
    var directed: Double { max(0, actionBeat ?? beat) }
    /// A soft flash that decays after each sung word; zero when still.
    var pulse: Double { still || beat < 0 ? 0 : exp(-beat * 3.2) }
}

extension ComposedScene {
    /// Draws in a 860 × 390 field centred on the origin (x ±430, y −205…+185).
    func draw(in c: GraphicsContext, stage s: ComposedStage) {
        switch self {
        case .heart: heart(c, s)
        case .home: home(c, s)
        case .drive: drive(c, s)
        case .skyline: skyline(c, s)
        case .music: music(c, s)
        case .dawn: sun(c, s, setting: false)
        case .dusk: sun(c, s, setting: true)
        case .moon: moon(c, s)
        case .rain: rain(c, s, storm: false)
        case .storm: rain(c, s, storm: true)
        case .ocean: ocean(c, s)
        case .flame: flame(c, s)
        case .stars: stars(c, s)
        case .clock: clock(c, s)
        case .flight: flight(c, s)
        case .together: together(c, s)
        case .apart: apart(c, s)
        case .bloom: bloom(c, s)
        case .eye: eye(c, s, crying: false)
        case .tears: eye(c, s, crying: true)
        case .door: door(c, s)
        case .mountain: mountain(c, s)
        case .snow: snow(c, s)
        case .bokeh: bokeh(c, s)
        case .silk: silk(c, s)
        case .orbit: orbit(c, s)
        case .petals: petals(c, s)
        }
    }

    // MARK: Helpers

    private func ease(_ value: Double) -> Double { ComposedStage.ease(value) }
    private func disc(_ c: GraphicsContext, x: Double, y: Double, r: Double, _ color: Color) {
        guard r > 0 else { return }
        c.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)), with: .color(color))
    }
    private func line(_ c: GraphicsContext, _ points: [CGPoint], _ color: Color, _ width: Double) {
        var path = Path(); path.addLines(points)
        c.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
    }
    private func hash(_ index: Int, _ salt: Int = 0) -> Double {
        var value = UInt64(truncatingIfNeeded: index &* 2_654_435_761 &+ salt &* 40_503 &+ 977)
        value ^= value >> 13; value = value &* 1_274_126_177; value ^= value >> 16
        return Double(value % 10_000) / 10_000
    }
    /// One light direction for every accent solid.
    private func lit(_ s: ComposedStage, _ rect: CGRect) -> GraphicsContext.Shading {
        .linearGradient(Gradient(stops: [.init(color: s.accentLight, location: 0), .init(color: s.accent, location: 0.45),
                                         .init(color: s.accentDeep, location: 1)]),
                        startPoint: CGPoint(x: rect.minX + rect.width * 0.25, y: rect.minY),
                        endPoint: CGPoint(x: rect.maxX - rect.width * 0.25, y: rect.maxY))
    }
    /// Structural masses catch the same light: brighter crown, darker foot.
    private func slab(_ s: ComposedStage, _ rect: CGRect, opacity: Double = 1) -> GraphicsContext.Shading {
        .linearGradient(Gradient(colors: [s.dim.opacity(opacity), s.dimDeep.opacity(opacity)]),
                        startPoint: CGPoint(x: rect.midX, y: rect.minY), endPoint: CGPoint(x: rect.midX, y: rect.maxY))
    }
    /// Soft emitted light beneath a shape.
    private func halo(_ c: GraphicsContext, _ path: Path, _ color: Color, radius: Double, opacity: Double) {
        guard opacity > 0.01 else { return }
        c.drawLayer { layer in
            layer.addFilter(.blur(radius: radius))
            layer.opacity = opacity
            layer.fill(path, with: .color(color))
        }
    }
    /// A luminous body: bloom, shaded sphere, and a soft upper-left highlight.
    private func orb(_ c: GraphicsContext, x: Double, y: Double, r: Double, _ s: ComposedStage, glow: Double = 0.5) {
        guard r > 0 else { return }
        let rect = CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)
        halo(c, Path(ellipseIn: rect.insetBy(dx: -r * 0.25, dy: -r * 0.25)), s.accent, radius: r * 0.55, opacity: glow)
        c.fill(Path(ellipseIn: rect), with: .radialGradient(
            Gradient(stops: [.init(color: s.accentLight, location: 0), .init(color: s.accent, location: 0.55), .init(color: s.accentDeep, location: 1)]),
            center: CGPoint(x: x - r * 0.32, y: y - r * 0.36), startRadius: 0, endRadius: r * 1.55))
    }
    /// Soft edges, so a landscape reads as a view rather than a pasted rectangle.
    private func faded(_ c: GraphicsContext) -> GraphicsContext {
        var result = c
        let field = Path(CGRect(x: -440, y: -230, width: 880, height: 460))
        result.clipToLayer { mask in
            mask.fill(field, with: .linearGradient(Gradient(stops: [
                .init(color: .clear, location: 0), .init(color: .black, location: 0.10),
                .init(color: .black, location: 0.90), .init(color: .clear, location: 1)
            ]), startPoint: CGPoint(x: -432, y: 0), endPoint: CGPoint(x: 432, y: 0)))
        }
        return result
    }
    private func starfield(_ c: GraphicsContext, _ s: ComposedStage, count: Int, top: Double = -200, height: Double = 170) {
        for i in 0..<count {
            let x = hash(i, 1) * 820 - 410
            let y = top + hash(i, 2) * height
            let twinkle = 0.55 + 0.45 * s.wave(1.4 + hash(i, 3) * 2, offset: Double(i))
            disc(c, x: x, y: y, r: 1.4 + hash(i, 4) * 1.4, s.ink.opacity(0.22 + 0.33 * twinkle))
        }
    }

    // MARK: Scenes

    private func halfHeart(jagged: Bool, mirrored: Bool) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: 0, y: 138))
        p.addCurve(to: CGPoint(x: 0, y: -92), control1: CGPoint(x: 318, y: -58), control2: CGPoint(x: 132, y: -246))
        if jagged {
            let sign: Double = mirrored ? -1 : 1
            for (x, y) in [(16.0, -52.0), (-13.0, -8.0), (15.0, 40.0), (-10.0, 88.0)] {
                p.addLine(to: CGPoint(x: x * sign, y: y))
            }
        }
        p.closeSubpath()
        return p
    }

    private func heart(_ c: GraphicsContext, _ s: ComposedStage) {
        let breaking = s.broken || s.action == .fracture || s.action == .separate
        let opening = !breaking && s.action == .unfold
        let appear = ease(s.t / 0.45)
        // A double thump from the moment the word is sung.
        var pulse = 1.0
        if s.beat > 0, !s.still, !breaking {
            let phase = (s.beat * 1.15).truncatingRemainder(dividingBy: 1)
            pulse += 0.075 * exp(-pow((phase - 0.06) / 0.07, 2)) + 0.045 * exp(-pow((phase - 0.30) / 0.08, 2))
        }
        let open = opening ? ease(s.directed / 0.8) : 0
        let split = breaking ? ease(s.directed / 0.55) : 0
        let scale = (0.82 + 0.18 * appear) * pulse
        if open > 0 {
            // The light it was keeping: a small ivory heart and a short fan of rays.
            var inner = c; inner.opacity = open
            for i in 0..<7 {
                let angle = -Double.pi / 2 + (Double(i) - 3) * 0.24
                let near = 78.0 + 8 * s.wave(3, offset: Double(i)), far = near + 26 + 10 * open
                line(inner, [CGPoint(x: cos(angle) * near, y: 20 + sin(angle) * near),
                             CGPoint(x: cos(angle) * far, y: 20 + sin(angle) * far)], s.ink.opacity(0.8), 4)
            }
            inner.translateBy(x: 0, y: 26 - 10 * open)
            inner.scaleBy(x: 0.30, y: 0.30)
            for side in [-1.0, 1.0] {
                var half = inner; half.scaleBy(x: side, y: 1)
                half.fill(halfHeart(jagged: false, mirrored: false), with: .color(s.ink))
            }
        }
        func halves(_ target: GraphicsContext, _ shading: GraphicsContext.Shading) {
            for side in [-1.0, 1.0] {
                var half = target
                half.scaleBy(x: side * scale, y: scale)
                half.translateBy(x: open * 66 + split * 30, y: -open * 6 + split * (side > 0 ? 16 : -4))
                half.rotate(by: .degrees(open * 13 + split * (side > 0 ? 9 : 5)))
                half.fill(halfHeart(jagged: breaking, mirrored: side < 0), with: shading)
            }
        }
        // The glow breathes with the beat and dims when the heart breaks.
        c.drawLayer { layer in
            layer.addFilter(.blur(radius: 34))
            layer.opacity = (0.50 + (pulse - 1) * 5) * (1 - split * 0.6)
            halves(layer, .color(s.accent))
        }
        halves(c, .linearGradient(Gradient(stops: [.init(color: s.accentLight, location: 0), .init(color: s.accent, location: 0.42),
                                                    .init(color: s.accentDeep, location: 1)]),
                                  startPoint: CGPoint(x: 40, y: -190), endPoint: CGPoint(x: 90, y: 140)))
    }

    private func home(_ c: GraphicsContext, _ s: ComposedStage) {
        starfield(c, s, count: 20)
        halo(c, Path(ellipseIn: CGRect(x: 196, y: -175, width: 80, height: 80)), s.ink, radius: 18, opacity: 0.35)
        disc(c, x: 236, y: -135, r: 31, s.ink)
        line(c, [CGPoint(x: -235, y: 185), CGPoint(x: -35, y: -15)], s.dim, 3)
        line(c, [CGPoint(x: 235, y: 185), CGPoint(x: 35, y: -15)], s.dim, 3)
        var road = Path()
        road.addLines([CGPoint(x: -14, y: -30), CGPoint(x: 14, y: -30), CGPoint(x: 96, y: 165), CGPoint(x: -96, y: 165)])
        road.closeSubpath()
        let arrival = ease((s.beat - 0.05) / 0.7)
        c.fill(road, with: .color(s.ink.opacity(0.05 + arrival * 0.09)))
        for i in 0..<6 {
            let phase = s.loop(0.32, offset: Double(i) / 6)
            let y = -5 + phase * phase * 190
            line(c, [CGPoint(x: 0, y: y), CGPoint(x: 0, y: y + 4 + phase * 23)], s.ink.opacity(0.25 + phase * 0.5), 2 + phase * 5)
        }
        var house = Path()
        house.addLines([CGPoint(x: -68, y: -32), CGPoint(x: -68, y: -98), CGPoint(x: 0, y: -155), CGPoint(x: 68, y: -98), CGPoint(x: 68, y: -32)])
        house.closeSubpath()
        halo(c, house, s.accent, radius: 26, opacity: 0.35 + 0.25 * arrival)
        c.fill(house, with: lit(s, CGRect(x: -68, y: -155, width: 136, height: 123)))
        halo(c, Path(CGRect(x: -22, y: -86, width: 44, height: 60)), s.ink, radius: 14, opacity: 0.7 * arrival)
        c.fill(Path(CGRect(x: -14, y: -79, width: 28, height: 47)), with: .color(s.ink.opacity(0.45 + 0.55 * arrival)))
    }

    private func drive(_ c: GraphicsContext, _ s: ComposedStage) {
        var city = faded(c)
        city.clip(to: Path(CGRect(x: -430, y: -190, width: 860, height: 370)))
        let travel = s.still ? 4.0 : s.t
        for layer in 0..<2 {
            let speed = layer == 0 ? 22.0 : 65.0
            let pitch = 102.0
            let shift = (travel * speed).truncatingRemainder(dividingBy: pitch * 9)
            for i in -1..<19 {
                let seed = ((i % 9) + 9) % 9
                let x = Double(i) * pitch - 430 - shift
                guard x > -520, x < 440 else { continue }
                let height = 75 + hash(seed, layer + 5) * 135
                let base = layer == 0 ? 65.0 : 132.0
                let block = CGRect(x: x, y: base - height, width: 79, height: height)
                city.fill(Path(roundedRect: block, cornerRadius: 3), with: slab(s, block, opacity: layer == 0 ? 0.5 : 1))
                guard layer == 1 else { continue }
                for row in 0..<Int(height / 25) {
                    for col in 0..<3 where hash(seed * 31 + row * 3 + col, 9) > 0.38 {
                        city.fill(Path(CGRect(x: x + 13 + Double(col) * 20, y: base - height + 14 + Double(row) * 24, width: 7, height: 10)),
                                  with: .color(s.ink.opacity(0.62)))
                    }
                }
            }
        }
        line(city, [CGPoint(x: -430, y: 176), CGPoint(x: 430, y: 176)], s.dim, 3)
        var body = c
        body.translateBy(x: 0, y: 1.5 * s.wave(9))
        var beam = Path()
        beam.addLines([CGPoint(x: 122, y: 150), CGPoint(x: 330, y: 128), CGPoint(x: 330, y: 176), CGPoint(x: 122, y: 162)])
        beam.closeSubpath()
        body.fill(beam, with: .linearGradient(Gradient(colors: [s.ink.opacity(0.55), s.ink.opacity(0)]),
                                              startPoint: CGPoint(x: 122, y: 155), endPoint: CGPoint(x: 330, y: 155)))
        var car = Path()
        car.move(to: CGPoint(x: -108, y: 135)); car.addLine(to: CGPoint(x: -80, y: 100))
        car.addQuadCurve(to: CGPoint(x: 45, y: 100), control: CGPoint(x: -10, y: 80))
        car.addLine(to: CGPoint(x: 83, y: 134)); car.addLine(to: CGPoint(x: 123, y: 143))
        car.addQuadCurve(to: CGPoint(x: 126, y: 174), control: CGPoint(x: 140, y: 160))
        car.addLine(to: CGPoint(x: -126, y: 174)); car.addLine(to: CGPoint(x: -126, y: 148)); car.closeSubpath()
        halo(body, car, s.accent, radius: 20, opacity: 0.4)
        body.fill(car, with: lit(s, CGRect(x: -126, y: 84, width: 252, height: 90)))
        halo(body, Path(ellipseIn: CGRect(x: 108, y: 140, width: 26, height: 22)), s.ink, radius: 8, opacity: 0.9)
        line(body, [CGPoint(x: -65, y: 126), CGPoint(x: -46, y: 105), CGPoint(x: 32, y: 105), CGPoint(x: 58, y: 126)], s.deep, 9)
        for x in [-78.0, 80.0] {
            disc(c, x: x, y: 175, r: 20, s.ink)
            disc(c, x: x, y: 175, r: 9, s.deep)
        }
    }

    private func skyline(_ c: GraphicsContext, _ s: ComposedStage) {
        starfield(c, s, count: 14, height: 110)
        orb(c, x: -250, y: -120, r: 44, s, glow: 0.6)
        let lit = 0.12 + 0.88 * ease(max(s.t - 0.2, 0) / 2.6 + s.hit * 0.45)
        var x = -420.0
        var index = 0
        let c = faded(c)
        while x < 380 {
            let width = 46 + hash(index, 11) * 52
            let height = 90 + hash(index, 12) * 215
            let back = index % 3 == 1
            let rect = CGRect(x: x, y: 180 - height, width: min(width, 420 - x), height: height)
            c.fill(Path(roundedRect: rect, cornerRadius: 3), with: slab(s, rect, opacity: back ? 0.55 : 1))
            let columns = max(1, Int((width - 16) / 17))
            for row in 0..<Int((height - 20) / 24) {
                for col in 0..<columns where hash(index * 97 + row * 7 + col, 13) < lit * 0.62 {
                    let warm = hash(index * 13 + row + col * 5, 14) > 0.78
                    let pane = Path(CGRect(x: x + 10 + Double(col) * 17, y: 180 - height + 14 + Double(row) * 24, width: 8, height: 11))
                    if warm { halo(c, pane, s.accent, radius: 5, opacity: 0.9) }
                    c.fill(pane, with: .color(warm ? s.accentLight : s.ink.opacity(0.72)))
                }
            }
            x += width + 5
            index += 1
        }
        line(c, [CGPoint(x: -430, y: 181), CGPoint(x: 430, y: 181)], s.dim, 3)
    }

    private func music(_ c: GraphicsContext, _ s: ComposedStage) {
        let rise = ease((s.beat + 0.3) / 1.1)
        for side in [-1.0, 1.0] {
            for i in 0..<4 {
                let phase = s.loop(0.65, offset: Double(i) / 4)
                let x = 130 + phase * 230
                var arc = Path()
                arc.move(to: CGPoint(x: side * x, y: -70 - phase * 65))
                arc.addQuadCurve(to: CGPoint(x: side * x, y: 70 + phase * 65), control: CGPoint(x: side * (x + 65), y: 0))
                c.stroke(arc, with: .color(s.accent.opacity((1 - phase) * (0.35 + 0.5 * rise))),
                         style: StrokeStyle(lineWidth: 5 + rise * 4, lineCap: .round))
            }
        }
        let cabinet = Path(roundedRect: CGRect(x: -105, y: -165, width: 210, height: 330), cornerRadius: 24)
        halo(c, cabinet, s.accent, radius: 30, opacity: 0.22 + 0.2 * rise)
        c.fill(cabinet, with: .linearGradient(Gradient(colors: [s.ink, s.ink.opacity(0.78)]),
                                              startPoint: CGPoint(x: -60, y: -165), endPoint: CGPoint(x: 60, y: 165)))
        for (y, radius) in [(-90.0, 26.0), (50.0, 72.0)] {
            disc(c, x: 0, y: y, r: radius, s.deep)
            orb(c, x: 0, y: y, r: radius * (0.45 + 0.07 * rise * s.wave(15)), s, glow: 0.35 + 0.3 * rise)
        }
    }

    private func sun(_ c: GraphicsContext, _ s: ComposedStage, setting: Bool) {
        let progress = ease(max(s.t / 2.6, (s.beat + 0.2) / 1.5))
        var sky = c
        sky.clip(to: Path(CGRect(x: -430, y: -210, width: 860, height: 262)))
        let y = setting ? -105 + progress * 135 : 85 - progress * 146
        orb(sky, x: 0, y: y, r: 88, s, glow: 0.65)
        if !setting {
            for i in 0..<11 {
                let a = Double(i) / 10 * .pi
                let length = 110 + 7 * s.wave(2, offset: a * 3)
                var rays = sky; rays.opacity = progress
                line(rays, [CGPoint(x: cos(a) * length, y: y - sin(a) * length),
                            CGPoint(x: cos(a) * (length + 22), y: y - sin(a) * (length + 22))], s.ink.opacity(0.75), 4)
            }
        } else {
            for i in 0..<3 {
                let band = -150.0 + Double(i) * 38
                line(sky, [CGPoint(x: -300 + Double(i) * 60, y: band), CGPoint(x: -120 + Double(i) * 90, y: band)], s.dim, 5)
                line(sky, [CGPoint(x: 150 - Double(i) * 40, y: band + 16), CGPoint(x: 330 - Double(i) * 25, y: band + 16)], s.dim, 5)
            }
        }
        for i in 0..<5 {
            var p = Path()
            let level = 64 + Double(i) * 26
            let swing = 22 * (s.still ? 0.6 : sin(s.t * 0.9 + Double(i)))
            p.move(to: CGPoint(x: -400 + Double(i) * 18, y: level))
            p.addCurve(to: CGPoint(x: 400 - Double(i) * 18, y: level),
                       control1: CGPoint(x: -130, y: level - swing), control2: CGPoint(x: 130, y: level + swing))
            let reflect = i > 0 && abs(Double(i) - 2) < 2 ? s.accent.opacity(0.35 * (setting ? 1 - progress * 0.4 : progress)) : s.dim
            c.stroke(p, with: .color(i == 0 ? s.ink.opacity(0.7) : reflect), style: StrokeStyle(lineWidth: i == 0 ? 3 : 4, lineCap: .round))
        }
    }

    private func moon(_ c: GraphicsContext, _ s: ComposedStage) {
        let appear = ease(s.t / 0.9)
        let lift = 14 * (1 - ease(max(s.t / 1.6, (s.beat + 0.2) / 1.0)))
        for i in 0..<16 {
            let x = hash(i, 21) * 800 - 400, y = -195 + hash(i, 22) * 300
            guard abs(x) > 150 || y > 120 else { continue }
            let on = ease((s.t - Double(i) * 0.09) / 0.35)
            let twinkle = 0.6 + 0.4 * s.wave(1.6 + hash(i, 23) * 2, offset: Double(i))
            if i % 4 == 0 {
                let r = 9.0 * on
                line(c, [CGPoint(x: x - r, y: y), CGPoint(x: x + r, y: y)], s.ink.opacity(0.75 * twinkle), 2.5)
                line(c, [CGPoint(x: x, y: y - r), CGPoint(x: x, y: y + r)], s.ink.opacity(0.75 * twinkle), 2.5)
            } else {
                disc(c, x: x, y: y, r: 2.6 * on, s.ink.opacity(0.6 * twinkle))
            }
        }
        // Halo answers the sung word.
        let ring = s.hit
        if ring > 0 {
            c.stroke(Path(ellipseIn: CGRect(x: -150, y: -160 + lift, width: 300, height: 300)),
                     with: .color(s.accent.opacity(0.55 * ring)), lineWidth: 3)
            c.stroke(Path(ellipseIn: CGRect(x: -178, y: -188 + lift, width: 356, height: 356)),
                     with: .color(s.accent.opacity(0.22 * ring)), lineWidth: 2)
        }
        halo(c, Path(ellipseIn: CGRect(x: -100, y: -110 + lift, width: 200, height: 200)), s.ink, radius: 46, opacity: 0.10 + 0.10 * ring)
        c.drawLayer { layer in
            layer.opacity = 0.6 + 0.4 * appear
            layer.fill(Path(ellipseIn: CGRect(x: -118, y: -128 + lift, width: 236, height: 236)),
                       with: .linearGradient(Gradient(colors: [.white, s.ink, s.ink.opacity(0.80)]),
                                             startPoint: CGPoint(x: -100, y: -120 + lift), endPoint: CGPoint(x: 60, y: 110 + lift)))
            layer.blendMode = .destinationOut
            layer.fill(Path(ellipseIn: CGRect(x: -52, y: -152 + lift, width: 208, height: 208)), with: .color(.black))
        }
        for (index, band) in [(-250.0, 118.0, 150.0), (170.0, 150.0, 190.0), (-60.0, 172.0, 120.0)].enumerated() {
            let drift = 16 * s.wave(0.35, offset: Double(index) * 2)
            line(c, [CGPoint(x: band.0 + drift, y: band.1), CGPoint(x: band.0 + band.2 + drift, y: band.1)], s.dim, 7)
        }
    }

    private func cloud(_ c: GraphicsContext, x: Double, y: Double, scale: Double, _ color: Color) {
        var cloud = Path()
        cloud.addRoundedRect(in: CGRect(x: x - 150 * scale, y: y - 20 * scale, width: 300 * scale, height: 62 * scale),
                             cornerSize: CGSize(width: 31 * scale, height: 31 * scale))
        cloud.addEllipse(in: CGRect(x: x - 96 * scale, y: y - 70 * scale, width: 112 * scale, height: 112 * scale))
        cloud.addEllipse(in: CGRect(x: x - 16 * scale, y: y - 100 * scale, width: 140 * scale, height: 140 * scale))
        c.fill(cloud, with: .linearGradient(Gradient(colors: [color, color.opacity(0.58)]),
                                            startPoint: CGPoint(x: x, y: y - 100 * scale), endPoint: CGPoint(x: x, y: y + 42 * scale)))
    }

    private func rain(_ c: GraphicsContext, _ s: ComposedStage, storm: Bool) {
        let fall = ease((s.t + 0.15) / 0.6)
        var field = c
        field.clip(to: Path(CGRect(x: -430, y: -80, width: 860, height: 262)))
        for i in 0..<30 {
            let phase = s.loop(storm ? 1.25 : 0.85, offset: hash(i, 31))
            let x = -350 + hash(i, 32) * 720 - phase * (storm ? 70 : 26)
            let y = -70 + phase * 245
            let length = 22 + hash(i, 33) * 22
            let slant = storm ? 0.30 : 0.11
            let color = i % 5 == 0 ? s.accent : s.ink.opacity(0.55 + hash(i, 34) * 0.3)
            var streak = field; streak.opacity = fall * min(1, (1 - phase) * 5)
            line(streak, [CGPoint(x: x, y: y), CGPoint(x: x - length * slant, y: y + length)], color, 4)
        }
        for i in 0..<5 {
            let phase = s.loop(0.7, offset: Double(i) / 5)
            let x = -300 + hash(i, 35) * 600
            let w = 14 + phase * 46
            c.stroke(Path(ellipseIn: CGRect(x: x - w, y: 176 - w * 0.16, width: w * 2, height: w * 0.32)),
                     with: .color(s.ink.opacity((1 - phase) * 0.55 * fall)), lineWidth: 2.5)
        }
        cloud(c, x: 110 + 8 * s.wave(0.4), y: -118, scale: 0.78, s.dim.opacity(0.75))
        cloud(c, x: -70 - 6 * s.wave(0.33), y: -96, scale: 1, storm ? s.dim : s.ink.opacity(0.92))
        guard storm else { return }
        // Lightning strikes on the word, then flickers out.
        let strike = s.beat < 0 ? 0 : (s.still ? 1 : max(0, 1 - s.beat / 0.9) * (0.65 + 0.35 * abs(sin(s.beat * 38))))
        let rest = s.beat < 0 ? 0 : 0.32
        var bolt = Path()
        bolt.addLines([CGPoint(x: -22, y: -52), CGPoint(x: 34, y: -52), CGPoint(x: 2, y: 28), CGPoint(x: 44, y: 28),
                       CGPoint(x: -44, y: 160), CGPoint(x: -12, y: 62), CGPoint(x: -54, y: 62)])
        bolt.closeSubpath()
        halo(c, bolt, s.accent, radius: 26, opacity: strike)
        c.fill(bolt, with: .linearGradient(Gradient(colors: [s.accentLight.opacity(max(strike, rest)), s.accent.opacity(max(strike, rest))]),
                                           startPoint: CGPoint(x: 0, y: -52), endPoint: CGPoint(x: 0, y: 160)))
        if strike > 0.5 { c.stroke(bolt, with: .color(s.ink.opacity(strike)), lineWidth: 3) }
    }

    private func ocean(_ c: GraphicsContext, _ s: ComposedStage) {
        let rise = ease(max(s.t / 2.2, (s.beat + 0.2) / 1.2))
        var sky = c
        sky.clip(to: Path(CGRect(x: -430, y: -210, width: 860, height: 232)))
        orb(sky, x: 150, y: -40 - rise * 52, r: 62, s, glow: 0.6)
        starfield(sky, s, count: 10, height: 120)
        let boat = !s.context.isDisjoint(with: ["boat", "boats", "ship", "ships", "sail", "sailing", "नाव", "जहाज"])
        let water = faded(c)
        for band in 0..<5 {
            let level = 22 + Double(band) * 34
            let amplitude = 9 + Double(band) * 2.5
            let speed = 0.9 + Double(band) * 0.35
            var p = Path()
            p.move(to: CGPoint(x: -430, y: 190))
            var x = -430.0
            while x <= 430 {
                let y = level + amplitude * sin(x / (58 + Double(band) * 9) + (s.still ? 1 : s.t * speed) + Double(band) * 1.7)
                p.addLine(to: CGPoint(x: x, y: y))
                x += 10
            }
            p.addLine(to: CGPoint(x: 430, y: 190)); p.closeSubpath()
            if band == 1, boat {
                var hull = c
                hull.translateBy(x: -120, y: level - 4 + 6 * s.wave(1.2))
                hull.rotate(by: .degrees(3.5 * s.wave(1.2, offset: 1)))
                var sail = Path(); sail.addLines([CGPoint(x: 0, y: -112), CGPoint(x: 62, y: -18), CGPoint(x: 0, y: -18)]); sail.closeSubpath()
                hull.fill(sail, with: .color(s.ink))
                var jib = Path(); jib.addLines([CGPoint(x: -8, y: -92), CGPoint(x: -8, y: -18), CGPoint(x: -48, y: -18)]); jib.closeSubpath()
                hull.fill(jib, with: .color(s.ink.opacity(0.7)))
                var keel = Path(); keel.addLines([CGPoint(x: -66, y: -8), CGPoint(x: 78, y: -8), CGPoint(x: 52, y: 20), CGPoint(x: -44, y: 20)]); keel.closeSubpath()
                hull.fill(keel, with: .color(s.accent))
            }
            let tone = 0.40 + Double(band) * 0.15
            let shade = s.dim.opacity(band == 0 ? 0.55 : min(1, tone))
            // Each band dissolves toward the lyric instead of ending on a hard base.
            water.fill(p, with: .linearGradient(Gradient(stops: [
                .init(color: shade, location: 0), .init(color: shade, location: 0.35), .init(color: shade.opacity(0), location: 1)
            ]), startPoint: CGPoint(x: 0, y: level - 12), endPoint: CGPoint(x: 0, y: 190)))
            if band == 0 || band == 2 {
                // Light on the water beneath the disc.
                var glint = water; glint.clip(to: p)
                line(glint, [CGPoint(x: 150 - 46 + Double(band) * 10, y: level + 16), CGPoint(x: 150 + 46 - Double(band) * 10, y: level + 16)],
                     s.accent.opacity(0.55 * rise), 5)
            }
        }
    }

    private func flamePath(width: Double, height: Double, sway: Double) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: sway * 1.6, y: -height))
        p.addCurve(to: CGPoint(x: 0, y: 60), control1: CGPoint(x: width * 1.25 + sway, y: -height * 0.28), control2: CGPoint(x: width, y: 60))
        p.addCurve(to: CGPoint(x: sway * 1.6, y: -height), control1: CGPoint(x: -width, y: 60), control2: CGPoint(x: -width * 0.72 + sway, y: -height * 0.42))
        return p
    }

    private func flame(_ c: GraphicsContext, _ s: ComposedStage) {
        let grow = 0.55 + 0.45 * ease(max(s.t / 1.2, (s.beat + 0.15) / 0.7))
        for i in 0..<9 {
            let phase = s.loop(0.55, offset: hash(i, 41))
            let x = (hash(i, 42) - 0.5) * 210 + 22 * sin(phase * 6 + Double(i))
            disc(c, x: x, y: 40 - phase * 235 * grow, r: 3.5 * (1 - phase), s.accent.opacity((1 - phase) * 0.9))
        }
        var fire = c
        fire.translateBy(x: 0, y: 78)
        fire.scaleBy(x: grow, y: grow)
        let flicker = s.wave(11) * 0.5 + s.wave(17, offset: 1) * 0.5
        let outer = flamePath(width: 118, height: 250 + 14 * flicker, sway: 12 * s.wave(5))
        halo(fire, outer, s.accent, radius: 42, opacity: 0.55 + 0.1 * flicker)
        fire.fill(outer, with: .linearGradient(Gradient(colors: [s.accentDeep, s.accent, s.accentLight]),
                                               startPoint: CGPoint(x: 0, y: -250), endPoint: CGPoint(x: 0, y: 60)))
        fire.fill(flamePath(width: 76, height: 158 + 12 * s.wave(13, offset: 2), sway: -9 * s.wave(6, offset: 1)),
                  with: .color(s.accent.opacity(0.0)))
        var mid = fire; mid.translateBy(x: 0, y: 8)
        mid.fill(flamePath(width: 74, height: 150 + 12 * s.wave(13, offset: 2), sway: -9 * s.wave(6, offset: 1)), with: .color(s.ink.opacity(0.42)))
        mid.fill(flamePath(width: 38, height: 74 + 8 * s.wave(15, offset: 3), sway: 5 * s.wave(7, offset: 2)), with: .color(s.ink))
        for (angle, offset) in [(-13.0, -8.0), (13.0, 8.0)] {
            var log = c
            log.translateBy(x: offset, y: 152); log.rotate(by: .degrees(angle))
            log.fill(Path(roundedRect: CGRect(x: -128, y: -15, width: 256, height: 30), cornerRadius: 15), with: slab(s, CGRect(x: -128, y: -15, width: 256, height: 30)))
            disc(log, x: 112, y: 0, r: 8, s.deep.opacity(0.6))
        }
    }

    private func stars(_ c: GraphicsContext, _ s: ComposedStage) {
        starfield(c, s, count: 26, height: 370)
        let points: [(Double, Double)] = [(-300, 70), (-190, -40), (-70, -10), (30, -110), (150, -70), (230, 30), (120, 110)]
        let drawn = s.still ? Double(points.count) : max(0, (s.t - 0.15) / 0.24)
        for index in 1..<points.count {
            let amount = min(1, max(0, drawn - Double(index - 1)))
            guard amount > 0 else { continue }
            let a = points[index - 1], b = points[index]
            line(c, [CGPoint(x: a.0, y: a.1), CGPoint(x: a.0 + (b.0 - a.0) * amount, y: a.1 + (b.1 - a.1) * amount)], s.ink.opacity(0.42), 2.5)
        }
        for (index, point) in points.enumerated() {
            let on = ease((drawn - Double(index) + 1) / 0.8)
            let glow = 1 + 0.18 * s.wave(2.4, offset: Double(index))
            let lead = index == 3
            let r = (lead ? 21.0 : 11.0) * on * glow
            var star = Path()
            for k in 0..<8 {
                let angle = Double(k) * .pi / 4 - .pi / 2
                let radius = k % 2 == 0 ? r : r * 0.36
                let p = CGPoint(x: point.0 + cos(angle) * radius, y: point.1 + sin(angle) * radius)
                if k == 0 { star.move(to: p) } else { star.addLine(to: p) }
            }
            star.closeSubpath()
            halo(c, star, lead ? s.accent : s.ink, radius: lead ? 14 : 7, opacity: lead ? 0.9 : 0.55)
            c.fill(star, with: .color(lead ? s.accentLight : s.ink))
        }
        // A shooting star crosses as the word is sung.
        if s.beat > 0, !s.still {
            let p = min(1, s.beat / 0.9)
            let head = CGPoint(x: 330 - p * 420, y: -190 + p * 150)
            let fade = sin(p * .pi)
            c.stroke(Path { $0.move(to: head); $0.addLine(to: CGPoint(x: head.x + 110, y: head.y - 39)) },
                     with: .linearGradient(Gradient(colors: [s.accent.opacity(fade), s.accent.opacity(0)]),
                                           startPoint: head, endPoint: CGPoint(x: head.x + 110, y: head.y - 39)),
                     style: StrokeStyle(lineWidth: 5, lineCap: .round))
            disc(c, x: head.x, y: head.y, r: 5 * fade, s.ink)
        }
    }

    private func clock(_ c: GraphicsContext, _ s: ComposedStage) {
        let appear = ease(s.t / 0.5)
        var face = c
        face.scaleBy(x: 0.9 + 0.1 * appear, y: 0.9 + 0.1 * appear)
        face.opacity = 0.6 + 0.4 * appear
        face.stroke(Path(ellipseIn: CGRect(x: -170, y: -180, width: 340, height: 340)), with: .color(s.ink), lineWidth: 12)
        for i in 0..<12 {
            let angle = Double(i) / 12 * 2 * .pi
            let inner = i % 3 == 0 ? 128.0 : 142.0
            line(face, [CGPoint(x: sin(angle) * inner, y: -10 - cos(angle) * inner), CGPoint(x: sin(angle) * 152, y: -10 - cos(angle) * 152)],
                 i % 3 == 0 ? s.ink : s.dim, i % 3 == 0 ? 7 : 4)
        }
        // Time visibly passes: the hands race a full turn on the word.
        let spin = ease(s.beat / 1.4)
        let minute = -0.6 + spin * 2 * .pi + (s.still ? 0 : s.t * 0.25)
        let hour = -2.1 + spin * 2 * .pi / 12 * 4 + (s.still ? 0 : s.t * 0.02)
        line(face, [CGPoint(x: 0, y: -10), CGPoint(x: sin(hour) * 78, y: -10 - cos(hour) * 78)], s.ink, 12)
        line(face, [CGPoint(x: 0, y: -10), CGPoint(x: sin(minute) * 122, y: -10 - cos(minute) * 122)], s.accent, 9)
        disc(face, x: 0, y: -10, r: 13, s.accent)
        disc(face, x: 0, y: -10, r: 5, s.deep)
        if spin > 0, spin < 1 {
            for k in 1...3 {
                let trail = minute - Double(k) * 0.22
                line(face, [CGPoint(x: sin(trail) * 60, y: -10 - cos(trail) * 60), CGPoint(x: sin(trail) * 122, y: -10 - cos(trail) * 122)],
                     s.accent.opacity(0.28 / Double(k)), 9)
            }
        }
    }

    private func flight(_ c: GraphicsContext, _ s: ComposedStage) {
        for (index, band) in [(-380.0, 120.0, 220.0), (60.0, 150.0, 300.0), (-200.0, 176.0, 180.0)].enumerated() {
            let drift = (s.still ? 0 : -s.t * (8 + Double(index) * 5))
            line(c, [CGPoint(x: band.0 + drift, y: band.1), CGPoint(x: band.0 + band.2 + drift, y: band.1)], s.dim, 7)
        }
        let travel = s.still ? 0.7 : 1 - exp(-max(0, s.t) * 0.42)
        let lift = ease((s.beat + 0.2) / 1.2)
        let offsets: [(Double, Double, Double)] = [(0, 0, 1.25), (-110, 44, 0.9), (-98, -52, 0.85), (-222, 86, 0.7), (-204, -96, 0.66)]
        for (index, bird) in offsets.enumerated() {
            let x = -150 + travel * 300 + bird.0
            let y = 60 - travel * 110 - lift * 40 + bird.1 + 5 * s.wave(2, offset: Double(index))
            let flap = s.still ? 0.4 : sin(s.t * 7.5 + Double(index) * 1.3)
            let span = 62 * bird.2, tip = (-26 - 22 * flap) * bird.2
            var wings = Path()
            wings.move(to: CGPoint(x: x - span, y: y + tip))
            wings.addQuadCurve(to: CGPoint(x: x, y: y), control: CGPoint(x: x - span * 0.42, y: y + tip * 1.25 - 6))
            wings.addQuadCurve(to: CGPoint(x: x + span, y: y + tip), control: CGPoint(x: x + span * 0.42, y: y + tip * 1.25 - 6))
            c.stroke(wings, with: .color(index == 0 ? s.accent : s.ink.opacity(0.9)),
                     style: StrokeStyle(lineWidth: 9 * bird.2, lineCap: .round, lineJoin: .round))
        }
    }

    private func together(_ c: GraphicsContext, _ s: ComposedStage) {
        let close = ease(max(s.t / 3.2, (s.beat + 0.25) / 1.0))
        let gap = 210 - close * 142
        let r = 118.0
        let left = CGRect(x: -gap - r, y: -20 - r, width: r * 2, height: r * 2)
        let right = CGRect(x: gap - r, y: -20 - r, width: r * 2, height: r * 2)
        if gap < r {
            var lens = c
            lens.clip(to: Path(ellipseIn: left))
            lens.fill(Path(ellipseIn: right), with: .linearGradient(
                Gradient(colors: [s.accentLight.opacity(0.35 + 0.65 * s.hit), s.accentDeep.opacity(0.35 + 0.65 * s.hit)]),
                startPoint: CGPoint(x: 0, y: -138), endPoint: CGPoint(x: 0, y: 98)))
        }
        halo(c, Path(ellipseIn: CGRect(x: -r * 0.5, y: -20 - r * 0.8, width: r, height: r * 1.6)), s.accent, radius: 40, opacity: 0.55 * s.hit * (gap < r ? 1 : 0))
        c.stroke(Path(ellipseIn: left), with: .color(s.ink), lineWidth: 11)
        c.stroke(Path(ellipseIn: right), with: .color(s.accent), lineWidth: 11)
    }

    private func apart(_ c: GraphicsContext, _ s: ComposedStage) {
        let away = ease(max(s.t / 4, (s.beat + 0.2) / 1.5))
        let x = 46 + away * 290
        let dashes = 15
        for i in 0..<dashes {
            let u = (Double(i) + 0.5) / Double(dashes)
            let px = -x + 56 + (2 * x - 112) * u
            guard 2 * x - 112 > 30 else { break }
            disc(c, x: px, y: -20 + 10 * sin(u * .pi) * s.wave(1.1), r: 3.2, s.ink.opacity(0.75 - away * 0.45))
        }
        disc(c, x: -x, y: -20, r: 46, s.ink)
        orb(c, x: x, y: -20, r: 46, s, glow: 0.45)
        line(c, [CGPoint(x: -400, y: 120), CGPoint(x: 400, y: 120)], s.dim, 4)
        for side in [-1.0, 1.0] {
            c.fill(Path(ellipseIn: CGRect(x: side * x - 40, y: 113, width: 80, height: 14)), with: .color(s.dim))
        }
    }

    private func bloom(_ c: GraphicsContext, _ s: ComposedStage) {
        let grow = ease(s.t / 0.9)
        var stem = Path()
        stem.move(to: CGPoint(x: 10, y: 185))
        stem.addQuadCurve(to: CGPoint(x: 0, y: -30), control: CGPoint(x: -34, y: 80))
        c.stroke(stem.trimmedPath(from: 0, to: grow), with: .color(s.dim), style: StrokeStyle(lineWidth: 11, lineCap: .round))
        for (side, y) in [(-1.0, 96.0), (1.0, 52.0)] {
            let leaf = ease((s.t - 0.35) / 0.6)
            var p = Path()
            let rootX = y > 60 ? -15.0 : -18.0
            p.move(to: CGPoint(x: rootX, y: y))
            p.addQuadCurve(to: CGPoint(x: rootX + side * 104 * leaf, y: y - 36 * leaf), control: CGPoint(x: rootX + side * 40 * leaf, y: y - 60 * leaf))
            p.addQuadCurve(to: CGPoint(x: rootX, y: y), control: CGPoint(x: rootX + side * 66 * leaf, y: y + 14 * leaf))
            c.fill(p, with: .color(s.dim))
        }
        var flower = c
        flower.translateBy(x: 0, y: -52)
        flower.rotate(by: .degrees(4 * s.wave(0.9)))
        for layer in 0..<2 {
            let count = 8
            for i in 0..<count {
                let open = ease(max((s.t - 0.5) / 2.2, (s.beat + 0.1 - Double(i) * 0.045 - Double(layer) * 0.18) / 0.75))
                guard open > 0 else { continue }
                var petal = flower
                petal.rotate(by: .radians(Double(i) / Double(count) * 2 * .pi + Double(layer) * .pi / Double(count)))
                let length = (layer == 0 ? 128.0 : 84.0) * open, width = (layer == 0 ? 33.0 : 25.0) * (0.45 + 0.55 * open)
                var p = Path()
                p.move(to: .zero)
                p.addCurve(to: CGPoint(x: 0, y: -length), control1: CGPoint(x: width * 1.5, y: -length * 0.35), control2: CGPoint(x: width, y: -length * 0.95))
                p.addCurve(to: .zero, control1: CGPoint(x: -width, y: -length * 0.95), control2: CGPoint(x: -width * 1.5, y: -length * 0.35))
                if layer == 0 {
                    petal.fill(p, with: .linearGradient(Gradient(colors: [s.accentDeep, s.accent, s.accentLight]),
                                                        startPoint: .zero, endPoint: CGPoint(x: 0, y: -length)))
                }
                if layer == 1 { petal.fill(p, with: .color(s.ink.opacity(0.36))) }
            }
        }
        disc(flower, x: 0, y: 0, r: 15 + 14 * ease(max(s.t / 1.5, s.beat / 0.6)), s.ink)
    }

    private func eye(_ c: GraphicsContext, _ s: ComposedStage, crying: Bool) {
        var openness = ease(s.t / 0.5)
        if !s.still, !crying {
            let blink = (s.t + 0.9).truncatingRemainder(dividingBy: 3.1)
            if blink < 0.16 { openness *= abs(blink - 0.08) / 0.08 }
        }
        let centerY = crying ? -70.0 : -15.0
        let half = 250.0, lid = (crying ? 96.0 : 128.0) * openness
        var almond = Path()
        almond.move(to: CGPoint(x: -half, y: centerY))
        almond.addQuadCurve(to: CGPoint(x: half, y: centerY), control: CGPoint(x: 0, y: centerY - lid * 2))
        almond.addQuadCurve(to: CGPoint(x: -half, y: centerY), control: CGPoint(x: 0, y: centerY + lid * 2))
        var inside = c
        inside.clip(to: almond)
        inside.fill(almond, with: .color(s.ink))
        let look = crying ? 0 : 34 * s.wave(0.8) * (1 - s.hit)
        let irisR = crying ? 70.0 : 92.0
        inside.fill(Path(ellipseIn: CGRect(x: look - irisR, y: centerY - irisR, width: irisR * 2, height: irisR * 2)),
                    with: .radialGradient(Gradient(colors: [s.accentLight, s.accent, s.accentDeep]),
                                          center: CGPoint(x: look, y: centerY), startRadius: irisR * 0.3, endRadius: irisR))
        disc(inside, x: look, y: centerY, r: irisR * (0.44 + 0.10 * s.hit), s.deep)
        disc(inside, x: look + irisR * 0.34, y: centerY - irisR * 0.36, r: irisR * 0.17, s.ink)
        c.stroke(almond, with: .color(s.ink), style: StrokeStyle(lineWidth: 9, lineJoin: .round))
        if !crying {
            for i in 0..<5 {
                let u = (Double(i) + 0.5) / 5
                let x = -half * 0.62 + u * half * 1.24
                let top = centerY - lid * (1 - pow(x / half, 2)) - 10
                line(c, [CGPoint(x: x, y: top), CGPoint(x: x + (u - 0.5) * 34, y: top - 26 * openness)], s.ink.opacity(0.85), 6)
            }
            return
        }
        // One tear gathers on the word, then falls and rings the ground.
        let cycle = s.still ? 0.55 : (max(0, s.beat + 0.5) * 0.55).truncatingRemainder(dividingBy: 1)
        guard s.beat > -0.5 || s.still else { return }
        let gather = min(1, cycle / 0.28), drop = max(0, (cycle - 0.28) / 0.72)
        let y = centerY + 50 + drop * drop * 185
        var tear = Path()
        let size = 27 * (0.35 + 0.65 * gather)
        tear.move(to: CGPoint(x: 86, y: y - size * 1.7))
        tear.addCurve(to: CGPoint(x: 86, y: y + size), control1: CGPoint(x: 86 + size * 1.45, y: y - size * 0.1), control2: CGPoint(x: 86 + size * 1.1, y: y + size))
        tear.addCurve(to: CGPoint(x: 86, y: y - size * 1.7), control1: CGPoint(x: 86 - size * 1.1, y: y + size), control2: CGPoint(x: 86 - size * 1.45, y: y - size * 0.1))
        c.fill(tear, with: .color(s.accent.opacity(drop > 0.9 ? (1 - drop) * 10 : 1)))
        line(c, [CGPoint(x: -64, y: 172), CGPoint(x: 236, y: 172)], s.dim, 4)
        if drop > 0.82 || s.still {
            let ring = s.still ? 0.5 : (drop - 0.82) / 0.18
            c.stroke(Path(ellipseIn: CGRect(x: 86 - 16 - ring * 44, y: 172 - 5 - ring * 6, width: 32 + ring * 88, height: 10 + ring * 12)),
                     with: .color(s.accent.opacity(1 - ring * 0.7)), lineWidth: 3)
        }
    }

    private func door(_ c: GraphicsContext, _ s: ComposedStage) {
        let open = ease(max((s.t - 0.4) / 3.5, (s.directed + 0.1) / 0.9)) * (s.beat > -0.3 || s.t > 0.4 ? 1 : 0)
        line(c, [CGPoint(x: -400, y: 176), CGPoint(x: 400, y: 176)], s.dim, 4)
        // Light spills across the floor as the door swings.
        var spill = Path()
        spill.addLines([CGPoint(x: -78, y: 176), CGPoint(x: 78, y: 176), CGPoint(x: 78 + 190 * open, y: 232), CGPoint(x: -78 - 40 * open, y: 232)])
        spill.closeSubpath()
        c.fill(spill, with: .linearGradient(Gradient(colors: [s.accent.opacity(0.55 * open), s.accent.opacity(0)]),
                                            startPoint: CGPoint(x: 0, y: 176), endPoint: CGPoint(x: 0, y: 232)))
        let doorway = Path(CGRect(x: -78, y: -170, width: 156, height: 346))
        halo(c, doorway, s.accent, radius: 38, opacity: 0.6 * open)
        c.fill(doorway, with: .linearGradient(Gradient(colors: [s.accentLight.opacity(0.16 + 0.84 * open), s.accent.opacity(0.16 + 0.84 * open)]),
                                              startPoint: CGPoint(x: 0, y: -170), endPoint: CGPoint(x: 0, y: 176)))
        c.stroke(Path(CGRect(x: -86, y: -178, width: 172, height: 354)), with: .color(s.ink), style: StrokeStyle(lineWidth: 10, lineJoin: .round))
        // The panel is hinged on the left and foreshortens as it opens.
        let width = 156 * (1 - open * 0.72), skew = 46 * open
        var panel = Path()
        panel.addLines([CGPoint(x: -78, y: -170), CGPoint(x: -78 + width, y: -170 + skew * 0.35),
                        CGPoint(x: -78 + width, y: 176 + skew * 0.45), CGPoint(x: -78, y: 176)])
        panel.closeSubpath()
        var clipped = c
        clipped.clip(to: Path(CGRect(x: -430, y: -210, width: 860, height: 386 + 60)))
        clipped.fill(panel, with: slab(s, CGRect(x: -78, y: -170, width: 156, height: 346)))
        clipped.stroke(panel, with: .color(s.ink.opacity(0.5)), lineWidth: 3)
        disc(clipped, x: -78 + width - 20 * (1 - open * 0.5), y: 10 + skew * 0.6, r: 8, s.ink)
    }

    private func mountain(_ c: GraphicsContext, _ s: ComposedStage) {
        let rise = ease(max(s.t / 2.4, (s.beat + 0.2) / 1.3))
        orb(c, x: 96, y: 40 - rise * 150, r: 70, s, glow: 0.6)
        let ridges: [[(Double, Double)]] = [
            [(-430, 185), (-430, 60), (-300, -30), (-190, 50), (-60, -60), (70, 60), (200, -10), (330, 80), (430, 30), (430, 185)],
            [(-430, 185), (-360, 110), (-160, -130), (-20, 40), (60, -10), (250, 185)],
            [(60, 185), (240, -70), (330, 30), (380, 0), (430, 60), (430, 185)]
        ]
        let land = faded(c)
        for (index, ridge) in ridges.enumerated() {
            var p = Path()
            p.addLines(ridge.map { CGPoint(x: $0.0, y: $0.1) }); p.closeSubpath()
            let shade = s.dim.opacity(index == 0 ? 0.5 : (index == 1 ? 1 : 0.8))
            land.fill(p, with: .linearGradient(Gradient(stops: [
                .init(color: shade, location: 0), .init(color: shade, location: 0.55), .init(color: shade.opacity(0), location: 1)
            ]), startPoint: CGPoint(x: 0, y: -130), endPoint: CGPoint(x: 0, y: 188)))
        }
        var cap = Path()
        cap.addLines([CGPoint(x: -160, y: -130), CGPoint(x: -116, y: -77), CGPoint(x: -138, y: -62), CGPoint(x: -160, y: -84),
                      CGPoint(x: -184, y: -60), CGPoint(x: -206, y: -75)])
        cap.closeSubpath()
        c.fill(cap, with: .color(s.ink))
        var cap2 = Path()
        cap2.addLines([CGPoint(x: 240, y: -70), CGPoint(x: 276, y: -30), CGPoint(x: 256, y: -22), CGPoint(x: 238, y: -40), CGPoint(x: 218, y: -24), CGPoint(x: 204, y: -19)])
        cap2.closeSubpath()
        c.fill(cap2, with: .color(s.ink.opacity(0.85)))
        for i in 0..<3 {
            let x = -330 + Double(i) * 44 + (s.still ? 0 : s.t * 9), y = -150 + Double(i % 2) * 22
            let flap = 6 * s.wave(6, offset: Double(i))
            line(c, [CGPoint(x: x - 13, y: y - 6 - flap), CGPoint(x: x, y: y), CGPoint(x: x + 13, y: y - 6 - flap)], s.ink.opacity(0.75), 3)
        }
    }

    private func snow(_ c: GraphicsContext, _ s: ComposedStage) {
        var hill = Path()
        hill.move(to: CGPoint(x: -430, y: 185))
        hill.addCurve(to: CGPoint(x: 430, y: 185), control1: CGPoint(x: -180, y: 70), control2: CGPoint(x: 180, y: 110))
        hill.closeSubpath()
        c.fill(hill, with: slab(s, CGRect(x: -430, y: 100, width: 860, height: 85)))
        // A lone pine gives the snowfall scale.
        for (index, tier) in [(-96.0, 46.0), (-52.0, 62.0), (-4.0, 80.0)].enumerated() {
            var p = Path()
            p.addLines([CGPoint(x: -230, y: tier.0 - 62), CGPoint(x: -230 + tier.1, y: tier.0 + 30), CGPoint(x: -230 - tier.1, y: tier.0 + 30)])
            p.closeSubpath()
            c.fill(p, with: .color(index == 0 ? s.ink.opacity(0.85) : s.dim.opacity(1)))
            c.stroke(p, with: .color(s.ink.opacity(0.35)), lineWidth: 2)
        }
        c.fill(Path(CGRect(x: -238, y: 26, width: 16, height: 100)), with: .color(s.dim))
        for i in 0..<34 {
            let phase = s.loop(0.16 + hash(i, 51) * 0.12, offset: hash(i, 52))
            let x = -410 + hash(i, 53) * 820 + 26 * sin(phase * 9 + Double(i))
            let y = -200 + phase * 380
            let size = 2.5 + hash(i, 54) * 4
            if i % 7 == 0 {
                var flake = c
                flake.translateBy(x: x, y: y); flake.rotate(by: .radians(phase * 4))
                for k in 0..<3 {
                    let a = Double(k) * .pi / 3
                    line(flake, [CGPoint(x: cos(a) * -13, y: sin(a) * -13), CGPoint(x: cos(a) * 13, y: sin(a) * 13)], i == 0 ? s.accent : s.accent.opacity(0.9), 3)
                }
            } else {
                disc(c, x: x, y: y, r: size, s.ink.opacity(0.5 + hash(i, 55) * 0.45))
            }
        }
    }

    // MARK: Ambient scenes

    private func bokeh(_ c: GraphicsContext, _ s: ComposedStage) {
        // Out-of-focus lights. One flares with every word.
        var field = c
        field.blendMode = .plusLighter
        for i in 0..<22 {
            let drift = s.wave(0.16 + hash(i, 101) * 0.2, offset: Double(i))
            let x = -410 + hash(i, 102) * 820 + drift * 26
            let y = -190 + hash(i, 103) * 350 + s.wave(0.12, offset: Double(i) * 2) * 12
            let r = 22 + hash(i, 104) * 54
            let color = i % 3 == 0 ? s.alt : (i % 3 == 1 ? s.accent : s.accentLight)
            let lead = i % 7 == s.word % 7
            let level = (0.10 + hash(i, 105) * 0.14) * (1 + (lead ? 2.2 : 0.35) * s.pulse)
            let rect = CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)
            field.fill(Path(ellipseIn: rect), with: .radialGradient(
                Gradient(stops: [.init(color: color.opacity(level * 0.75), location: 0), .init(color: color.opacity(level), location: 0.82),
                                 .init(color: color.opacity(0), location: 1)]),
                center: CGPoint(x: x, y: y), startRadius: 0, endRadius: r))
            field.stroke(Path(ellipseIn: rect.insetBy(dx: r * 0.16, dy: r * 0.16)), with: .color(color.opacity(level * 0.9)), lineWidth: 1.4)
        }
    }

    private func silk(_ c: GraphicsContext, _ s: ComposedStage) {
        // A ribbon of light made of many threads, swelling with each word.
        var field = faded(c)
        field.blendMode = .plusLighter
        let flow = s.still ? 1.3 : s.t * 0.55
        let swell = 1 + 0.35 * s.pulse
        for thread in 0..<34 {
            let u = Double(thread) / 33
            var p = Path()
            var x = -440.0
            while x <= 440 {
                let envelope = 0.35 + 0.65 * sin((x + 440) / 880 * .pi)
                let y = -20 + (64 * sin(x / 150 + flow + u * 1.4) + 30 * sin(x / 67 - flow * 1.3 + u * 3.1)) * envelope * swell
                    + (u - 0.5) * 120 * envelope
                if x == -440 { p.move(to: CGPoint(x: x, y: y)) } else { p.addLine(to: CGPoint(x: x, y: y)) }
                x += 10
            }
            let edge = sin(u * .pi)
            field.stroke(p, with: .linearGradient(
                Gradient(colors: [s.alt.opacity(0.10 + 0.22 * edge), s.accentLight.opacity(0.16 + 0.34 * edge), s.accent.opacity(0.10 + 0.22 * edge)]),
                startPoint: CGPoint(x: -440, y: 0), endPoint: CGPoint(x: 440, y: 0)), lineWidth: 1.1 + edge * 1.2)
        }
    }

    private func orbit(_ c: GraphicsContext, _ s: ComposedStage) {
        starfield(c, s, count: 24, height: 380)
        let turn = s.still ? 0.9 : s.t
        // A ripple leaves the planet with every word.
        if s.beat >= 0, !s.still {
            let p = min(1, s.beat / 1.1)
            let r = 70 + p * 250
            c.stroke(Path(ellipseIn: CGRect(x: -r, y: -15 - r * 0.34, width: r * 2, height: r * 0.68)),
                     with: .color(s.accentLight.opacity((1 - p) * 0.7)), lineWidth: 2.5)
        }
        let rings: [(Double, Double, Double)] = [(150, 0.9, 16), (235, 0.55, 9), (330, 0.32, 12)]
        func moon(_ ring: (Double, Double, Double), _ index: Int, front: Bool) {
            let angle = turn * ring.1 + Double(index) * 2.1
            guard (sin(angle) > 0) == front else { return }
            let x = cos(angle) * ring.0, y = -15 + sin(angle) * ring.0 * 0.34
            if index == 1 { orb(c, x: x, y: y, r: ring.2, s, glow: 0.5) }
            else {
                halo(c, Path(ellipseIn: CGRect(x: x - ring.2, y: y - ring.2, width: ring.2 * 2, height: ring.2 * 2)), s.ink, radius: 8, opacity: 0.5)
                disc(c, x: x, y: y, r: ring.2, s.ink)
            }
        }
        for ring in rings {
            c.stroke(Path(ellipseIn: CGRect(x: -ring.0, y: -15 - ring.0 * 0.34, width: ring.0 * 2, height: ring.0 * 0.68)),
                     with: .color(s.ink.opacity(0.20)), lineWidth: 1.5)
        }
        for (index, ring) in rings.enumerated() { moon(ring, index, front: false) }
        orb(c, x: 0, y: -15, r: 62, s, glow: 0.55 + 0.35 * s.pulse)
        // Bands on the planet.
        var bands = c
        bands.clip(to: Path(ellipseIn: CGRect(x: -62, y: -77, width: 124, height: 124)))
        for band in 0..<4 {
            let y = -58 + Double(band) * 26
            bands.fill(Path(ellipseIn: CGRect(x: -90, y: y, width: 180, height: 13)), with: .color(s.accentDeep.opacity(0.28)))
        }
        for (index, ring) in rings.enumerated() { moon(ring, index, front: true) }
    }

    private func petals(_ c: GraphicsContext, _ s: ComposedStage) {
        // Petals on a slow wind; a gust answers each word.
        halo(c, Path(ellipseIn: CGRect(x: -300, y: 120, width: 600, height: 90)), s.accent, radius: 60, opacity: 0.22)
        let gust = 26 * s.pulse
        for i in 0..<26 {
            let phase = s.loop(0.07 + hash(i, 111) * 0.06, offset: hash(i, 112))
            let sway = sin(phase * 7 + Double(i))
            let x = -420 + hash(i, 113) * 840 + sway * 38 + gust * (0.4 + hash(i, 116))
            let y = -215 + phase * 410
            let size = 10 + hash(i, 114) * 15
            var petal = c
            petal.opacity = min(1, phase * 6, (1 - phase) * 4) * (0.55 + hash(i, 115) * 0.45)
            petal.translateBy(x: x, y: y)
            petal.rotate(by: .radians(phase * 5 + Double(i)))
            // Foreshortening as it tumbles.
            petal.scaleBy(x: 1, y: 0.45 + 0.55 * abs(sin(phase * 9 + Double(i))))
            var p = Path()
            p.move(to: CGPoint(x: 0, y: -size))
            p.addCurve(to: CGPoint(x: 0, y: size), control1: CGPoint(x: size * 0.95, y: -size * 0.5), control2: CGPoint(x: size * 0.7, y: size * 0.8))
            p.addCurve(to: CGPoint(x: 0, y: -size), control1: CGPoint(x: -size * 0.7, y: size * 0.8), control2: CGPoint(x: -size * 0.95, y: -size * 0.5))
            petal.fill(p, with: .linearGradient(Gradient(colors: [i % 4 == 0 ? s.ink : s.accentLight, i % 4 == 0 ? s.accentLight : s.accent, s.accentDeep]),
                                                startPoint: CGPoint(x: -size * 0.4, y: -size), endPoint: CGPoint(x: size * 0.4, y: size)))
        }
    }
}
