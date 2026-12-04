import SwiftUI
import AppKit

// Retained for the asset collection; typography does not depend on an asset match.
enum SculptureCue {
    static func asset(for word: String) -> String? {
        switch word.lowercased().trimmingCharacters(in: .punctuationCharacters) {
        case "moon", "moonlight", "night", "midnight", "nights": return "moon"
        case "heart", "hearts", "love", "loved", "loving", "lover": return "heart"
        case "water", "rain", "tears", "tear", "ocean", "river", "sea": return "water"
        default: return nil
        }
    }
    static func opacity(progress: Double, elapsed: Double) -> Double {
        guard progress.isFinite, elapsed.isFinite, elapsed >= 0, elapsed < 1.2,
              progress >= 0, progress < 0.9 else { return 0 }
        let enter = min(1, max(progress / 0.12, elapsed / 0.12))
        let exit = min(1, (0.9 - progress) / 0.22, (1.2 - elapsed) / 0.25)
        let value = max(0, min(enter, exit))
        return value * value * (3 - 2 * value)
    }
}

/// Deterministic phrase boundaries preserve every word and separate sung asides.
enum KineticPhrase {
    static func carriesTransition(from old: String, to new: String) -> Bool {
        guard !old.isEmpty, !new.isEmpty else { return old == new }
        return old.split(separator: "|").dropLast() == new.split(separator: "|").dropLast()
    }
    static func needsNativeShaping(_ text: String) -> Bool {
        text.unicodeScalars.contains { CharacterSet.letters.contains($0) && $0.value > 0x024F }
    }
    static func ranges(_ words: [String]) -> [Range<Int>] {
        var result: [Range<Int>] = []
        var start = 0
        for index in words.indices {
            let connector = ["like", "but", "when", "because"].contains(words[index].lowercased())
            if index > start, words[index].hasPrefix("(") || (index - start >= 3 && connector) {
                result.append(start..<index)
                start = index
            }
            let count = index - start + 1
            let punctuation = words[index].last.map { ",;:!?)]".contains($0) } ?? false
            if count >= 4 || (count >= 2 && punctuation) {
                result.append(start..<(index + 1))
                start = index + 1
            }
        }
        if start < words.count { result.append(start..<words.count) }
        return result
    }

    static func emphasis(_ words: [String]) -> Int {
        let quiet: Set<String> = ["a", "an", "the", "is", "it", "i", "to", "of", "and", "or", "but", "if", "in", "on", "at", "for", "my", "your", "me", "we", "you", "like"]
        return words.indices.reversed().first {
            !quiet.contains(words[$0].lowercased().trimmingCharacters(in: .punctuationCharacters))
        } ?? max(0, words.count - 1)
    }

    /// Compose measured words and their attached artwork as one unit. The
    /// active word never participates, so focus cannot move the layout.
    static func rows(words: [String], widths: [CGFloat], heights: [CGFloat], gap: CGFloat = 22) -> [Range<Int>] {
        guard !words.isEmpty, widths.count == words.count, heights.count == words.count else { return [] }
        let dependent: Set<String> = ["a", "an", "the", "my", "your", "our", "their", "his", "her", "to", "of"]
        let tokens = words.map { $0.lowercased().trimmingCharacters(in: .punctuationCharacters) }
        var candidates: [[Range<Int>]] = [[0..<words.count]]
        if words.count > 1 {
            for a in 1..<words.count {
                candidates.append([0..<a, a..<words.count])
                if a + 1 < words.count {
                    for b in (a + 1)..<words.count {
                        candidates.append([0..<a, a..<b, b..<words.count])
                    }
                }
            }
        }
        func cost(_ rows: [Range<Int>]) -> CGFloat {
            let measures = rows.map { row in row.reduce(CGFloat.zero) { $0 + widths[$1] } + CGFloat(row.count - 1) * gap }
            let tallest = rows.reduce(CGFloat.zero) { total, row in total + (row.map { heights[$0] }.max() ?? 0) } + CGFloat(rows.count - 1) * 24
            let widest = measures.max() ?? 1
            let fit = min(1, 1016 / max(1, widest), 440 / max(1, tallest))
            var score = (1 - fit) * 2400 + widest * 0.1
            score += (widest - (measures.min() ?? widest)) * 0.25
            score += CGFloat(rows.count - 1) * 65
            if rows.count == 1 && words.count >= 4 { score += 320 }
            for row in rows where row.upperBound < words.count {
                if dependent.contains(tokens[row.upperBound - 1]) { score += row.count == 1 ? 650 : 70 }
            }
            return score
        }
        return candidates.map { ($0, cost($0)) }.min { $0.1 < $1.1 }?.0 ?? [0..<words.count]
    }

    static func ease(_ progress: Double) -> Double {
        guard progress.isFinite else { return 0 }
        let p = min(1, max(0, progress))
        return 1 - pow(1 - p, 4)
    }

    /// A damped spring from 0 to 1 with one soft overshoot. Deterministic and bounded.
    static func spring(_ progress: Double) -> Double {
        guard progress.isFinite, progress > 0 else { return 0 }
        guard progress < 1.6 else { return 1 }
        return 1 - exp(-5.2 * progress) * cos(7.4 * progress)
    }

    static func entrance(elapsed: Double, word: Int = 0) -> Double {
        ease((elapsed - 0.08 - Double(max(0, word)) * 0.035) / 0.44)
    }

    static func departure(elapsed: Double) -> Double {
        guard elapsed.isFinite, elapsed >= 0 else { return 0 }
        return pow(max(0, 1 - elapsed / 0.18), 2) * 0.45
    }
}

private struct PhraseFrame: Equatable {
    let identity: String
    let line: String
    let ordinal: Int
    let start: Int
    let words: [String]
    var semanticTags: String = ""

    // A prefetched semantic interpretation may arrive as the line begins.
    // It can change the cue, but must not restart the lyric entrance.
    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.identity == rhs.identity && lhs.line == rhs.line &&
        lhs.ordinal == rhs.ordinal && lhs.start == rhs.start && lhs.words == rhs.words
    }
}

enum MoonMoment {
    static func opacity(progress: Double, elapsed: Double) -> Double {
        guard progress.isFinite, elapsed.isFinite, progress >= 0, progress < 1,
              elapsed >= 0, elapsed < 3.2 else { return 0 }
        return min(KineticPhrase.ease(progress / 0.18),
                   KineticPhrase.ease((1 - progress) / 0.25),
                   KineticPhrase.ease((3.2 - elapsed) / 0.45))
    }
}

private final class MoonBundleToken: NSObject {}
@MainActor private enum CollectionAssets {
    static let images: [VisualFamily: NSImage] = Dictionary(uniqueKeysWithValues:
        VisualFamily.allCases.compactMap { family in
            guard let url = Bundle(for: MoonBundleToken.self).url(forResource: family.assetName,
                      withExtension: "png", subdirectory: "Visual"),
                  let image = NSImage(contentsOf: url) else { return nil }
            return (family, image)
        })
}

/// A phrase-scoped accent, not a keyword illustration or a looping video.
struct CollectionSculpture: View {
    let family: VisualFamily
    let progress: Double
    let elapsed: Double
    let reducedMotion: Bool

    var body: some View {
        if let image = CollectionAssets.images[family] {
            Image(nsImage: image)
                .resizable().interpolation(.high).scaledToFit()
                .frame(width: 460, height: 460)
                .overlay {
                    LinearGradient(colors: [.black.opacity(0.5), .clear, .black.opacity(0.4)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing)
                        .offset(x: reducedMotion ? 0 : (min(1, max(0, progress)) - 0.5) * 180)
                        .blendMode(.multiply)
                }
                .compositingGroup()
                .blendMode(.screen)
                .rotationEffect(.degrees(reducedMotion ? 0 : -3 + min(3.2, max(0, elapsed)) * 1.8))
                .opacity(MoonMoment.opacity(progress: progress, elapsed: elapsed) * 0.88)
                .offset(y: reducedMotion ? 0 : 12 * (1 - KineticPhrase.ease(elapsed / 0.6)))
                .position(x: 930, y: 338)
                .accessibilityHidden(true)
        }
    }
}
@MainActor private enum MoonAsset {
    static let image: NSImage? = Bundle(for: MoonBundleToken.self)
        .url(forResource: "moon", withExtension: "png", subdirectory: "Visual")
        .flatMap { NSImage(contentsOf: $0) }
}

struct MoonSculpture: View {
    let progress: Double
    let elapsed: Double
    let reducedMotion: Bool
    var body: some View {
        if let image = MoonAsset.image {
            Image(nsImage: image)
                .resizable().interpolation(.high).scaledToFit()
                .frame(width: 580, height: 580)
                // Modulate the photograph itself, rather than drawing a bright rectangle.
                .overlay {
                    LinearGradient(stops: [.init(color: .black.opacity(0.55), location: 0),
                                           .init(color: .clear, location: 0.48),
                                           .init(color: .black.opacity(0.55), location: 1)],
                                   startPoint: .leading, endPoint: .trailing)
                        .offset(x: reducedMotion ? 0 : (min(1, max(0, progress)) - 0.5) * 380)
                        .blendMode(.multiply)
                }
                .compositingGroup()
                .blendMode(.screen)
                .opacity(MoonMoment.opacity(progress: progress, elapsed: elapsed))
                .offset(y: reducedMotion ? 0 : 18 * (1 - KineticPhrase.ease(progress / 0.25)))
                .position(x: 925, y: 330)
                .accessibilityHidden(true)
        }
    }
}

/// A shared, uniformly fitted stage for dashboard, Live View and screen saver.
struct SculptureScene: View {
    let previous: String
    let current: String
    let next: String
    let activeWord: Int
    let wordPosition: Double
    let playing: Bool
    let typography: StudioTypography
    let density: StudioDensity
    var presentationKey: String = ""
    var visualFamily: VisualFamily = .liquid
    var semanticTags: String = ""
    var wordBoundaries: [Double]? = nil
    var playbackTime: Double? = nil
    var frameDate: Date = Date()
    var palette: StudioPalette = .album
    var settings: StudioSettings = StudioSettings()
    var motionAmount: Double = 1
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @Environment(\.colorSchemeContrast) private var contrast
    private var reduceMotion: Bool { systemReduceMotion || motionAmount == 0 }
    @State private var transitionStarted = Date.distantPast
    @State private var outgoing: PhraseFrame?
    @State private var pausedAt: Date?
    @State private var frozenTags: String?

    private var phrase: PhraseFrame {
        let words = current.split(whereSeparator: \.isWhitespace).map(String.init)
        if settings.composition == .reading || KineticPhrase.needsNativeShaping(current) {
            return PhraseFrame(identity: presentationKey, line: current, ordinal: 0, start: 0,
                               words: words, semanticTags: frozenTags ?? semanticTags)
        }
        if words.count <= 8, !words.contains(where: { $0.hasPrefix("(") }) {
            return PhraseFrame(identity: presentationKey, line: current, ordinal: 0, start: 0, words: words,
                               semanticTags: frozenTags ?? semanticTags)
        }
        let ranges = KineticPhrase.ranges(words)
        let focus = min(max(0, activeWord), max(0, words.count - 1))
        let ordinal = ranges.firstIndex { $0.contains(focus) } ?? 0
        let range = ranges.isEmpty ? 0..<0 : ranges[ordinal]
        return PhraseFrame(identity: presentationKey, line: current, ordinal: ordinal, start: range.lowerBound, words: Array(words[range]),
                           semanticTags: frozenTags ?? semanticTags)
    }

    var body: some View {
        GeometryReader { geometry in
            let scale = min(geometry.size.width / 1200, geometry.size.height / 675)
            let elapsed = (pausedAt ?? frameDate).timeIntervalSince(transitionStarted)
            ZStack {
                Canvas { context, _ in
                    if density == .compact, composedPick(phrase) == nil {
                        for (line, y) in [(previous, 118.0), (next, 568.0)] where !line.isEmpty {
                            let text = Text(settings.letterCase.apply(line))
                                .font(typography.font(size: max(22,10/max(scale,0.1)), weight: .medium))
                                .foregroundStyle(palette.lyricInk.opacity(contrast == .increased ? 0.9 : 0.75))
                            context.draw(context.resolve(text), in: CGRect(x: 96, y: y, width: 1008, height: 48))
                        }
                    }
                    if let outgoing, elapsed < 0.18, !reduceMotion {
                        draw(outgoing, in: context, elapsed: elapsed, exiting: true)
                    }
                    draw(phrase, in: context, elapsed: elapsed, exiting: false)
                }
            }
            .frame(width: 1200, height: 675)
            .scaleEffect(scale)
            .position(x: geometry.size.width / 2, y: geometry.size.height / 2)
        }
        .clipped()
        .onChange(of: phrase) { old, new in
            outgoing = KineticPhrase.carriesTransition(from: old.identity, to: new.identity) ? old : nil
            transitionStarted = Date()
            pausedAt = playing ? nil : Date()
            if !playing { transitionStarted = Date().addingTimeInterval(-0.65) }
        }
        .onChange(of: presentationKey) { _, _ in frozenTags = semanticTags }
        .onChange(of: current) { _, _ in frozenTags = semanticTags }
        .onChange(of: semanticTags) { _, value in
            // Prefetched scores are used at line entry. Late inference never
            // rearranges a lyric halfway through its performance.
            if wordPosition < 0.3 { frozenTags = value }
        }
        .onChange(of: playing) { _, value in
            if value {
                if let pause = pausedAt {
                    transitionStarted = transitionStarted.addingTimeInterval(Date().timeIntervalSince(pause))
                }
                pausedAt = nil
            } else { pausedAt = Date() }
        }
        .onAppear {
            frozenTags = semanticTags
            transitionStarted = Date().addingTimeInterval(playing ? 0 : -0.65)
            if !playing { pausedAt = Date() }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(current)
    }

    private func draw(_ frame: PhraseFrame, in context: GraphicsContext, elapsed: Double, exiting: Bool) {
        guard !frame.words.isEmpty else { return }
        let allWords=frame.line.split(whereSeparator:\.isWhitespace).map(String.init)
        let cues=VisualCueScore.cues(words:allWords,range:frame.start..<(frame.start+frame.words.count),semanticTags:frame.semanticTags)
        let marks=cues.compactMap { cue -> (VisualCue,VisualWordArt.Mark)? in
            VisualWordArt.mark(for:cue,words:allWords).map { (cue,$0) }
        }
        let native=KineticPhrase.needsNativeShaping(frame.line)
        // Entrance belongs to the song clock. Reopening a surface or seeking
        // into a phrase must show words already in progress immediately.
        let phraseAge: Double
        let entranceDuration: Double
        if let time=playbackTime, time.isFinite, let bounds=wordBoundaries,
           bounds.indices.contains(frame.start+1), bounds[frame.start].isFinite,
           bounds[frame.start+1] > bounds[frame.start] {
            phraseAge=max(0,time-bounds[frame.start])
            entranceDuration=min(0.18,max(0.04,(bounds[frame.start+1]-bounds[frame.start])*0.4))
        } else { phraseAge=elapsed; entranceDuration=0.18 }
        let entrance=reduceMotion ? 1 : 0.65+0.35*KineticPhrase.ease(phraseAge/entranceDuration)
        let frameOpacity=exiting ? KineticPhrase.departure(elapsed:elapsed) : 1
        // Visual is one complete world: every phrase is an authored scene above its lyric.
        // A clear subject earns its own scene; everything else gets an ambient one that keeps time.
        let chosen=ComposedScene.select(cues:cues,words:allWords)
        drawComposed(chosen?.scene ?? ComposedScene.ambient(for:frame.line),cue:chosen?.cue,frame:frame,allWords:allWords,in:context,
                     phraseAge:phraseAge,entrance:entrance,opacity:frameOpacity,exiting:exiting,fullRun:native || settings.composition == .reading)
        if frameOpacity >= 0 { return }
        if native || settings.composition == .reading {
            // A complete shaped run preserves script clusters and bidi ordering.
            let point=(density == .monumental ? 112.0 : density == .compact ? 78 : 96)*settings.normalized.textScale
            // Text interpolation makes one shaped run, preserving clusters and
            // bidirectional ordering while retaining word-level foreground spans.
            let run=frame.words.enumerated().reduce(Text("")) { result, pair in
                let absolute=frame.start+pair.offset
                let ink=exiting ? palette.lyricInk.opacity(0.8) : wordInk(at:absolute)
                let piece=Text((pair.offset==0 ? "" : " ")+settings.letterCase.apply(pair.element)).foregroundColor(ink)
                return Text("\(result)\(piece)")
            }
            let maximumHeight:CGFloat=marks.isEmpty ? 330 : (density == .compact ? 230 : 300)
            var fittedPoint=point
            var resolved=context.resolve(run.font(typography.font(size:fittedPoint))
                .tracking(native ? 0 : fittedPoint*settings.letterSpacing.em))
            var measured=resolved.measure(in:CGSize(width:1016,height:2000))
            // Reflow at the available width before scaling. Shrinking an already
            // wrapped paragraph produced a narrow column in a mostly empty stage.
            for _ in 0..<8 where measured.height>maximumHeight {
                fittedPoint *= max(0.55,min(0.92,sqrt(maximumHeight/measured.height)*0.94))
                resolved=context.resolve(run.font(typography.font(size:fittedPoint))
                    .tracking(native ? 0 : fittedPoint*settings.letterSpacing.em))
                measured=resolved.measure(in:CGSize(width:1016,height:2000))
            }
            let fit=min(1,1016/max(1,measured.width),maximumHeight/max(1,measured.height))
            let columns=max(1,min(6,marks.count))
            let markRows=(marks.count+columns-1)/columns
            let markGap:CGFloat=20
            let markSide:CGFloat=min(130, max(1,((density == .compact ? 160.0 : 190.0)-CGFloat(max(0,markRows-1))*16)/CGFloat(max(1,markRows))))
            let artHeight=CGFloat(markRows)*markSide+CGFloat(max(0,markRows-1))*16
            let groupHeight=measured.height*fit+(marks.isEmpty ? 0 : 28+artHeight)
            let textY:CGFloat=337-groupHeight/2+measured.height*fit/2
            var textLayer=context;textLayer.opacity=frameOpacity
            textLayer.translateBy(x:600,y:textY)
            textLayer.scaleBy(x:fit,y:fit)
            textLayer.draw(resolved,in:CGRect(x:-measured.width/2,y:-measured.height/2,width:measured.width,height:measured.height))
            // Artwork belongs to the displayed lyric, including its entrance and departure.
            // Keep all selected companions stable throughout full-line/native compositions.
            for (index,pair) in marks.enumerated() {
                let row=index/columns
                let rowCount=min(columns,marks.count-row*columns)
                let width=CGFloat(rowCount)*(markSide+markGap)-markGap
                let center=CGPoint(x:600-width/2+CGFloat(index%columns)*(markSide+markGap)+markSide/2,
                                   y:textY+measured.height*fit/2+28+CGFloat(row)*(markSide+16)+markSide/2)
                var accent=context;accent.opacity=frameOpacity
                drawMark(pair.1,cue:pair.0,words:allWords,in:accent,center:center,side:markSide,exiting:exiting)
            }
            return
        }
        if let pick=ComposedScene.select(cues:cues,words:allWords) {
            drawComposed(pick.scene,cue:pick.cue,frame:frame,allWords:allWords,in:context,
                         phraseAge:phraseAge,entrance:entrance,opacity:frameOpacity,exiting:exiting)
            return
        }
        let hero=marks.first.map { $0.0.anchor-frame.start } ?? KineticPhrase.emphasis(frame.words)
        let large:CGFloat=(density == .monumental ? 144 : density == .compact ? 108 : 128)*settings.normalized.textScale
        let small:CGFloat=74*settings.normalized.textScale
        let sizes=frame.words.indices.map { $0==hero ? large : small }
        let texts=frame.words.indices.map { i in
            Text(settings.letterCase.apply(frame.words[i]))
                .font(typography.font(size:sizes[i],weight:i==hero ? typography.displayWeight : typography.companionWeight))
                .tracking(sizes[i]*settings.letterSpacing.em)
        }
        let widths=texts.map { context.resolve($0).measure(in:CGSize(width:16000,height:500)).width }
        var wordMarks:[Int:(VisualCue,VisualWordArt.Mark)]=[:]
        for pair in marks { wordMarks[pair.0.anchor-frame.start]=pair }
        let markSizes=frame.words.indices.map { wordMarks[$0] == nil ? CGFloat.zero : max(112*settings.normalized.textScale,sizes[$0]*1.18) }
        let occupied=frame.words.indices.map { widths[$0]+(markSizes[$0]>0 ? markSizes[$0]+22 : 0) }
        let gap:CGFloat=22
        func width(_ range:Range<Int>)->CGFloat { range.reduce(CGFloat.zero) { $0+occupied[$1] }+CGFloat(max(0,range.count-1))*gap }
        let rows=KineticPhrase.rows(words:frame.words,widths:occupied,
            heights:frame.words.indices.map { max(sizes[$0]*1.2,markSizes[$0]*1.12) },gap:gap)
        let rowWidths=rows.map(width)
        let heights=rows.map { range in range.map { max(sizes[$0]*1.2,markSizes[$0]*1.12) }.max() ?? small*1.2 }
        let fit=min(1,1016/max(1,rowWidths.max() ?? 1),440/max(1,heights.reduce(0,+)+CGFloat(rows.count-1)*24))
        let totalHeight=(heights.reduce(0,+)+CGFloat(rows.count-1)*24)*fit
        var y=337-totalHeight/2
        for (row,range) in rows.enumerated() {
            var x=(1200-rowWidths[row]*fit)/2
            for index in range {
                let absolute=frame.start+index
                let focused=absolute==activeWord
                let arrive=entrance
                let fraction=wordPosition.isFinite ? min(1,max(0,wordPosition-floor(wordPosition))) : 0
                var layer=context
                layer.opacity=exiting ? KineticPhrase.departure(elapsed:elapsed) : 1
                layer.translateBy(x:x,y:y+heights[row]*fit/2+(reduceMotion ? 0 : 18*(1-arrive)*motionAmount))
                layer.scaleBy(x:fit,y:fit)
                let ink=exiting ? palette.lyricInk.opacity(0.8) : wordInk(at:absolute)
                var resolved=layer.resolve(texts[index])
                resolved.shading = .color(ink)
                var lettering=layer
                if focused && !exiting && settings.wordHighlight == .sweep {
                    // Light lives inside the glyphs; no rule or panel competes with the lyric.
                    // Fixed measured slots keep the phrase still as focus moves through it.
                    let breath=reduceMotion ? 0 : sin(.pi*fraction)*motionAmount
                    lettering.translateBy(x:widths[index]/2,y:-3*breath)
                    lettering.scaleBy(x:1+0.026*breath,y:1+0.026*breath)
                    lettering.translateBy(x:-widths[index]/2,y:0)
                    let travel=reduceMotion ? 0.5 : fraction
                    let centre=widths[index]*(-0.2+1.4*travel)
                    let spread=max(45,widths[index]*0.45)
                    resolved.shading = .linearGradient(Gradient(stops:[
                        .init(color:palette.paper,location:0),
                        .init(color:palette.lyricInk,location:0.42),
                        .init(color:palette.lyricInk,location:0.58),
                        .init(color:palette.paper,location:1)
                    ]),startPoint:CGPoint(x:centre-spread,y:-sizes[index]*0.25),
                       endPoint:CGPoint(x:centre+spread,y:sizes[index]*0.25))
                    if !reduceMotion {
                        var radiance=lettering
                        radiance.opacity *= 0.18*breath
                        radiance.addFilter(.blur(radius:5))
                        var glow=resolved;glow.shading = .color(palette.accent)
                        radiance.draw(glow,at:.zero,anchor:.leading)
                    }
                }
                if focused && !exiting && settings.wordHighlight == .glow {
                    var halo=lettering
                    halo.opacity *= 0.36
                    halo.addFilter(.blur(radius:7))
                    var light=resolved; light.shading = .color(palette.accent)
                    halo.draw(light,at:.zero,anchor:.leading)
                }
                lettering.draw(resolved,at:.zero,anchor:.leading)
                if let (cue,mark)=wordMarks[index] {
                    let side=markSizes[index]
                    drawMark(mark,cue:cue,words:allWords,in:layer,
                             center:CGPoint(x:widths[index]+22+side/2,y:0),side:side,exiting:exiting)
                }
                x += (occupied[index]+gap)*fit
            }
            y += (heights[row]+24)*fit
        }
    }
    private func composedPick(_ frame: PhraseFrame) -> (scene: ComposedScene, cue: VisualCue)? {
        guard settings.composition != .reading, !KineticPhrase.needsNativeShaping(frame.line), !frame.words.isEmpty else { return nil }
        let allWords=frame.line.split(whereSeparator:\.isWhitespace).map(String.init)
        let cues=VisualCueScore.cues(words:allWords,range:frame.start..<(frame.start+frame.words.count),semanticTags:frame.semanticTags)
        return ComposedScene.select(cues:cues,words:allWords)
    }

    /// An authored scene above its lyric. The scene performs the phrase on the
    /// song clock; the lyric keeps fixed slots so focus never moves the layout.
    private func drawComposed(_ scene: ComposedScene, cue: VisualCue?, frame: PhraseFrame, allWords: [String],
                              in context: GraphicsContext, phraseAge: Double, entrance: Double,
                              opacity: Double, exiting: Bool, fullRun: Bool = false) {
        let settled=exiting || reduceMotion
        func since(_ index: Int) -> Double {
            if settled { return 1.6 }
            if let time=playbackTime, time.isFinite, let bounds=wordBoundaries,
               bounds.indices.contains(index), bounds[index].isFinite { return time-bounds[index] }
            return wordPosition.isFinite ? (wordPosition-Double(index))*0.45 : 0
        }
        let shadow=NSColor(palette.shadow)
        let dim=Color(nsColor:shadow.blended(withFraction:0.36,of:NSColor(palette.lyricInk)) ?? shadow)
        let deep=Color(nsColor:shadow.blended(withFraction:0.35,of:.black) ?? shadow)
        let accent=contrast == .increased ? palette.paper : palette.accent
        let tone=NSColor(accent)
        let accentLight=Color(nsColor:tone.blended(withFraction:0.34,of:.white) ?? tone)
        let accentDeep=Color(nsColor:tone.blended(withFraction:0.34,of:shadow.blended(withFraction:0.4,of:.black) ?? shadow) ?? tone)
        let dimDeep=Color(nsColor:shadow.blended(withFraction:0.16,of:NSColor(palette.lyricInk)) ?? shadow)
        let sung=min(max(0,activeWord),max(0,allWords.count-1))
        let stage=ComposedStage(t:settled ? 1.6 : phraseAge,beat:cue.map { since($0.anchor) } ?? since(sung),
            actionBeat:cue?.actionAnchor.map(since),action:cue?.action,broken:cue?.broken ?? false,
            token:cue.map { VisualCueScore.normalize(allWords[$0.anchor]) } ?? "",
            context:Set(frame.words.map(VisualCueScore.normalize)),still:reduceMotion,
            accent:accent,ink:palette.lyricInk,dim:dim,deep:deep,
            accentLight:accentLight,accentDeep:accentDeep,dimDeep:dimDeep,
            alt:StyleKit.turned(accent,by:48),word:sung)
        var art=context
        // Artwork enters with its words: present from the first frame, never popping in late.
        art.opacity=opacity*(settled ? 1 : 0.7+0.3*KineticPhrase.ease(phraseAge/0.26))
        art.translateBy(x:600,y:238)
        if !settled {
            // The scene lands with a damped spring, not a linear fade.
            let spring=KineticPhrase.spring(phraseAge/0.55)
            art.translateBy(x:0,y:22*(1-spring)*motionAmount)
            art.scaleBy(x:0.94+0.06*spring,y:0.94+0.06*spring)
        }
        scene.draw(in:art,stage:stage)

        let point:CGFloat=(density == .monumental ? 82 : density == .compact ? 60 : 72)*settings.normalized.textScale
        if fullRun {
            // One shaped run keeps script clusters and bidirectional order intact.
            let run=frame.words.enumerated().reduce(Text("")) { result, pair in
                let absolute=frame.start+pair.offset
                let ink=exiting ? palette.lyricInk.opacity(0.8) : wordInk(at:absolute)
                let piece=Text((pair.offset==0 ? "" : " ")+settings.letterCase.apply(pair.element)).foregroundColor(ink)
                return Text("\(result)\(piece)")
            }
            var size=point
            var resolved=context.resolve(run.font(typography.font(size:size,weight:typography.displayWeight)))
            var measured=resolved.measure(in:CGSize(width:1016,height:2000))
            for _ in 0..<8 where measured.height>170 {
                size *= 0.9
                resolved=context.resolve(run.font(typography.font(size:size,weight:typography.displayWeight)))
                measured=resolved.measure(in:CGSize(width:1016,height:2000))
            }
            var layer=context
            layer.opacity=opacity
            let lift:CGFloat=reduceMotion ? 0 : 14*(1-entrance)*motionAmount
            layer.draw(resolved,in:CGRect(x:600-measured.width/2,y:548-measured.height/2+lift,width:measured.width,height:measured.height))
            return
        }
        let texts=frame.words.map {
            Text(settings.letterCase.apply($0)).font(typography.font(size:point,weight:typography.displayWeight))
                .tracking(point*(settings.letterSpacing.em-0.018))
        }
        let widths=texts.map { context.resolve($0).measure(in:CGSize(width:16000,height:400)).width }
        let gap=point*0.25
        func width(_ range:Range<Int>)->CGFloat { range.reduce(CGFloat.zero) { $0+widths[$1] }+CGFloat(max(0,range.count-1))*gap }
        var rows=[0..<frame.words.count]
        if width(rows[0]) > 960, frame.words.count > 1 {
            let split=(1..<frame.words.count).min {
                abs(width(0..<$0)-width($0..<frame.words.count)) < abs(width(0..<$1)-width($1..<frame.words.count))
            } ?? 1
            rows=[0..<split,split..<frame.words.count]
        }
        let fit=min(1,1016/max(1,rows.map(width).max() ?? 1))
        let leading=point*1.08*fit
        var y:CGFloat=(rows.count == 1 ? 548 : 512)+(reduceMotion ? 0 : 14*(1-entrance)*motionAmount)
        let fraction=wordPosition.isFinite ? min(1,max(0,wordPosition-floor(wordPosition))) : 0
        for row in rows {
            var x=600-width(row)*fit/2
            for index in row {
                let absolute=frame.start+index
                let focused=absolute == activeWord && !exiting
                let evidence=cue.map { absolute == $0.anchor || (absolute == $0.actionAnchor && scene.performsAction) } ?? false
                var layer=context
                layer.opacity=opacity
                layer.translateBy(x:x,y:y)
                layer.scaleBy(x:fit,y:fit)
                if focused && !reduceMotion && settings.wordHighlight != .none {
                    // The sung word pops and settles around its own centre; slots stay fixed.
                    let pop=(1-KineticPhrase.spring(fraction/0.6))*motionAmount
                    layer.translateBy(x:widths[index]/2,y:-5*pop)
                    layer.scaleBy(x:1+0.07*pop,y:1+0.07*pop)
                    layer.translateBy(x:-widths[index]/2,y:0)
                }
                var resolved=layer.resolve(texts[index])
                let sung=activeWord >= absolute
                resolved.shading = .color(exiting ? palette.lyricInk.opacity(0.8)
                    : (evidence && sung && settings.wordHighlight != .none ? accent : wordInk(at:absolute)))
                if focused, settings.wordHighlight == .sweep, !(evidence && sung) {
                    // A band of light crosses the word as it is sung.
                    let travel=reduceMotion ? 0.5 : fraction
                    let centre=widths[index]*(-0.2+1.4*travel)
                    let spread=max(40,widths[index]*0.45)
                    resolved.shading = .linearGradient(Gradient(stops:[
                        .init(color:palette.paper,location:0),.init(color:.white,location:0.5),.init(color:palette.paper,location:1)
                    ]),startPoint:CGPoint(x:centre-spread,y:0),endPoint:CGPoint(x:centre+spread,y:0))
                }
                if focused, !reduceMotion, settings.wordHighlight == .glow || settings.wordHighlight == .sweep {
                    var halo=layer
                    halo.opacity *= settings.wordHighlight == .glow ? 0.55 : 0.26
                    halo.addFilter(.blur(radius:settings.wordHighlight == .glow ? 11 : 7))
                    var light=resolved; light.shading = .color(accent)
                    halo.draw(light,at:.zero,anchor:.leading)
                }
                layer.draw(resolved,at:.zero,anchor:.leading)
                x += (widths[index]+gap)*fit
            }
            y += leading
        }
    }

    private func wordInk(at index: Int) -> Color {
        guard settings.wordHighlight != .none else { return palette.lyricInk }
        if index == activeWord { return palette.paper }
        return palette.lyricInk.opacity(index < activeWord
            ? (contrast == .increased ? 0.94 : 0.82)
            : (contrast == .increased ? 0.80 : 0.72))
    }

    /// Every composition performs the same evidence-bound action. Timing never
    /// removes the illustration; its neutral pose is visible before the verb.
    private func drawMark(_ mark: VisualWordArt.Mark, cue: VisualCue, words: [String],
                          in context: GraphicsContext, center: CGPoint, side: CGFloat, exiting: Bool) {
        var accent=context
        accent.translateBy(x:center.x,y:center.y)
        let anchor=cue.actionAnchor ?? cue.anchor
        let progress=wordPosition.isFinite ? min(1,max(0,wordPosition-Double(anchor))) : 0
        let u=KineticPhrase.ease(progress)
        let amount=reduceMotion || exiting ? 0 : motionAmount
        let direction=VisualAction.direction(tokens:words.map(VisualCueScore.normalize),after:anchor)
        switch cue.action {
        case .rise: accent.translateBy(x:0,y:-10*u*amount)
        case .descend: accent.translateBy(x:0,y:10*u*amount)
        case .arrive: accent.translateBy(x:-8*sin(.pi*progress)*amount,y:0)
        case .depart: accent.translateBy(x:10*u*direction*amount,y:0)
        case .drift: accent.translateBy(x:8*sin(.pi*progress)*direction*amount,y:0)
        case .turn: accent.rotate(by:.degrees(12*u*direction*amount))
        case .pulse:
            let scale=1+0.07*sin(.pi*progress)*amount
            accent.scaleBy(x:scale,y:scale)
        case .unfold: accent.scaleBy(x:1+0.1*u*amount,y:1+0.03*u*amount)
        case .settle: accent.translateBy(x:0,y:5*u*amount)
        case .converge: accent.scaleBy(x:1-0.08*sin(.pi*progress)*amount,y:1)
        case .fracture, .separate, .none: break
        }
        let focused = !exiting && (activeWord == cue.anchor || (cue.action != nil && activeWord == anchor))
        let color=contrast == .increased ? palette.paper : palette.accent.opacity(focused ? 1 : 0.88)
        let rect=CGRect(x:-side/2,y:-side/2,width:side,height:side)
        if (cue.action == .fracture || cue.action == .separate), amount>0, progress>0 {
            // Two restrained halves retain the subject's silhouette and position.
            for sign:CGFloat in [-1,1] {
                var half=accent
                half.translateBy(x:sign*5*u*amount,y:0)
                half.clip(to:Path(CGRect(x:sign<0 ? -side : 0,y:-side,width:side,height:side*2)))
                VisualWordArt.draw(mark,in:half,rect:rect,color:color,weight:typography.displayWeight)
            }
        } else {
            VisualWordArt.draw(mark,in:accent,rect:rect,color:color,weight:typography.displayWeight)
        }
    }

}
