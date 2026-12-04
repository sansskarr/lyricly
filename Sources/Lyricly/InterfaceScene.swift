import SwiftUI
import AppKit

/// The lyric told through a phone's own furniture, with a designer's restraint: one thing on a quiet
/// ground, one accent colour, generous space. Each phrase arrives somewhere else: typed into a search
/// bar, sent as a message, run over with a highlighter, dragged over with a selection, switched on word
/// by word, traced by a voice memo, thought by the cover, delivered as a notification.
/// Each word arrives as it is sung.
struct InterfaceScene: View {
    let current: String
    let activeWord: Int
    let wordPosition: Double
    var wordBoundaries: [Double]? = nil
    var playbackTime: Double? = nil
    var artworkURL: URL? = nil
    var trackTitle: String = ""
    var trackArtist: String = ""
    var identity: String = ""
    var palette: StudioPalette = .album
    var settings: StudioSettings = StudioSettings()
    var motionAmount: Double = 1
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @Environment(\.pictureIsOffscreen) private var offscreen
    private var still: Bool { systemReduceMotion || motionAmount == 0 }
    private var clock: SongClock { SongClock(playbackTime: playbackTime, boundaries: wordBoundaries, wordPosition: wordPosition, activeWord: activeWord) }

    private enum Layout: Int {
        case search, bubble, marker, select, memo, thought, banner, toggles
        /// Music without words: someone is typing.
        case typing
        static let phrases: [Layout] = [.search, .bubble, .marker, .toggles, .select, .memo, .thought, .banner]
    }

    private var accent: Color { palette == .album ? Color(red: 0.0, green: 0.48, blue: 1.0) : palette.accent }
    private var highlighters: [Color] {
        palette == .album
            ? [Color(red: 0.06, green: 0.36, blue: 0.95), Color(red: 0.98, green: 0.93, blue: 0.10), Color(red: 0.86, green: 0.12, blue: 0.76)]
            : [palette.accent, StyleKit.turned(palette.accent, by: 60, saturation: 0.9, brightness: 1.2), StyleKit.turned(palette.accent, by: -60, saturation: 0.9, brightness: 1.1)]
    }
    private let ground = Color(red: 0.953, green: 0.957, blue: 0.965)
    private let dark = Color(red: 0.09, green: 0.09, blue: 0.11)

    /// What a frame needs before anything is drawn: the phrase, where it is shown, and the camera's lean.
    private struct Plan {
        var moment: PhraseMoment
        var layout: Layout
        /// The phrase's words as written, and how many characters of each are typed.
        var words: [String] = []
        var typed: [Int] = []
        var tilt = 0.0
        /// 1 as the phrase arrives, 0 once the lens has found it.
        var arriving = 0.0
    }

    private func plan() -> Plan {
        let time = clock
        let moment = PhraseMoment(line: current, identity: identity, clock: time)
        let all = Layout.phrases
        var plan = Plan(moment: moment, layout: CodeLyric.isWaiting(current) ? .typing : all[ReviewAid.layout.map { $0 % all.count } ?? moment.turn(all.count, salt: 41)])
        guard let chunk = moment.chunk else { return plan }
        plan.words = chunk.words.map { moment.written.indices.contains($0) ? moment.written[$0] : "" }
        plan.typed = zip(chunk.words, plan.words).map { index, word in
            let since = time.since(index)
            guard since >= 0 else { return 0 }
            var span = 0.45
            if let bounds = wordBoundaries, bounds.indices.contains(index + 1), bounds[index + 1] > bounds[index] { span = bounds[index + 1] - bounds[index] }
            let each = max(0.014, min(0.07, span * 0.75 / Double(max(1, word.count))))
            return min(word.count, 1 + Int(since / each))
        }
        // A slight lean, each phrase its own way: enough to feel filmed, not enough to look crooked.
        plan.tilt = still ? 0 : (CollageLyric.hash(moment.key, 42) - 0.5) * 0.06
        plan.arriving = still ? 0 : 1 - StyleKit.ease(moment.age / 0.22)
        return plan
    }

    /// Where the cover sits in the places that show it.
    private func photo(_ plan: Plan, in size: CGSize) -> (rect: CGRect, radius: CGFloat, turn: Double, lifted: Bool)? {
        let W = size.width, H = size.height
        switch plan.layout {
        case .marker: return (CGRect(x: W * 0.50, y: H * 0.14, width: H * 0.72, height: H * 0.72), H * 0.032, 0.07, true)
        case .thought: return (CGRect(x: W / 2 - H * 0.15, y: H * 0.56, width: H * 0.30, height: H * 0.30), H * 0.15, 0, true)
        default: return nil
        }
    }

    var body: some View {
        GeometryReader { geometry in
            let size = geometry.size
            let plan = plan()
            let picture = ZStack {
                Canvas { context, size in
                    guard size.width > 40, size.height > 40 else { return }
                    backdrop(context, size: size, plan: plan)
                }
                if let photo = photo(plan, in: size) {
                    TripCover(url: artworkURL)
                        .frame(width: photo.rect.width, height: photo.rect.height)
                        .clipShape(RoundedRectangle(cornerRadius: photo.radius, style: .continuous))
                        .shadow(color: .black.opacity(photo.lifted ? 0.18 : 0), radius: size.height * 0.03, y: size.height * 0.012)
                        .rotationEffect(.radians(photo.turn + plan.tilt))
                        .position(x: photo.rect.midX, y: photo.rect.midY)
                }
                Canvas { context, size in
                    guard size.width > 40, size.height > 40 else { return }
                    furniture(context, size: size, plan: plan)
                }
            }
            if Trip.carries("lensFocus"), !offscreen {
                // The lens finds each phrase: a moment out of focus, then sharp.
                picture.drawingGroup()
                    .layerEffect(Trip.library.lensFocus(.float2(size), .float2(size.width / 2, size.height / 2), .float2(1, 1),
                                                        .float(size.height * 0.035 * plan.arriving), .float2(0, 0), .float(size.height * 0.004 * plan.arriving), .float(0.10)),
                                 maxSampleOffset: CGSize(width: size.height * 0.05, height: size.height * 0.05))
            } else {
                picture
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(current)
    }

    private func backdrop(_ c: GraphicsContext, size: CGSize, plan: Plan) {
        c.fill(Path(CGRect(origin: .zero, size: size)), with: .color(ground))
        c.fill(Path(CGRect(origin: .zero, size: size)), with: .radialGradient(
            Gradient(colors: [.white.opacity(0.9), .white.opacity(0)]), center: CGPoint(x: size.width * 0.5, y: size.height * 0.42),
            startRadius: 0, endRadius: size.width * 0.6))
    }

    private func face(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font { .system(size: size, weight: weight) }

    private func furniture(_ c: GraphicsContext, size: CGSize, plan: Plan) {
        let time = clock
        let W = size.width, H = size.height
        let moment = plan.moment
        let key = moment.key
        let t = still ? 0 : time.ambient
        let blink = still || (t / 1.06).truncatingRemainder(dividingBy: 1) < 0.56 || moment.progress(time) < 0.999
        let shown = zip(plan.words, plan.typed).filter { $1 > 0 }.map { String($0.prefix($1)) }
        let text = shown.joined(separator: " ")
        let begun = !shown.isEmpty

        var lean = c
        lean.translateBy(x: W / 2, y: H / 2)
        lean.rotate(by: .radians(plan.tilt))
        lean.scaleBy(x: 1 + 0.05 * plan.arriving, y: 1 + 0.05 * plan.arriving)
        lean.translateBy(x: -W / 2, y: -H / 2)

        func card(_ rect: CGRect, radius: CGFloat, fill: Color, in context: GraphicsContext) {
            context.drawLayer { layer in
                layer.addFilter(.shadow(color: .black.opacity(0.10), radius: H * 0.045, x: 0, y: H * 0.018))
                layer.fill(Path(roundedRect: rect, cornerRadius: radius, style: .continuous), with: .color(fill))
            }
        }
        /// One of the system's own symbols, set as type so it is sharp at any size.
        func symbol(_ name: String, at point: CGPoint, size: CGFloat, colour: Color, in context: GraphicsContext) {
            context.draw(context.resolve(Text(Image(systemName: name)).font(.system(size: size, weight: .semibold)).foregroundColor(colour)), at: point, anchor: .center)
        }
        let go = accent
        let first = moment.chunk?.words.lowerBound ?? 0
        let full = plan.words.joined(separator: " ")
        /// The words sung so far, whole. Where nothing is being typed, a word arrives all at once: a name
        /// on a call or a label in a list does not spell itself out.
        let spoken = zip(plan.words, plan.typed).filter { $1 > 0 }.map(\.0).joined(separator: " ")
        /// The phrase, large, where a layout's own furniture is not what carries it. Set from where the
        /// whole phrase will start, so it does not shift as its words arrive.
        func lyric(_ string: String, y: CGFloat) {
            guard !string.isEmpty else { return }
            let font = face(H * 0.125, .semibold)
            let width = StyleKit.textWidth(full, font: font, in: lean)
            let scale = min(1, W * 0.84 / max(1, width))
            var place = lean
            place.translateBy(x: W / 2, y: y)
            place.scaleBy(x: scale, y: scale)
            place.draw(StyleKit.text(string, font: font, color: dark, in: place), at: CGPoint(x: -width / 2, y: 0), anchor: .leading)
        }

        switch plan.layout {
        case .search:
            // Typed into a search bar: the glass, the phrase, the caret, and the button that clears it.
            let bar = CGRect(x: W * 0.11, y: H * 0.37, width: W * 0.78, height: H * 0.26)
            card(bar, radius: bar.height / 2, fill: .white, in: lean)
            lean.stroke(Path(roundedRect: bar, cornerRadius: bar.height / 2, style: .continuous), with: .color(.black.opacity(0.06)), lineWidth: 1)
            let glass = CGPoint(x: bar.minX + H * 0.125, y: bar.midY - H * 0.006)
            var lens = Path(ellipseIn: CGRect(x: glass.x - H * 0.036, y: glass.y - H * 0.036, width: H * 0.072, height: H * 0.072))
            lens.move(to: CGPoint(x: glass.x + H * 0.027, y: glass.y + H * 0.027)); lens.addLine(to: CGPoint(x: glass.x + H * 0.056, y: glass.y + H * 0.056))
            lean.stroke(lens, with: .color(dark.opacity(0.38)), style: StrokeStyle(lineWidth: H * 0.012, lineCap: .round))
            let font = face(H * 0.118, .regular)
            let width = begun ? StyleKit.textWidth(text, font: font, in: lean) : 0
            let field = CGRect(x: bar.minX + H * 0.215, y: bar.minY, width: bar.width - H * 0.215 - H * 0.16, height: bar.height)
            // A long phrase scrolls left, as a real field does, so the caret stays in view.
            let start = min(field.minX, field.maxX - width - H * 0.03)
            var inside = lean
            inside.clip(to: Path(field))
            if begun { inside.draw(StyleKit.text(text, font: font, color: dark, in: inside), at: CGPoint(x: start, y: bar.midY), anchor: .leading) }
            if blink { inside.fill(Path(CGRect(x: start + width + H * 0.010, y: bar.midY - H * 0.068, width: H * 0.008, height: H * 0.136)), with: .color(accent)) }
            if begun {
                let clear = CGPoint(x: bar.maxX - H * 0.105, y: bar.midY)
                lean.fill(Path(ellipseIn: CGRect(x: clear.x - H * 0.036, y: clear.y - H * 0.036, width: H * 0.072, height: H * 0.072)), with: .color(dark.opacity(0.22)))
                var cross = Path()
                cross.move(to: CGPoint(x: clear.x - H * 0.013, y: clear.y - H * 0.013)); cross.addLine(to: CGPoint(x: clear.x + H * 0.013, y: clear.y + H * 0.013))
                cross.move(to: CGPoint(x: clear.x + H * 0.013, y: clear.y - H * 0.013)); cross.addLine(to: CGPoint(x: clear.x - H * 0.013, y: clear.y + H * 0.013))
                lean.stroke(cross, with: .color(.white), style: StrokeStyle(lineWidth: H * 0.009, lineCap: .round))
            }
        case .bubble:
            // Sent. What was said just before is the grey bubble above it, on the other side of the thread.
            // A bubble hugs its words: a line of text, even padding all round, and a small tail tucked
            // under its corner. The thread is a column down the middle, as it is on a phone.
            let column = CGRect(x: W * 0.15, y: 0, width: W * 0.70, height: H)
            func bubble(_ string: String, size: CGFloat, weight: Font.Weight = .regular) -> (rect: CGSize, font: Font, scale: CGFloat) {
                let font = face(size, weight)
                let width = StyleKit.textWidth(string, font: font, in: lean)
                let box = CGSize(width: width + size * 1.10, height: size * 1.78)
                return (box, font, min(1, column.width / box.width))
            }
            let saidBefore = moment.index > 0
                ? moment.chunks[moment.index - 1].words.map { moment.written.indices.contains($0) ? moment.written[$0] : "" }.joined(separator: " ") : ""
            if !saidBefore.isEmpty {
                let made = bubble(saidBefore, size: H * 0.092)
                var place = lean
                place.translateBy(x: column.minX, y: H * 0.30)
                place.scaleBy(x: made.scale, y: made.scale)
                let box = CGRect(x: 0, y: -made.rect.height / 2, width: made.rect.width, height: made.rect.height)
                let grey = Color(red: 0.89, green: 0.90, blue: 0.92)
                place.fill(Path(roundedRect: box, cornerRadius: box.height * 0.44, style: .continuous), with: .color(grey))
                var tail = Path()
                let t = box.height * 0.20
                tail.move(to: CGPoint(x: box.minX + t * 1.3, y: box.maxY - t * 0.15))
                tail.addQuadCurve(to: CGPoint(x: box.minX - t * 0.85, y: box.maxY + t * 0.10), control: CGPoint(x: box.minX + t * 0.15, y: box.maxY + t * 0.30))
                tail.addQuadCurve(to: CGPoint(x: box.minX + t * 0.10, y: box.maxY - t * 1.7), control: CGPoint(x: box.minX - t * 0.05, y: box.maxY - t * 0.35))
                tail.closeSubpath()
                place.fill(tail, with: .color(grey))
                place.draw(StyleKit.text(saidBefore, font: made.font, color: dark, in: place), at: CGPoint(x: box.midX, y: box.midY), anchor: .center)
            }
            if begun {
                // The bubble is the size of the whole phrase from the first word, so it does not jump about as it fills.
                let made = bubble(plan.words.joined(separator: " "), size: H * 0.135)
                let pop = still ? 1 : StyleKit.ease(moment.age / 0.18)
                var sent = lean
                sent.translateBy(x: column.maxX, y: H * (saidBefore.isEmpty ? 0.50 : 0.61))
                sent.scaleBy(x: made.scale * (0.72 + 0.28 * pop), y: made.scale * (0.72 + 0.28 * pop))
                let box = CGRect(x: -made.rect.width, y: -made.rect.height / 2, width: made.rect.width, height: made.rect.height)
                sent.fill(Path(roundedRect: box, cornerRadius: box.height * 0.44, style: .continuous), with: .color(accent))
                // Drawn on its own: joined to the bubble's outline, the two overlap and cancel into a notch.
                var tail = Path()
                let t = box.height * 0.20
                tail.move(to: CGPoint(x: box.maxX - t * 1.3, y: box.maxY - t * 0.15))
                tail.addQuadCurve(to: CGPoint(x: box.maxX + t * 0.85, y: box.maxY + t * 0.10), control: CGPoint(x: box.maxX - t * 0.15, y: box.maxY + t * 0.30))
                tail.addQuadCurve(to: CGPoint(x: box.maxX - t * 0.10, y: box.maxY - t * 1.7), control: CGPoint(x: box.maxX + t * 0.05, y: box.maxY - t * 0.35))
                tail.closeSubpath()
                sent.fill(tail, with: .color(accent))
                sent.draw(StyleKit.text(text, font: made.font, color: .white, in: sent),
                          at: CGPoint(x: box.minX + H * 0.135 * 0.55, y: box.midY), anchor: .leading)
            }
        case .marker:
            // Run over with a highlighter, a word to a stroke, across the cover.
            let colour = highlighters[Int(CollageLyric.hash(key, 43) * 3) % 3]
            let bright = colour == highlighters[1] && palette == .album
            let italic = Font(NSFont(name: "HelveticaNeue-BoldItalic", size: H * 0.17) ?? NSFont.systemFont(ofSize: H * 0.17, weight: .heavy) as CTFont)
            var slant = c
            slant.translateBy(x: W / 2, y: H / 2)
            slant.rotate(by: .radians(-0.10 + plan.tilt))
            slant.translateBy(x: -W / 2, y: -H / 2)
            let rows = plan.words.count
            for (row, word) in plan.words.enumerated() where plan.typed[row] > 0 {
                let since = time.since((moment.chunk?.words.lowerBound ?? 0) + row)
                let swept = still ? 1 : StyleKit.ease(since / 0.16)
                let width = StyleKit.textWidth(word, font: italic, in: slant)
                let y = H * 0.5 + (CGFloat(row) - CGFloat(rows - 1) / 2) * H * 0.215
                let stroke = CGRect(x: W * 0.07 + CGFloat(row % 2) * W * 0.03, y: y - H * 0.10, width: (width + H * 0.06) * swept, height: H * 0.20)
                slant.fill(Path(stroke), with: .color(colour))
                var inside = slant
                inside.clip(to: Path(stroke))
                inside.draw(StyleKit.text(word, font: italic, color: bright ? dark : .white, in: inside), at: CGPoint(x: stroke.minX + H * 0.03, y: y), anchor: .leading)
            }
        case .select:
            // Dragged over: the selection grows from the first word to the one being sung, and the menu follows it.
            let font = face(H * 0.17, .regular)
            let width = StyleKit.textWidth(full, font: font, in: lean)
            let scale = min(1, W * 0.78 / max(1, width))
            var place = lean
            place.translateBy(x: W / 2, y: H * 0.56)
            place.scaleBy(x: scale, y: scale)
            place.translateBy(x: -width / 2, y: 0)
            let reached = begun ? StyleKit.textWidth(text, font: font, in: lean) : 0
            if begun {
                let band = CGRect(x: -H * 0.012, y: -H * 0.115, width: reached + H * 0.024, height: H * 0.23)
                place.fill(Path(band), with: .color(accent.opacity(0.24)))
                for (x, y, stem) in [(band.minX, band.minY, 1.0), (band.maxX, band.maxY, -1.0)] {
                    place.fill(Path(CGRect(x: x - H * 0.0035, y: min(y, y + CGFloat(stem) * band.height), width: H * 0.007, height: band.height)), with: .color(accent))
                    place.fill(Path(ellipseIn: CGRect(x: x - H * 0.024, y: y - H * 0.024 - CGFloat(stem) * H * 0.014, width: H * 0.048, height: H * 0.048)), with: .color(accent))
                }
                place.draw(StyleKit.text(text, font: font, color: dark, in: place), at: .zero, anchor: .leading)
            }
        case .toggles:
            // A list of settings, one for every word, each switched on as it is sung.
            let count = max(1, plan.words.count)
            let rowH = H * (count == 1 ? 0.25 : (count == 2 ? 0.22 : 0.20))
            let list = CGRect(x: W * 0.14, y: H * 0.5 - CGFloat(count) * rowH / 2 + H * 0.025, width: W * 0.72, height: CGFloat(count) * rowH)
            lean.draw(StyleKit.text("LYRICS", font: face(H * 0.036, .medium), tracking: H * 0.004, color: dark.opacity(0.42), in: lean),
                      at: CGPoint(x: list.minX + H * 0.055, y: list.minY - H * 0.048), anchor: .leading)
            card(list, radius: H * 0.06, fill: .white, in: lean)
            let wordFont = face(H * 0.108, .medium)
            for (row, word) in plan.words.enumerated() {
                let y = list.minY + (CGFloat(row) + 0.5) * rowH
                if row > 0 {
                    lean.fill(Path(CGRect(x: list.minX + H * 0.06, y: y - rowH / 2, width: list.width - H * 0.06, height: 1)), with: .color(.black.opacity(0.09)))
                }
                let since = time.since(first + row)
                let on = since < 0 ? 0 : (still ? 1 : StyleKit.ease(since / 0.22))
                let room = list.width - H * 0.06 - H * 0.30
                if plan.typed[row] > 0 {
                    let natural = StyleKit.textWidth(word, font: wordFont, in: lean)
                    var label = lean
                    label.translateBy(x: list.minX + H * 0.06, y: y)
                    let fit = min(1, room / max(1, natural))
                    label.scaleBy(x: fit, y: fit)
                    label.opacity = min(1, 0.2 + on * 1.4)
                    label.draw(StyleKit.text(word, font: wordFont, color: dark, in: label), at: .zero, anchor: .leading)
                } else {
                    // Not sung yet: the row is there, its name is not.
                    lean.fill(Path(roundedRect: CGRect(x: list.minX + H * 0.06, y: y - H * 0.022, width: min(room, H * 0.34), height: H * 0.044), cornerRadius: H * 0.022),
                              with: .color(.black.opacity(0.07)))
                }
                let track = CGRect(x: list.maxX - H * 0.06 - H * 0.20, y: y - H * 0.06, width: H * 0.20, height: H * 0.12)
                lean.fill(Path(roundedRect: track, cornerRadius: track.height / 2), with: .color(StyleKit.mix(Color(red: 0.86, green: 0.86, blue: 0.88), go, on)))
                let knob = CGPoint(x: track.minX + track.height / 2 + CGFloat(on) * (track.width - track.height), y: track.midY)
                lean.drawLayer { layer in
                    layer.addFilter(.shadow(color: .black.opacity(0.22), radius: H * 0.008, x: 0, y: H * 0.004))
                    layer.fill(Path(ellipseIn: CGRect(x: knob.x - H * 0.051, y: knob.y - H * 0.051, width: H * 0.102, height: H * 0.102)), with: .color(.white))
                }
            }
        case .memo:
            // A voice memo that is really listening: the tape runs right to left past the needle, and every
            // bar on it is as tall as the singing was at that instant. Each word lands as a burst and dies away.
            let now = playbackTime ?? time.ambient
            let band = CGRect(x: W * 0.07, y: H * 0.15, width: W * 0.86, height: H * 0.36)
            let needle = band.minX + band.width * 0.68
            let pace = W * 0.10, tick = 0.065
            let bounds = wordBoundaries ?? []
            let phraseStart = bounds.indices.contains(first) ? bounds[first] : -Double.infinity
            func loudness(_ at: Double, _ bar: Int) -> Double {
                var value = 0.06 + 0.07 * CollageLyric.hash(bar, 46)
                if let begins = bounds.first, at < begins { value += 0.30 * CollageLyric.hash(bar, 49) * abs(sin(Double(bar) * 0.23)) }
                for (word, start) in bounds.dropLast().enumerated() where at >= start {
                    value += exp(-(at - start) * 4.4) * (0.55 + 0.40 * CollageLyric.hash(moment.seed &* 13 &+ word, 47)) * (0.55 + 0.45 * CollageLyric.hash(bar, 48))
                }
                return min(1, value)
            }
            let oldest = Int(((now - Double((needle - band.minX) / pace)) / tick).rounded(.up))
            let newest = Int((now / tick).rounded(.down))
            if oldest <= newest {
                for bar in oldest...newest {
                    let at = Double(bar) * tick
                    let x = needle - CGFloat(now - at) * pace
                    let height = max(H * 0.014, band.height * 1.15 * loudness(at, bar))
                    let fade = min(1, max(0, (x - band.minX) / (band.width * 0.14)))
                    lean.fill(Path(roundedRect: CGRect(x: x - pace * tick * 0.27, y: band.midY - height / 2, width: pace * tick * 0.54, height: height), cornerRadius: pace * tick * 0.27),
                              with: .color((at >= phraseStart ? accent : dark.opacity(0.22)).opacity(fade)))
                }
            }
            lean.fill(Path(roundedRect: CGRect(x: needle - H * 0.003, y: band.minY - H * 0.01, width: H * 0.006, height: band.height + H * 0.02), cornerRadius: H * 0.003), with: .color(dark.opacity(0.85)))
            lyric(spoken, y: H * 0.73)
        case .banner:
            // A notification, dropped in from the top of the screen.
            let dropped = still ? 1 : StyleKit.ease(moment.age / 0.26)
            let width = min(W * 0.84, H * 1.46)
            let banner = CGRect(x: W / 2 - width / 2, y: H * 0.30 - CGFloat(1 - dropped) * H * 0.30, width: width, height: H * 0.38)
            card(banner, radius: H * 0.075, fill: .white, in: lean)
            let icon = CGRect(x: banner.minX + H * 0.055, y: banner.minY + H * 0.055, width: H * 0.13, height: H * 0.13)
            lean.fill(Path(roundedRect: icon, cornerRadius: H * 0.032, style: .continuous), with: .color(accent))
            lean.draw(StyleKit.text("\u{266A}", font: face(H * 0.085, .bold), color: .white, in: lean), at: CGPoint(x: icon.midX, y: icon.midY), anchor: .center)
            lean.draw(StyleKit.text("LYRICLY", font: face(H * 0.040, .semibold), tracking: H * 0.004, color: dark.opacity(0.46), in: lean),
                      at: CGPoint(x: icon.maxX + H * 0.035, y: icon.midY), anchor: .leading)
            lean.draw(StyleKit.text("now", font: face(H * 0.040, .regular), color: dark.opacity(0.40), in: lean),
                      at: CGPoint(x: banner.maxX - H * 0.06, y: icon.midY), anchor: .trailing)
            if begun {
                let font = face(H * 0.115, .semibold)
                let textWidth = StyleKit.textWidth(full, font: font, in: lean)
                var body = lean
                body.translateBy(x: banner.minX + H * 0.06, y: banner.minY + H * 0.265)
                let scale = min(1, (banner.width - H * 0.12) / max(1, textWidth))
                body.scaleBy(x: scale, y: scale)
                body.draw(StyleKit.text(text, font: font, color: dark, in: body), at: .zero, anchor: .leading)
            }
        case .typing:
            // A break in the words: the three dots of someone about to say something, one for each beat of the wait.
            let bubble = CGRect(x: W * 0.5 - H * 0.30, y: H * 0.36, width: H * 0.60, height: H * 0.28)
            card(bubble, radius: bubble.height * 0.46, fill: Color(red: 0.89, green: 0.90, blue: 0.92), in: lean)
            for dot in 0..<3 {
                let since = time.since(dot)
                let lit = since >= 0
                let hop = lit && !still ? sin(min(1, since / 0.45) * .pi) * H * 0.035 : 0
                let radius = H * 0.042
                lean.fill(Path(ellipseIn: CGRect(x: bubble.midX + CGFloat(dot - 1) * H * 0.14 - radius, y: bubble.midY - radius - hop, width: radius * 2, height: radius * 2)),
                          with: .color(lit ? dark.opacity(0.62) : dark.opacity(0.14)))
            }
        case .thought:
            // The cover thinks it. The cloud is the size of the whole thought from its first word.
            let font = face(H * 0.105, .regular)
            let width = min(W * 0.80, StyleKit.textWidth(full, font: font, in: lean))
            let cloud = CGRect(x: W / 2 - (width + H * 0.18) / 2, y: H * 0.13, width: width + H * 0.18, height: H * 0.27)
            card(cloud, radius: cloud.height * 0.46, fill: .white, in: lean)
            for (dx, dy, r) in [(-0.03, 0.315, 0.026), (-0.06, 0.37, 0.014)] {
                lean.fill(Path(ellipseIn: CGRect(x: W / 2 + H * dx - H * r, y: cloud.minY + H * dy - H * r, width: H * r * 2, height: H * r * 2)), with: .color(.white))
            }
            if begun {
                let natural = StyleKit.textWidth(full, font: font, in: lean)
                var inside = lean
                inside.translateBy(x: cloud.midX, y: cloud.midY)
                let scale = min(1, width / max(1, natural))
                inside.scaleBy(x: scale, y: scale)
                inside.draw(StyleKit.text(text, font: font, color: dark.opacity(0.82), in: inside), at: CGPoint(x: -natural / 2, y: 0), anchor: .leading)
            }
        }

        // The song's own clock, as a recorder shows it.
        let seconds = max(0, playbackTime ?? 0)
        let stamp = String(format: "%02d:%02d:%02d", Int(seconds) / 60, Int(seconds) % 60, Int((seconds - seconds.rounded(.down)) * 30))
        let chip = CGRect(x: W / 2 - W * 0.055, y: H * 0.93, width: W * 0.11, height: H * 0.042)
        c.fill(Path(roundedRect: chip, cornerRadius: chip.height / 2), with: .color(accent))
        c.draw(StyleKit.text(stamp, font: .system(size: H * 0.022, weight: .medium, design: .monospaced), color: .white, in: c), at: CGPoint(x: chip.midX, y: chip.midY), anchor: .center)
    }
}
