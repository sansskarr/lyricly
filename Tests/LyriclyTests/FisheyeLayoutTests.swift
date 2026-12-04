import Foundation
import SwiftUI
import Testing
@testable import Lyricly

struct FisheyeLayoutTests {
    @MainActor @Test func surroundingLinesRenderAtEveryDensity() throws {
        // Exercise the real view rather than a visibility helper, so density
        // cannot silently replace either neighbouring lyric with empty text.
        for size in [CGSize(width: 360, height: 203), CGSize(width: 960, height: 540), CGSize(width: 1920, height: 1080)] {
            for density in StudioDensity.allCases {
                for typography in [StudioTypography.modern, .condensed, .mono] {
                    let populated = try renderedBands(size: size, density: density, typography: typography,
                        previous: "THE ROOM IS LISTENING", next: "STAY BESIDE THE MORNING LIGHT")
                    let empty = try renderedBands(size: size, density: density, typography: typography,
                        previous: "", next: "")
                    #expect(populated[0] > 20, "Previous lyric missing at \(density.rawValue), \(typography.rawValue), \(size)")
                    #expect(populated[2] > 20, "Upcoming lyric missing at \(density.rawValue), \(typography.rawValue), \(size)")
                    #expect(empty[0] == 0 && empty[2] == 0)
                    #expect(populated[1] > 20 && empty[1] > 20)
                }
            }
        }
    }

    @MainActor private func renderedBands(size: CGSize, density: StudioDensity, typography: StudioTypography,
                                         previous: String, next: String) throws -> [Int] {
        let view = LyricEffectCanvas(mode: .fisheye, previous: previous,
            current: "KEEP YOUR HEART OPEN", next: next, activeWord: 2, wordPosition: 2, phase: 0,
            typography: typography, density: density, typeScale: density.scale)
            .frame(width: size.width, height: size.height)
        let renderer = ImageRenderer(content: view)
        renderer.scale = 1
        let image = try #require(renderer.cgImage)
        let width = image.width, height = image.height
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        return try pixels.withUnsafeMutableBytes { bytes in
            let context = try #require(CGContext(data: bytes.baseAddress, width: width, height: height,
                bitsPerComponent: 8, bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            var counts = [0, 0, 0]
            for y in 0..<height {
                // Leave gaps between bands; tall context glyphs can extend
                // past their row bounds without changing the active lyric.
                let fraction = Double(y) / Double(height)
                let band: Int
                if fraction < 0.35 { band = 0 }
                else if fraction > 0.65 { band = 2 }
                else if (0.45..<0.55).contains(fraction) { band = 1 }
                else { continue }
                for x in 0..<width where bytes[(y * width + x) * 4 + 3] > 20 {
                    counts[band] += 1
                }
            }
            return counts
        }
    }

    @Test func centreScaleDoesNotShrinkWithSentenceLength() {
        for size in [CGSize(width: 360, height: 203), CGSize(width: 960, height: 540), CGSize(width: 1920, height: 1080)] {
            for scale: CGFloat in [0.67, 0.86, 1, 1.10, 1.40] {
                for text in ["I DO TOO", "SMOKE SOME, DRINK SOME, POP ONE (OOH-AH)", String(repeating: "long lyric ", count: 30), ""] {
                    let base = min(size.width * 0.086, size.height * 0.18) * min(max(scale, 0.86), 1.10)
                    #expect(FisheyeLayoutMetrics.sourceFontSize(size: size, typeScale: scale, text: text) == base)
                }
            }
        }
    }

    @Test func fittingLinesKeepBothEndsInsideTheHistoricalRow() {
        let bounds = CGRect(x: 100, y: 0, width: 760, height: 100)
        let widths: [CGFloat] = [200, 130, 140, 150]
        let spacing: CGFloat = 12
        let total = widths.reduce(0, +) + spacing * CGFloat(widths.count - 1)
        for focus in widths.indices {
            let start = FisheyeLayoutMetrics.rowStart(bounds: bounds, widths: widths, activeIndex: focus, spacing: spacing)
            #expect(start >= bounds.minX)
            #expect(start + total <= bounds.maxX)
        }
        #expect(FisheyeLayoutMetrics.rowStart(bounds: bounds, widths: widths, activeIndex: 0, spacing: spacing) == bounds.maxX - total)
    }

    @Test func oversizedAndInvalidFocusMatchHistoricalPlacement() {
        let bounds = CGRect(x: 0, y: 0, width: 100, height: 100)
        #expect(FisheyeLayoutMetrics.rowStart(bounds: bounds, widths: [], activeIndex: 99, spacing: 10) == 50)
        #expect(FisheyeLayoutMetrics.rowStart(bounds: bounds, widths: [200], activeIndex: -20, spacing: 10) == -50)
        #expect(FisheyeLayoutMetrics.rowStart(bounds: bounds, widths: [200], activeIndex: 20, spacing: 10) == -50)
    }
}
