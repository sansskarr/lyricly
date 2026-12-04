import SwiftUI

enum VisualFamily: String, CaseIterable, Identifiable, Codable {
    case liquid, light, particles
    var id: String { rawValue }
    var name: String {
        switch self {
        case .liquid: "Liquid platinum"
        case .light: "Refracted glass"
        case .particles: "Orbital silver"
        }
    }

    var assetName: String {
        switch self {
        case .liquid: "liquid-platinum"
        case .light: "refracted-glass"
        case .particles: "orbital-silver"
        }
    }

    static func select(line: String, seed: String) -> Self {
        let tokens = Set(line.lowercased().split { !$0.isLetter }.map(String.init))
        if !tokens.isDisjoint(with: ["rain", "water", "ocean", "sea", "river", "tears", "waves", "flow"]) { return .liquid }
        if !tokens.isDisjoint(with: ["light", "moon", "sun", "shine", "night", "fire", "glow"]) { return .light }
        if !tokens.isDisjoint(with: ["heart", "love", "stars", "dust", "dream", "fly", "sky"]) { return .particles }
        // Stable across launches; unknown phrases retain the track's family.
        let hash = seed.utf8.reduce(UInt64(5381)) { ($0 &* 33) &+ UInt64($1) }
        return allCases[Int(hash % UInt64(allCases.count))]
    }
}

struct ProceduralVisualScene: View {
    let line: String
    let seed: String
    var semanticTags: String = ""
    var wordPosition: Double = 0
    var activeWord: Int = 0
    let palette: StudioPalette
    let playing: Bool
    let atmosphere: StudioAtmosphere
    var selectedFamily: VisualFamily = .liquid
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var anchor = Date()
    @State private var accumulated: TimeInterval = 0
    @State private var running = false

    var body: some View {
        let family = selectedFamily
        let words = line.split(whereSeparator: \.isWhitespace)
        let focus = words.indices.contains(activeWord) ? String(words[activeWord]) : ""
        let direction = VisualDirector.direction(line: line, activeWord: focus, semanticTags: semanticTags)
        let recipe = VisualDirector.recipe(line: line, activeWord: focus, semanticTags: semanticTags)
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: !running || reduceMotion || atmosphere == .still)) { timeline in
            let elapsed = accumulated + (running ? timeline.date.timeIntervalSince(anchor) : 0)
            ProceduralField(family: family,
                            time: reduceMotion || atmosphere == .still ? 0 : elapsed * atmosphere.motionRate,
                            tint: palette == .album ? Color(red: 0.75, green: 0.79, blue: 0.88) : palette.colors[0],
                            direction: direction,
                            recipe: recipe,
                            wordPosition: wordPosition)
                .id("\(family.rawValue)|\(recipe.primary.rawValue)|\(recipe.secondary?.rawValue ?? "none")")
                .transition(.opacity)
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.7), value: direction.gesture)
                .animation(reduceMotion ? nil : .easeInOut(duration: 1.2), value: family)
        }
        .onAppear { anchor = Date(); running = playing }
        .onChange(of: playing) { _, value in
            if running { accumulated += Date().timeIntervalSince(anchor) }
            anchor = Date()
            running = value
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Aspect-correct procedural marks, drawn in logical units without bitmap stretching.
struct ProceduralField: View {
    let family: VisualFamily
    let time: Double
    let tint: Color
    var direction: VisualDirection? = nil
    var recipe: VisualSceneRecipe? = nil
    var wordPosition: Double = 0

    var body: some View {
        Canvas(rendersAsynchronously: true) { context, size in
            let unit = min(size.width / 1200, size.height / 675)
            guard unit > 0 else { return }
            context.translateBy(x: size.width * (0.73 + (recipe?.horizontalBias ?? 0)),
                                y: size.height * (0.52 + (recipe?.verticalBias ?? 0)))
            let spread = recipe?.spread ?? 1
            context.scaleBy(x: unit * spread, y: unit * spread)
            switch family {
            case .liquid: liquid(&context)
            case .light: light(&context)
            case .particles: particles(&context)
            }
            if let direction {
                if let secondary = recipe?.secondary {
                    context.drawLayer { layer in
                        gesture(&layer, direction: direction, kind: secondary, strength: 0.30)
                    }
                }
                gesture(&context, direction: direction, kind: recipe?.primary ?? direction.gesture,
                        strength: 0.72 + (recipe?.energy ?? 0.56) * 0.62)
            }
        }
        .mask {
            LinearGradient(stops: [.init(color: .white.opacity(0.02), location: 0),
                                   .init(color: .white.opacity(0.05), location: 0.34),
                                   .init(color: .white.opacity(0.52), location: 0.57),
                                   .init(color: .white, location: 0.76),
                                   .init(color: .white.opacity(0.55), location: 1)],
                           startPoint: .leading, endPoint: .trailing)
        }
        .blendMode(.screen)
        .clipped()
    }

    private func gesture(_ context: inout GraphicsContext, direction: VisualDirection,
                         kind: VisualGesture, strength: Double) {
        let progress = wordPosition.isFinite ? max(0, wordPosition) : 0
        let fraction = progress - floor(progress)
        let attack = max(0, 1 - abs(fraction - 0.16) / 0.24)
        let alpha = (0.55 + attack * 0.30) * max(0.72, direction.intensity) * strength
        let drift = sin(time * 0.43 + Double(direction.seed % 17)) * 19
        let halo = Path(ellipseIn: CGRect(x: -345, y: -290, width: 690, height: 580))
        context.fill(halo, with: .radialGradient(
            Gradient(colors: [tint.opacity(0.16 + attack * 0.07), tint.opacity(0.055), .clear]),
            center: .zero, startRadius: 25, endRadius: 345))
        focalField(&context, kind: kind, alpha: alpha, attack: attack, drift: drift)
        switch kind {
        case .flow:
            for index in 0..<9 {
                let y = Double(index - 4) * 37 + drift
                var path = Path()
                path.move(to: CGPoint(x: -440, y: y + 50))
                for step in 1...36 {
                    let x = -440.0 + Double(step) * 25
                    let wave = sin(x * 0.012 + time * 0.8 + Double(index) * 0.31) * (28 + attack * 18)
                    path.addLine(to: CGPoint(x: x, y: y + wave))
                }
                context.stroke(path, with: .color(tint.opacity(alpha * (index.isMultiple(of: 3) ? 1 : 0.43))), lineWidth: index.isMultiple(of: 3) ? 2.3 : 1)
            }
        case .radiance:
            for index in 0..<24 {
                let angle = Double(index) * .pi / 12 + time * 0.035
                let inner = 120.0 + Double(index % 4) * 12
                let outer = 300.0 + attack * 45 + Double(index % 5) * 12
                var path = Path()
                path.move(to: CGPoint(x: cos(angle) * inner, y: sin(angle) * inner))
                path.addLine(to: CGPoint(x: cos(angle) * outer, y: sin(angle) * outer))
                context.stroke(path, with: .color(tint.opacity(alpha * (index.isMultiple(of: 4) ? 0.85 : 0.3))), lineWidth: index.isMultiple(of: 4) ? 2 : 0.8)
            }
        case .veil:
            for index in 0..<9 {
                let radius = 115.0 + Double(index) * 22 + attack * 16
                let rect = CGRect(x: -radius, y: -radius * 0.62 + drift, width: radius * 2, height: radius * 1.24)
                context.stroke(Path(ellipseIn: rect), with: .color(tint.opacity(alpha * (index.isMultiple(of: 3) ? 0.72 : 0.28))), lineWidth: 1.2)
            }
        case .ascent:
            for index in 0..<19 {
                let x = Double(index - 9) * 32 + sin(Double(index) * 2.1) * 17
                let y = (Double(index * 37) + time * 23).truncatingRemainder(dividingBy: 530) - 265
                var path = Path()
                path.move(to: CGPoint(x: x, y: y + 60))
                path.addLine(to: CGPoint(x: x + drift * 0.5, y: y - 60 - attack * 28))
                context.stroke(path, with: .color(tint.opacity(alpha * 0.52)), lineWidth: index.isMultiple(of: 4) ? 2 : 0.7)
            }
        case .rush:
            for index in 0..<15 {
                let y = Double(index - 7) * 37
                let x = sin(Double(index) * 22.3) * 120 + time * 13
                var path = Path()
                path.move(to: CGPoint(x: x - 370, y: y + drift * 0.3))
                path.addLine(to: CGPoint(x: x + 60 + attack * 55, y: y - 18))
                context.stroke(path, with: .color(tint.opacity(alpha * (index.isMultiple(of: 3) ? 0.76 : 0.3))), lineWidth: index.isMultiple(of: 3) ? 2 : 0.8)
            }
        case .fracture:
            for index in 0..<15 {
                let angle = Double(index) * 2.399 + time * 0.025
                let radius = 55.0 + Double(index % 5) * 50 + attack * 28
                let x = cos(angle) * radius
                let y = sin(angle) * radius * 0.72
                var shard = Path()
                shard.move(to: CGPoint(x: x, y: y))
                shard.addLine(to: CGPoint(x: x + cos(angle + 0.3) * 80, y: y + sin(angle + 0.3) * 80))
                shard.addLine(to: CGPoint(x: x + cos(angle - 0.2) * 14, y: y + sin(angle - 0.2) * 14))
                shard.closeSubpath()
                context.fill(shard, with: .color(tint.opacity(alpha * (index.isMultiple(of: 4) ? 0.64 : 0.18))))
            }
        case .pulse:
            for index in 0..<8 {
                let radius = 55.0 + Double(index) * 38 + attack * 26 + sin(time * 1.25 - Double(index) * 0.38) * 9
                let rect = CGRect(x: -radius, y: -radius * 0.76, width: radius * 2, height: radius * 1.52)
                context.stroke(Path(ellipseIn: rect), with: .color(tint.opacity(alpha * (index.isMultiple(of: 3) ? 0.85 : 0.3))), lineWidth: index.isMultiple(of: 3) ? 2 : 0.8)
            }
        case .echo:
            for index in 0..<8 {
                let offset = Double(index) * 32 + attack * 16
                var path = Path()
                path.move(to: CGPoint(x: -240 + offset, y: -170))
                path.addCurve(to: CGPoint(x: 210 + offset, y: 180),
                              control1: CGPoint(x: 280 + offset, y: -180 + drift),
                              control2: CGPoint(x: -230 + offset, y: 170 + drift))
                context.stroke(path, with: .color(tint.opacity(alpha * (0.65 - Double(index) * 0.055))), lineWidth: index == 0 ? 2 : 0.8)
            }
        case .ambient:
            // An unfamiliar lyric still has a unique visual signature and
            // follows word timing. The seed is stable for this line.
            for index in 0..<12 {
                let phase = Double((direction.seed >> (index % 8 * 8)) & 0xff) / 255
                let y = Double(index - 6) * 36
                let span = 90 + phase * 210 + attack * 45
                let x = sin(time * (0.18 + phase * 0.12) + Double(index)) * 32
                var path = Path()
                path.move(to: CGPoint(x: x - span, y: y - 18))
                path.addQuadCurve(to: CGPoint(x: x + span, y: y + 18),
                                  control: CGPoint(x: x + drift, y: y + sin(phase * 6 + time * 0.35) * 60))
                context.stroke(path, with: .color(tint.opacity(alpha * (index.isMultiple(of: 4) ? 0.68 : 0.24))),
                               lineWidth: index.isMultiple(of: 4) ? 2 : 0.8)
            }
        }
    }

    private func focalField(_ context: inout GraphicsContext, kind: VisualGesture,
                            alpha: Double, attack: Double, drift: Double) {
        switch kind {
        case .flow:
            var sheet = Path()
            sheet.move(to: CGPoint(x: -410, y: 125 + drift))
            sheet.addCurve(to: CGPoint(x: 410, y: 64 + drift),
                           control1: CGPoint(x: -90, y: -36), control2: CGPoint(x: 130, y: 208))
            sheet.addLine(to: CGPoint(x: 410, y: 290))
            sheet.addCurve(to: CGPoint(x: -410, y: 225),
                           control1: CGPoint(x: 40, y: 180), control2: CGPoint(x: -140, y: 360))
            sheet.closeSubpath()
            context.fill(sheet, with: .linearGradient(
                Gradient(colors: [tint.opacity(0.01), tint.opacity(alpha * 0.22), tint.opacity(0.02)]),
                startPoint: CGPoint(x: -280, y: 100), endPoint: CGPoint(x: 290, y: 260)))
        case .radiance:
            let glow = Path(ellipseIn: CGRect(x: -235, y: -235, width: 470, height: 470))
            context.fill(glow, with: .radialGradient(
                Gradient(colors: [.white.opacity(alpha * (0.24 + attack * 0.13)), tint.opacity(alpha * 0.16), .clear]),
                center: .zero, startRadius: 0, endRadius: 235))
        case .veil:
            let cloud = Path(ellipseIn: CGRect(x: -330, y: -170 + drift, width: 660, height: 340))
            context.fill(cloud, with: .radialGradient(
                Gradient(colors: [tint.opacity(alpha * 0.24), tint.opacity(alpha * 0.09), .clear]),
                center: CGPoint(x: 0, y: drift), startRadius: 40, endRadius: 330))
        case .ascent:
            let shaft = Path(CGRect(x: -105, y: -350, width: 210, height: 700))
            context.fill(shaft, with: .linearGradient(
                Gradient(colors: [.clear, tint.opacity(alpha * 0.20), .clear]),
                startPoint: CGPoint(x: 0, y: 320), endPoint: CGPoint(x: 0, y: -310)))
        case .rush:
            var beam = Path()
            beam.move(to: CGPoint(x: -445, y: 145))
            beam.addLine(to: CGPoint(x: 360, y: -160))
            beam.addLine(to: CGPoint(x: 440, y: -90))
            beam.addLine(to: CGPoint(x: -375, y: 225))
            beam.closeSubpath()
            context.fill(beam, with: .linearGradient(
                Gradient(colors: [.clear, tint.opacity(alpha * 0.19), .clear]),
                startPoint: CGPoint(x: -420, y: 180), endPoint: CGPoint(x: 430, y: -120)))
        case .fracture:
            let core = Path(ellipseIn: CGRect(x: -175, y: -175, width: 350, height: 350))
            context.fill(core, with: .radialGradient(
                Gradient(colors: [tint.opacity(alpha * 0.17), .clear]),
                center: .zero, startRadius: 0, endRadius: 175))
        case .pulse:
            let core = Path(ellipseIn: CGRect(x: -230, y: -200, width: 460, height: 400))
            context.fill(core, with: .radialGradient(
                Gradient(colors: [tint.opacity(alpha * (0.20 + attack * 0.10)), .clear]),
                center: .zero, startRadius: 0, endRadius: 230))
        case .echo:
            for index in 0..<4 {
                let radius = 105.0 + Double(index) * 59
                let ring = Path(ellipseIn: CGRect(x: -radius + Double(index) * 20, y: -radius * 0.7,
                                                  width: radius * 2, height: radius * 1.4))
                context.stroke(ring, with: .color(tint.opacity(alpha * (0.24 - Double(index) * 0.04))), lineWidth: 6)
            }
        case .ambient:
            break
        }
    }

    private func liquid(_ context: inout GraphicsContext) {
        // Nested non-circular contours resemble a slowly turning reflective surface.
        for ring in 0..<23 {
            let radius = Double(62 + ring * 12)
            var path = Path()
            for step in 0...100 {
                let angle = Double(step) / 100 * .pi * 2
                let ripple = sin(angle * 3 + time * 0.25 + Double(ring) * 0.12) * 15
                    + cos(angle * 5 - time * 0.18) * 7
                let point = CGPoint(x: cos(angle) * (radius + ripple),
                                    y: sin(angle) * (radius + ripple) * 0.69)
                if step == 0 { path.move(to: point) } else { path.addLine(to: point) }
            }
            let highlight = 0.12 + 0.23 * pow((sin(Double(ring) * 0.45 - time * 0.32) + 1) / 2, 3)
            context.stroke(path, with: .linearGradient(Gradient(colors: [tint.opacity(0.03), tint.opacity(highlight), .white.opacity(highlight * 0.65), tint.opacity(0.04)]),
                                                      startPoint: CGPoint(x: -280, y: -180), endPoint: CGPoint(x: 240, y: 200)),
                           lineWidth: ring.isMultiple(of: 4) ? 2 : 0.8)
        }
    }

    private func light(_ context: inout GraphicsContext) {
        for ribbon in 0..<7 {
            let offset = Double(ribbon) * 20
            let sway = sin(time * 0.19 + Double(ribbon) * 0.18) * 45
            var path = Path()
            path.move(to: CGPoint(x: -340 + offset, y: 440))
            path.addCurve(to: CGPoint(x: 220 + offset, y: -440),
                          control1: CGPoint(x: 320 + sway, y: 160),
                          control2: CGPoint(x: -250 + sway + offset, y: -130))
            context.drawLayer { glow in
                glow.addFilter(.blur(radius: 18))
                glow.stroke(path, with: .color(tint.opacity(0.12)), lineWidth: 16)
            }
            context.stroke(path, with: .linearGradient(Gradient(colors: [.clear, tint.opacity(0.35), .white.opacity(0.24), .clear]),
                                                      startPoint: CGPoint(x: -100, y: 330), endPoint: CGPoint(x: 160, y: -330)), lineWidth: 1.4)
        }
    }

    private func particles(_ context: inout GraphicsContext) {
        for index in 0..<100 {
            let depth = Double(index % 7 + 1) / 7
            let seed = Double(index)
            let x = sin(seed * 127.1) * 430 + sin(time * 0.08 + seed) * 18
            let initial = (sin(seed * 311.7) + 1) * 0.5
            let travel = initial + time * (0.006 + depth * 0.006)
            let y = (travel - floor(travel)) * 900 - 450
            let fade = max(0, 1 - pow(abs(y) / 450, 6))
            let alpha = (0.12 + depth * 0.42) * fade
            let radius = 0.8 + depth * depth * 3
            let rect = CGRect(x: x, y: y, width: radius * 2, height: radius * 2)
            if index.isMultiple(of: 9) {
                context.drawLayer { glow in
                    glow.addFilter(.blur(radius: 8))
                    glow.fill(Path(ellipseIn: rect.insetBy(dx: -4, dy: -4)), with: .color(tint.opacity(alpha * 0.45)))
                }
            }
            context.fill(Path(ellipseIn: rect), with: .color(tint.opacity(alpha)))
        }
    }
}
