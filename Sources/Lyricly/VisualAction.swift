import SwiftUI

/// A lyric can direct the same subject differently. These are performances,
/// never additional catalogue entries. Every transformation has a fixed clock.
enum VisualAction: String, CaseIterable, Codable {
    case rise, descend, arrive, depart, drift, turn, pulse, unfold, fracture, converge, separate, settle

    static func isNegated(tokens: [String], index: Int) -> Bool {
        guard tokens.indices.contains(index) else { return false }
        let preceding = tokens[max(0, index - 2)..<index]
        let following = tokens[(index + 1)..<min(tokens.count, index + 3)]
        return preceding.contains(where: { ["not", "never", "don't", "doesn't", "didn't", "cannot", "can't", "no", "नहीं", "मत"].contains($0) })
            || following.contains("नहीं") || following.contains("मत")
    }

    static func direction(tokens: [String], after index: Int) -> Double {
        guard index >= 0, index < tokens.count else { return 1 }
        for token in tokens.dropFirst(index+1).prefix(5) {
            if ["and","but", "while"].contains(token) { break }
            if token == "left" { return -1 }
            if token == "right" { return 1 }
            if !["to","the","toward","towards","slowly","gently"].contains(token) { break }
        }
        return 1
    }

    static func resolve(tokens: [String], anchor: Int, lower: Int, upper: Int) -> Self? {
        evidence(tokens: tokens, anchor: anchor, lower: lower, upper: upper)?.action
    }

    static func evidence(tokens: [String], anchor: Int, lower: Int, upper: Int) -> (action: Self, index: Int)? {
        let verbs: [Self: Set<String>] = [
            .rise: ["rise", "rises", "rising", "ascend", "lift", "lifted", "उठ", "उठना", "उठती"],
            .descend: ["fall", "falls", "falling", "fell", "sink", "sinking", "गिरना", "गिरती", "गिरते"],
            .arrive: ["arrive", "arrives", "arriving", "enter", "entering", "आना", "आए"],
            .depart: ["leave", "leaving", "depart", "departs", "departing", "जाना", "जाते"],
            .drift: ["drift", "drifts", "drifting", "float", "floating", "बहना", "बहती"],
            .turn: ["turn", "turns", "turning", "spin", "spins", "spinning", "घूमना", "घूमती"],
            .pulse: ["beat", "beats", "beating", "pulsing", "throb", "throbbing", "racing", "धड़कती", "धड़कती"],
            .unfold: ["unfold", "unfolds", "unfolding", "open", "opens", "opening", "खुलना", "खुलती"],
            .fracture: ["break", "breaks", "breaking", "broke", "broken", "shatter", "shatters", "shattered", "टूटना", "टूटा", "टूट"],
            .converge: ["meet", "meets", "meeting", "gather", "gathers", "gathering", "मिलना", "मिलती"],
            .separate: ["separate", "separates", "separating", "scatter", "scatters", "scattering", "बिखरना", "बिखरे"],
            .settle: ["rest", "rests", "resting", "settle", "settles", "settling", "ठहरना", "ठहरी"]
        ]
        let begin = max(0, lower, anchor - 3)
        let end = min(tokens.count, upper, anchor + 4)
        guard begin < end else { return nil }
        let ordered = (begin..<end).sorted { abs($0 - anchor) == abs($1 - anchor) ? $0 < $1 : abs($0 - anchor) < abs($1 - anchor) }
        for index in ordered {
            // A negated verb must not direct an affirmative visual action.
            if isNegated(tokens: tokens, index: index) { continue }
            if let action = Self.allCases.first(where: { verbs[$0]?.contains(tokens[index]) == true }) { return (action, index) }
        }
        return nil
    }
}

extension VisualCueArtwork {
    func drawPerformed(_ motif: VisualMotif, in c: inout GraphicsContext, t: Double) {
        guard let action = cue.action else { draw(motif, in: &c, t: t); return }
        // Leave a safe margin for contextual motion on every existing silhouette.
        c.scaleBy(x: 0.88, y: 0.88)
        let u = KineticPhrase.ease(t)
        switch action {
        case .rise: c.translateBy(x: 0, y: 22 - 40 * u)
        case .descend: c.translateBy(x: 0, y: -22 + 40 * u)
        case .arrive: c.translateBy(x: -30 * (1 - u), y: 0)
        case .depart: c.translateBy(x: 30 * u, y: 0)
        case .drift: c.translateBy(x: 24 * sin(t * .pi - .pi / 2), y: -10 * sin(t * .pi))
        case .turn: c.rotate(by: .degrees(-8 + 16 * u))
        case .pulse:
            let scale = 0.94 + 0.06 * sin(t * .pi * 2) * sin(t * .pi * 2)
            c.scaleBy(x: scale, y: scale)
        case .unfold: c.scaleBy(x: 0.84 + 0.16 * u, y: 0.94 + 0.06 * u)
        case .settle: c.translateBy(x: 0, y: -20 * (1 - u) * (1 - u))
        case .fracture, .converge, .separate:
            let gap = action == .converge ? 18 * (1 - u) : (action == .fracture ? 6 + 16 * u : 22 * u)
            for side in [-1.0, 1.0] {
                var half = c
                half.translateBy(x: side * gap, y: action == .fracture ? side * 9 * u : 0)
                half.clip(to: Path(CGRect(x: side < 0 ? -240 : 0, y: -240, width: 240, height: 480)))
                draw(motif, in: &half, t: t)
            }
            return
        }
        draw(motif, in: &c, t: t)
    }
}
