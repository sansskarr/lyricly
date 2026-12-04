import SwiftUI
import AppKit

/// Compares fixed-scale production with the old sentence-fitting implementation.
/// Source pixels check sizing only; use the native window to inspect the GPU lens.
@main struct RenderFisheyeHighlightQA {
    @MainActor static func main() throws {
        if CommandLine.arguments.count == 1 {
            let app = NSApplication.shared
            app.setActivationPolicy(.regular)
            let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 1280, height: 650),
                styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
            window.title = "Fisheye fixed-scale comparison"
            window.contentView = NSHostingView(rootView: FisheyeComparison())
            window.center(); window.makeKeyAndOrderFront(nil)
            app.activate(ignoringOtherApps: true)
            app.run()
            return
        }
        let directory = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        var count = 0
        for size in [CGSize(width: 360, height: 203), CGSize(width: 960, height: 540), CGSize(width: 1920, height: 1080)] {
            for typography in StudioTypography.allCases {
                for line in ["I DO TOO", "SMOKE SOME, DRINK SOME, POP ONE (OOH-AH)", "MEIN AUR TU", "LET THE ROOM BREATHE"] {
                    let words = line.split(whereSeparator: \.isWhitespace)
                    for focus in [0, words.count / 2, words.count - 1] {
                        let a = ImageRenderer(content: production(line, focus, typography).frame(width: size.width, height: size.height).background(Color.black))
                        let b = ImageRenderer(content: HistoricalFisheye(current: line, activeWord: focus, typography: typography).frame(width: size.width, height: size.height).background(Color.black))
                        a.scale = 1; b.scale = 1
                        guard let ai = a.cgImage, let bi = b.cgImage,
                              let ad = ai.dataProvider?.data, let bd = bi.dataProvider?.data,
                              ai.width == bi.width, ai.height == bi.height else {
                            throw NSError(domain: "FisheyeRenderFailure", code: 1)
                        }
                        let base = min(size.width * 0.086, size.height * 0.18)
                        let oldSize = max(size.height * 0.052, min(base, size.width * 0.68 / max(4, CGFloat(line.count) * 0.48)))
                        let changed = ad as Data != bd as Data
                        guard changed == (oldSize < base) else {
                            throw NSError(domain: "FisheyeUnexpectedSizingChange-\(line)-\(focus)", code: 1)
                        }
                        if size.width == 960, typography == .mono, focus == words.count / 2 {
                            try NSBitmapImageRep(cgImage: ai).representation(using: .png, properties: [:])!
                                .write(to: directory.appendingPathComponent("restored-\(count).png"))
                        }
                        count += 1
                    }
                }
            }
            print("PASS: \(Int(size.width))px short lines preserved; long lines no longer shrink")
        }
        print("\(count) source comparisons verified; GPU lens requires the native comparison window.")
    }
    static func production(_ line: String, _ focus: Int, _ typography: StudioTypography) -> some View {
        LyricEffectCanvas(mode: .fisheye, previous: "I'D RUN AWAY AND HIDE WITH YOU", current: line,
            next: "I TRIED TO WRITE YOUR NAME IN THE RAIN", activeWord: focus,
            wordPosition: Double(focus), phase: 0, typography: typography)
    }
}

private struct FisheyeComparison: View {
    @State private var line = "DIAMONDS ON MY HEAD, DIAMONDS ON MY SHOES (SHOES)"
    @State private var focus: Double = 3
    var body: some View {
        VStack(spacing: 24) {
            HStack {
                Button("Short lyric") { line = "I DO TOO"; focus = 2 }
                Button("Long lyric") { line = "DIAMONDS ON MY HEAD, DIAMONDS ON MY SHOES (SHOES)"; focus = 3 }
                Slider(value: $focus, in: 0...Double(line.split(separator: " ").count - 1), step: 1)
                Text("Word \(Int(focus) + 1)").monospacedDigit()
            }
            HStack(spacing: 24) {
                VStack(spacing: 16) {
                    Text("Previous: shrinks long sentences").font(.headline)
                    HistoricalFisheye(current: line, activeWord: Int(focus), typography: .mono)
                        .aspectRatio(16 / 9, contentMode: .fit).background(Color.black)
                }
                VStack(spacing: 16) {
                    Text("Updated: constant centre scale").font(.headline)
                    RenderFisheyeHighlightQA.production(line, Int(focus), .mono)
                        .aspectRatio(16 / 9, contentMode: .fit).background(Color.black)
                }
            }
            Text("The same fixed lens; long sentences now keep the short-line magnification. No tint or underline.")
                .foregroundStyle(.secondary)
        }.padding(32).frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(nsColor: .windowBackgroundColor)).preferredColorScheme(.dark)
    }
}

// Historical metrics/layout are independent of the production helpers.
private struct HistoricalFisheye: View {
    let current: String
    let activeWord: Int
    let typography: StudioTypography
    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let baseSize = min(size.width * 0.086, size.height * 0.18)
            let currentSize = max(size.height * 0.052, min(baseSize, size.width * 0.68 / max(4, CGFloat(current.count) * 0.48)))
            let words = current.split(whereSeparator: \.isWhitespace).map(String.init)
            VStack(spacing: size.height * 0.025) {
                contextLine("I'D RUN AWAY AND HIDE WITH YOU", size, baseSize)
                HistoricalCenteredLayout(activeIndex: min(max(0, activeWord), max(0, words.count - 1)), spacing: currentSize * 0.18) {
                    ForEach(Array(words.enumerated()), id: \.offset) { index, word in
                        Text(word.uppercased()).foregroundStyle(.white.opacity(index == activeWord ? 0.98 : 0.58))
                    }
                }
                .font(.system(size: currentSize, weight: .black)).fontDesign(typography.fontDesign)
                .fontWidth(typography == .mono ? .standard : .condensed)
                .frame(width: size.width * 0.82, height: size.height * 0.20)
                contextLine("I TRIED TO WRITE YOUR NAME IN THE RAIN", size, baseSize)
            }
            .frame(width: size.width, height: size.height * 0.72).frame(maxHeight: .infinity)
            .drawingGroup(opaque: false, colorMode: .linear)
            .distortionEffect(ShaderLibrary.bundle(Bundle.main).convexTypographySphere(.float2(size.width, size.height), .float(0.48)),
                maxSampleOffset: CGSize(width: size.width * 0.16, height: size.height * 0.16))
            .frame(width: size.width, height: size.height)
        }
    }
    private func contextLine(_ text: String, _ size: CGSize, _ fontSize: CGFloat) -> some View {
        Text(text.uppercased()).font(.system(size: fontSize, weight: .black)).fontDesign(typography.fontDesign)
            .fontWidth(typography == .mono ? .standard : .condensed).tracking(-fontSize * 0.035)
            .foregroundStyle(.white.opacity(0.42)).lineLimit(1).minimumScaleFactor(0.32)
            .frame(width: size.width * 0.72, height: size.height * 0.20)
    }
}

private struct HistoricalCenteredLayout: Layout {
    let activeIndex: Int
    let spacing: CGFloat
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        proposal.replacingUnspecifiedDimensions(by: CGSize(width: 600, height: 100))
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard !subviews.isEmpty else { return }
        let dimensions = subviews.map { $0.dimensions(in: .unspecified) }
        let totalWidth = dimensions.reduce(CGFloat.zero) { $0 + $1.width } + spacing * CGFloat(max(0, subviews.count - 1))
        let focus = min(max(0, activeIndex), subviews.count - 1)
        let widthBeforeFocus = dimensions.prefix(focus).reduce(CGFloat.zero) { $0 + $1.width } + spacing * CGFloat(focus)
        let desiredStart = bounds.midX - (widthBeforeFocus + dimensions[focus].width / 2)
        let start = totalWidth <= bounds.width ? min(bounds.maxX - totalWidth, max(bounds.minX, desiredStart)) : desiredStart
        var cursor = start
        for index in subviews.indices {
            subviews[index].place(at: CGPoint(x: cursor, y: bounds.midY), anchor: .leading,
                proposal: ProposedViewSize(width: dimensions[index].width, height: dimensions[index].height))
            cursor += dimensions[index].width + spacing
        }
    }
}
