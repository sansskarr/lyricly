import AppKit
import SwiftUI
import AVFoundation
import ImageIO
import UniformTypeIdentifiers

@main struct RenderLetterScene {
    @MainActor static func main() async throws {
        let directory = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let fast = CommandLine.arguments.contains("--fast")
        let duration = fast ? LetterScene.fastCues.last!.end : 15.0
        func render(_ time: Double, width: CGFloat = 1200, height: CGFloat = 675, still: Bool = false) throws -> CGImage {
            let view = LetterScene(time: time, still: still, monochrome: CommandLine.arguments.contains("--mono"), fast: fast).frame(width: width, height: height)
            guard let image = ImageRenderer(content: view).cgImage else { throw NSError(domain: "Render", code: 1) }
            return image
        }
        func png(_ image: CGImage, _ name: String) throws {
            let data = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])!
            try data.write(to: directory.appendingPathComponent(name + ".png"))
        }
        let fixtures: [(String, Double)] = fast ? [("short-city", 0.8), ("short-door", 1.9), ("short-waves", 3.0), ("dense-city", 5.1), ("dense-waves", 9.0)] : [("city", 3.9), ("door", 8.9), ("waves", 13.9), ("arrival", 0.1),
                             ("handoff", 5.1), ("ending", 14.9)]
        for (name, time) in fixtures {
            try png(render(time), name)
        }
        try png(render(fast ? 5.1 : 2.2, width: 600, height: 338), "compact")
        try png(render(fast ? 5.1 : 2.2, width: 600, height: 760), "narrow")
        try png(render(7.5, still: true), "reduced-motion")
        if CommandLine.arguments.contains("--stills") { return }
        let output = directory.appendingPathComponent("letter-scenes.mp4")
        if FileManager.default.fileExists(atPath: output.path) {
            try FileManager.default.removeItem(at: output)
        }
        let writer = try AVAssetWriter(outputURL: output, fileType: .mp4)
        let width = 1200, height = 676, fps: Int32 = 60
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: width, AVVideoHeightKey: height,
            AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: 5_000_000]
        ])
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input,
            sourcePixelBufferAttributes: [
                kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32ARGB,
                kCVPixelBufferWidthKey as String: width,
                kCVPixelBufferHeightKey as String: height,
                kCVPixelBufferCGImageCompatibilityKey as String: true,
                kCVPixelBufferCGBitmapContextCompatibilityKey as String: true
            ])
        writer.add(input)
        guard writer.startWriting() else { throw writer.error! }
        writer.startSession(atSourceTime: .zero)
        for frame in 0..<Int((duration * Double(fps)).rounded()) {
            while !input.isReadyForMoreMediaData {
                if writer.status == .failed { throw writer.error! }
                try await Task.sleep(for: .milliseconds(5))
            }
            try autoreleasepool {
                let image = try render(Double(frame) / Double(fps), width: CGFloat(width), height: CGFloat(height))
                var buffer: CVPixelBuffer?
                guard let pool = adaptor.pixelBufferPool,
                      CVPixelBufferPoolCreatePixelBuffer(nil, pool, &buffer) == kCVReturnSuccess,
                      let buffer else { throw NSError(domain: "Buffer", code: 1) }
                CVPixelBufferLockBaseAddress(buffer, [])
                defer { CVPixelBufferUnlockBaseAddress(buffer, []) }
                let context = CGContext(data: CVPixelBufferGetBaseAddress(buffer), width: width, height: height,
                    bitsPerComponent: 8, bytesPerRow: CVPixelBufferGetBytesPerRow(buffer),
                    space: CGColorSpaceCreateDeviceRGB(),
                    bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue)!
                context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
                guard adaptor.append(buffer, withPresentationTime: CMTime(value: Int64(frame), timescale: fps))
                else { throw writer.error ?? NSError(domain: "Append", code: 1) }
            }
            if frame % 180 == 0 { print("Rendered \(frame) frames") }
        }
        input.markAsFinished()
        await writer.finishWriting()
        guard writer.status == .completed else { throw writer.error! }
        print("Exported study: \(output.path)")
    }
}
