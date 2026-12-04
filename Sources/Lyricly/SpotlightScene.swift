import SwiftUI
import AppKit

/// A live stage. The line waits in the dark; a follow-spot swings to each word as it is sung,
/// coloured beams sweep the haze, and a crowd holds up its lights.
struct SpotlightScene: View {
    let current: String
    let activeWord: Int
    let wordPosition: Double
    var wordBoundaries: [Double]? = nil
    var playbackTime: Double? = nil
    var trackTitle: String = ""
    var trackArtist: String = ""
    var palette: StudioPalette = .album
    var typography: StudioTypography = .modern
    var settings: StudioSettings = StudioSettings()
    var motionAmount: Double = 1
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    private var still: Bool { systemReduceMotion || motionAmount == 0 }
    private var clock: SongClock { SongClock(playbackTime: playbackTime, boundaries: wordBoundaries, wordPosition: wordPosition, activeWord: activeWord) }

    private var gelA: Color { StyleKit.turned(palette.accent, by: 0, saturation: 1.15) }
    /// Two gels a lighting designer would pair: the accent and a cooler neighbour. Never complements.
    private var gelB: Color { StyleKit.turned(palette.accent, by: -58, saturation: 1.05) }
    private var warm: Color { Color(red: 1, green: 0.95, blue: 0.86) }

    var body: some View {
        GeometryReader { geometry in
            let scale = min(geometry.size.width / 1200, geometry.size.height / 675)
            Canvas { context, size in
                context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(red: 0.018, green: 0.016, blue: 0.026)))
                var stage = context
                stage.translateBy(x: size.width / 2 - 600 * scale, y: size.height / 2 - 337.5 * scale)
                stage.scaleBy(x: scale, y: scale)
                show(stage)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(current)
    }

    private func face(_ size: CGFloat) -> NSFont {
        StyleKit.roomFace(typography, size: size, weight: .heavy, natural: .default)
    }

    /// A shaft of light through haze: a wide soft body, a brighter heart, and a thin hot core.
    private func beam(_ c: GraphicsContext, from: CGPoint, to: CGPoint, spread: CGFloat, color: Color, strength: Double) {
        func cone(_ top: CGFloat, _ bottom: CGFloat) -> Path {
            var path = Path()
            path.move(to: CGPoint(x: from.x - top, y: from.y)); path.addLine(to: CGPoint(x: from.x + top, y: from.y))
            path.addLine(to: CGPoint(x: to.x + bottom, y: to.y)); path.addLine(to: CGPoint(x: to.x - bottom, y: to.y))
            path.closeSubpath()
            return path
        }
        for (top, bottom, blur, near, far) in [(10.0, spread * 1.35, 30.0, 0.30, 0.05), (6.0, spread * 0.80, 16.0, 0.34, 0.07), (2.5, spread * 0.30, 7.0, 0.30, 0.03)] {
            c.drawLayer { layer in
                layer.blendMode = .plusLighter
                layer.addFilter(.blur(radius: blur))
                layer.fill(cone(top, bottom), with: .linearGradient(
                    Gradient(colors: [color.opacity(near * strength), color.opacity(far * strength)]), startPoint: from, endPoint: to))
            }
        }
    }

    private func show(_ c: GraphicsContext) {
        let time = clock
        let ambient = still ? 1.7 : time.ambient
        let words = current.split(whereSeparator: \.isWhitespace).map { settings.letterCase.apply(String($0)) }
        let layout = StyleKit.rows(words, font: face, size: 128 * settings.normalized.textScale, maxWidth: 1010,
                                   maxHeight: 330, maxRows: 3, centre: CGPoint(x: 600, y: 322), gapEm: 0.26, leadingEm: 1.08)
        let fixtures: [CGFloat] = [232, 416, 600, 784, 968]

        // Haze hanging under the rig.
        c.fill(Path(CGRect(x: -400, y: -200, width: 2000, height: 1100)), with: .radialGradient(
            Gradient(colors: [.white.opacity(0.075), .clear]), center: CGPoint(x: 600, y: 60), startRadius: 0, endRadius: 760))

        // Coloured wash beams sweep slowly behind the words.
        for (slot, x) in fixtures.enumerated() where slot != 2 {
            let swing = sin(ambient * (0.42 + Double(slot) * 0.07) + Double(slot) * 1.9)
            let target = CGPoint(x: x + CGFloat(swing) * 250 + (slot < 2 ? 120 : -120), y: 640)
            let gel = slot.isMultiple(of: 3) ? gelA : gelB
            beam(c, from: CGPoint(x: x, y: 44), to: target, spread: 84, color: gel, strength: 0.85)
            // Where it lands on the stage floor.
            c.drawLayer { layer in
                layer.blendMode = .plusLighter
                layer.addFilter(.blur(radius: 24)); layer.opacity = 0.42
                layer.fill(Path(ellipseIn: CGRect(x: target.x - 150, y: 566, width: 300, height: 44)), with: .color(gel))
            }
        }

        // The follow-spot: it leaves the last word and lands on this one with a damped swing.
        if !layout.words.isEmpty {
            let index = min(max(0, activeWord), layout.words.count - 1)
            let now = layout.words[index].frame
            let before = layout.words[max(0, index - 1)].frame
            let travel = still || index == 0 ? 1 : KineticPhrase.spring(time.since(index) / 0.32)
            let target = CGPoint(x: before.midX + (now.midX - before.midX) * travel, y: before.midY + (now.midY - before.midY) * travel)
            let half = (before.width + (now.width - before.width) * min(1, max(0, travel))) / 2 + 46
            if time.lineAge >= 0 || still {
                // Pool of light on the word itself.
                c.drawLayer { layer in
                    layer.blendMode = .plusLighter
                    layer.addFilter(.blur(radius: 34))
                    layer.fill(Path(ellipseIn: CGRect(x: target.x - half, y: target.y - now.height * 0.75, width: half * 2, height: now.height * 1.5)),
                               with: .color(warm.opacity(0.20)))
                }
                beam(c, from: CGPoint(x: 600, y: 44), to: CGPoint(x: target.x, y: target.y + now.height * 0.2), spread: half, color: warm, strength: 0.78)
            }
        }

        // The words: in the dark, then lit, then left glowing softly.
        for word in layout.words {
            let since = time.since(word.index)
            let lit = still ? (since >= 0 ? 1.0 : 0) : StyleKit.ease(since / 0.16)
            let active = word.index == activeWord && since >= 0
            var layer = c
            if active, !still {
                let pop = (1 - KineticPhrase.spring(since / 0.42)) * motionAmount
                layer.translateBy(x: word.frame.midX, y: word.frame.midY)
                layer.scaleBy(x: 1 + 0.10 * pop, y: 1 + 0.10 * pop)
                layer.translateBy(x: -word.frame.midX, y: -word.frame.midY)
            }
            // Unlit lettering still catches a little spill from the room.
            layer.fill(word.path, with: .color(.white.opacity(0.13)))
            guard lit > 0 else { continue }
            let level = active ? 1.0 : 0.74
            // A word that has been sung stays lit by the wash: it keeps the colour of the gel nearest it.
            let wash = word.frame.midX < 600 ? gelA : gelB
            if active {
                layer.drawLayer { glow in
                    glow.blendMode = .plusLighter
                    glow.addFilter(.blur(radius: 22)); glow.opacity = 0.75 * lit
                    glow.fill(word.path, with: .color(warm))
                }
            }
            var face = layer
            face.opacity = lit * level
            // Lit from above: bright crown, warmer foot.
            face.fill(word.path, with: .linearGradient(Gradient(colors: active ? [.white, warm, StyleKit.mix(warm, gelA, 0.30)]
                                                                    : [StyleKit.mix(.white, wash, 0.12), StyleKit.mix(warm, wash, 0.42), StyleKit.mix(warm, wash, 0.72)]),
                                                       startPoint: CGPoint(x: 0, y: word.frame.minY), endPoint: CGPoint(x: 0, y: word.frame.maxY)))
        }

        rig(c, fixtures: fixtures)
        crowd(c, ambient: ambient)
    }

    private func rig(_ c: GraphicsContext, fixtures: [CGFloat]) {
        // The truss, and a hot lens on every fixture.
        c.fill(Path(CGRect(x: -400, y: 0, width: 2000, height: 30)), with: .color(.black))
        var lattice = Path()
        var x: CGFloat = -400
        while x < 1600 { lattice.move(to: CGPoint(x: x, y: 30)); lattice.addLine(to: CGPoint(x: x + 22, y: 8)); lattice.addLine(to: CGPoint(x: x + 44, y: 30)); x += 44 }
        c.stroke(lattice, with: .color(.white.opacity(0.07)), lineWidth: 2)
        c.fill(Path(CGRect(x: -400, y: 28, width: 2000, height: 3)), with: .color(.white.opacity(0.08)))
        c.fill(Path(CGRect(x: -400, y: 6, width: 2000, height: 2)), with: .color(.white.opacity(0.05)))
        for (slot, x) in fixtures.enumerated() {
            let color = slot == 2 ? warm : (slot.isMultiple(of: 3) ? gelA : gelB)
            c.fill(Path(roundedRect: CGRect(x: x - 17, y: 22, width: 34, height: 28), cornerRadius: 6), with: .color(Color(white: 0.07)))
            c.drawLayer { layer in
                layer.blendMode = .plusLighter
                layer.addFilter(.blur(radius: 12))
                layer.fill(Path(ellipseIn: CGRect(x: x - 22, y: 30, width: 44, height: 36)), with: .color(color))
            }
            c.fill(Path(ellipseIn: CGRect(x: x - 9, y: 40, width: 18, height: 11)), with: .color(.white))
            // The lens flares the way a film camera sees a stage light: one long horizontal streak.
            let reach: CGFloat = slot == 2 ? 130 : 70
            c.drawLayer { layer in
                layer.blendMode = .plusLighter
                layer.addFilter(.blur(radius: 1.6))
                layer.fill(Path(CGRect(x: x - reach, y: 44, width: reach * 2, height: 2.4)), with: .linearGradient(
                    Gradient(colors: [color.opacity(0), color.opacity(0.85), color.opacity(0)]), startPoint: CGPoint(x: x - reach, y: 0), endPoint: CGPoint(x: x + reach, y: 0)))
                layer.fill(Path(CGRect(x: x - reach * 0.4, y: 44.6, width: reach * 0.8, height: 1.2)), with: .linearGradient(
                    Gradient(colors: [.white.opacity(0), .white.opacity(0.9), .white.opacity(0)]), startPoint: CGPoint(x: x - reach * 0.4, y: 0), endPoint: CGPoint(x: x + reach * 0.4, y: 0)))
            }
        }
    }

    /// One member of the audience: head, neck and shoulders, sometimes with both arms in the air.
    private func person(x: Double, base: Double, scale k: Double, arms: Double) -> (body: Path, limbs: [Path]) {
        var path = Path(ellipseIn: CGRect(x: x - 15 * k, y: base - 84 * k, width: 30 * k, height: 37 * k))
        path.move(to: CGPoint(x: x - 54 * k, y: base + 80))
        path.addCurve(to: CGPoint(x: x - 9 * k, y: base - 52 * k), control1: CGPoint(x: x - 56 * k, y: base - 30 * k), control2: CGPoint(x: x - 14 * k, y: base - 34 * k))
        path.addLine(to: CGPoint(x: x + 9 * k, y: base - 52 * k))
        path.addCurve(to: CGPoint(x: x + 54 * k, y: base + 80), control1: CGPoint(x: x + 14 * k, y: base - 34 * k), control2: CGPoint(x: x + 56 * k, y: base - 30 * k))
        path.closeSubpath()
        var limbs: [Path] = []
        guard arms > 0 else { return (path, limbs) }
        for side in [-1.0, 1.0] {
            // Upper arm out from the shoulder, forearm up: an arm, not a bracket.
            let shoulder = CGPoint(x: x + side * 36 * k, y: base - 30 * k)
            let elbow = CGPoint(x: x + side * 50 * k, y: base - (72 + arms * 8) * k)
            let hand = CGPoint(x: x + side * (40 + arms * 6) * k, y: base - (122 + arms * 22) * k)
            let arm = Path { $0.move(to: shoulder); $0.addLine(to: elbow); $0.addLine(to: hand) }
            // Arms and hands are filled on their own so overlapping shapes never cancel into holes.
            limbs.append(arm.strokedPath(StrokeStyle(lineWidth: 11 * k, lineCap: .round, lineJoin: .round)))
            limbs.append(Path(ellipseIn: CGRect(x: hand.x - 7.5 * k, y: hand.y - 11 * k, width: 15 * k, height: 17 * k)))
        }
        return (path, limbs)
    }

    private func crowd(_ c: GraphicsContext, ambient: Double) {
        // The lip of the stage, catching the light.
        c.fill(Path(CGRect(x: -400, y: 588, width: 2000, height: 2)), with: .linearGradient(
            Gradient(colors: [.white.opacity(0), .white.opacity(0.20), .white.opacity(0)]), startPoint: CGPoint(x: 100, y: 0), endPoint: CGPoint(x: 1100, y: 0)))
        var lights: [CGPoint] = []
        for rank in 0..<3 {
            let count = [24, 17, 11][rank]
            let scale = [0.50, 0.74, 1.12][rank]
            let base = [628.0, 664.0, 716.0][rank]
            var silhouette = Path()
            var limbs: [Path] = []
            var rims: [Path] = []
            for i in 0..<count {
                let pitch = 1500.0 / Double(count)
                let x = -150 + (Double(i) + 0.5) * pitch + (StyleKit.hash(i, 61 + rank) - 0.5) * pitch * 0.55
                let sway = still ? 0 : sin(ambient * 1.9 + Double(i) * 1.7 + Double(rank) * 2.3)
                let y = base + StyleKit.hash(i, 65 + rank) * 14 * scale + sway * 2.5
                let raised = StyleKit.hash(i, 67 + rank) > 0.70
                let arms = raised ? 0.5 + 0.5 * (still ? 0.6 : 0.5 + 0.5 * sin(ambient * 2.6 + Double(i))) : 0
                let figure = person(x: x + sway * 3, base: y, scale: scale, arms: arms)
                silhouette.addPath(figure.body)
                limbs.append(contentsOf: figure.limbs)
                // Each head's highlight is its own stroke; nothing joins one head to the next.
                var rim = Path()
                rim.addArc(center: CGPoint(x: x + sway * 3, y: y - 65.5 * scale), radius: 16 * scale, startAngle: .degrees(215), endAngle: .degrees(325), clockwise: false)
                rims.append(rim)
                // A few hold a light up.
                if rank < 2, !raised, StyleKit.hash(i, 69 + rank) > 0.80 { lights.append(CGPoint(x: x + 30 * scale, y: y - 118 * scale + sway * 5)) }
            }
            c.drawLayer { layer in
                // The nearest rank is out of the lens's focus.
                if rank == 2 { layer.addFilter(.blur(radius: 2.4)) }
                let shade = Color(white: [0.050, 0.026, 0.008][rank])
                layer.fill(silhouette, with: .color(shade))
                for limb in limbs { layer.fill(limb, with: .color(shade), style: FillStyle(eoFill: false)) }
                // Stage light just catches the tops of heads.
                for rim in rims {
                    layer.stroke(rim, with: .color(warm.opacity([0.20, 0.26, 0.16][rank])), style: StrokeStyle(lineWidth: 1.4 * scale + 0.4, lineCap: .round))
                }
            }
            // Haze between the ranks gives the room its depth.
            if rank < 2 {
                c.fill(Path(CGRect(x: -400, y: base - 70, width: 2000, height: 140)), with: .linearGradient(
                    Gradient(colors: [gelA.opacity(0), gelA.opacity(0.045), gelA.opacity(0)]), startPoint: CGPoint(x: 0, y: base - 70), endPoint: CGPoint(x: 0, y: base + 70)))
            }
        }
        for (index, point) in lights.enumerated() {
            let twinkle = still ? 0.85 : 0.70 + 0.30 * sin(ambient * 3.1 + Double(index) * 4.7)
            c.fill(Path(roundedRect: CGRect(x: point.x - 3, y: point.y, width: 6, height: 30), cornerRadius: 3), with: .color(Color(white: 0.02)))
            c.drawLayer { layer in
                layer.blendMode = .plusLighter
                layer.addFilter(.blur(radius: 8)); layer.opacity = twinkle
                layer.fill(Path(ellipseIn: CGRect(x: point.x - 10, y: point.y - 12, width: 20, height: 20)), with: .color(.white))
            }
            c.fill(Path(ellipseIn: CGRect(x: point.x - 2.6, y: point.y - 4.6, width: 5.2, height: 5.2)), with: .color(.white.opacity(twinkle)))
        }
    }
}
