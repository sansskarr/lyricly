import SwiftUI
import AppKit
import AVFoundation

/// A silent motion reel of Visual mode through the shared renderer, on a scripted song clock.
/// Usage: Showreel <output.mp4> [style] [palette]  (the output path must not exist yet)
@main struct RenderShowreel {
    @MainActor static func main() async throws {
        let output = URL(fileURLWithPath: CommandLine.arguments[1])
        let style = CommandLine.arguments.count > 2 ? SceneStyle(rawValue: CommandLine.arguments[2]) ?? .visual : .visual
        let palette = CommandLine.arguments.count > 3 ? StudioPalette(rawValue: CommandLine.arguments[3]) ?? .album : .album
        let lines = ["you make my heart beat", "let the night take us home", "we drive until the morning comes",
                     "turn the music up tonight", "here comes the sun again", "we were born inside a storm",
                     "sailing my boat across the ocean", "keep your heart open"]
        let pace = 0.5, hold = 0.9
        var starts: [Double] = []
        var clock = 0.4
        for line in lines { starts.append(clock); clock += Double(line.split(separator: " ").count) * pace + hold }
        let duration = clock
        let width = 1280, height = 720, fps: Int32 = 30
        func frame(_ time: Double) -> CGImage? {
            let index = starts.lastIndex { $0 <= time } ?? 0
            let words = lines[index].split(separator: " ")
            let local = max(0, time - starts[index])
            let position = min(Double(words.count) - 0.001, local / pace)
            let bounds = (0...words.count).map { starts[index] + Double($0) * pace }
            let view = LyricSceneRenderer(style: style, palette: palette, atmosphere: .soft,
                previous: index > 0 ? lines[index - 1] : "", current: time < starts[0] ? "" : lines[index],
                next: index + 1 < lines.count ? lines[index + 1] : "",
                activeWord: Int(position), wordPosition: position, phase: time, typography: .modern, density: .balanced,
                typeScale: 1, trackTitle: "Showreel", trackArtist: "Lyricly", trackProgress: time / duration,
                trackIsPlaying: true, trackAlbum: "", trackArtworkURL: nil, isLarge: true, backdropPulse: 0.5,
                playbackID: "reel-\(index)", trackPosition: time, wordBoundaries: bounds,
                frameDate: Date(timeIntervalSince1970: 1000 + time))
                .frame(width: CGFloat(width), height: CGFloat(height))
            let renderer = ImageRenderer(content: view)
            renderer.scale = 1
            return renderer.cgImage
        }
        let writer = try AVAssetWriter(outputURL: output, fileType: .mp4)
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: width, AVVideoHeightKey: height,
            AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: 6_000_000]])
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32ARGB,
            kCVPixelBufferWidthKey as String: width, kCVPixelBufferHeightKey as String: height,
            kCVPixelBufferCGImageCompatibilityKey as String: true, kCVPixelBufferCGBitmapContextCompatibilityKey as String: true])
        writer.add(input)
        guard writer.startWriting() else { throw writer.error! }
        writer.startSession(atSourceTime: .zero)
        for number in 0..<Int(duration * Double(fps)) {
            while !input.isReadyForMoreMediaData { try await Task.sleep(for: .milliseconds(5)) }
            try autoreleasepool {
                guard let image = frame(Double(number) / Double(fps)) else { throw NSError(domain: "Reel", code: 1) }
                var buffer: CVPixelBuffer?
                guard let pool = adaptor.pixelBufferPool, CVPixelBufferPoolCreatePixelBuffer(nil, pool, &buffer) == kCVReturnSuccess,
                      let buffer else { throw NSError(domain: "Reel", code: 2) }
                CVPixelBufferLockBaseAddress(buffer, []); defer { CVPixelBufferUnlockBaseAddress(buffer, []) }
                let context = CGContext(data: CVPixelBufferGetBaseAddress(buffer), width: width, height: height, bitsPerComponent: 8,
                    bytesPerRow: CVPixelBufferGetBytesPerRow(buffer), space: CGColorSpaceCreateDeviceRGB(),
                    bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue)!
                context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
                guard adaptor.append(buffer, withPresentationTime: CMTime(value: Int64(number), timescale: fps)) else { throw writer.error! }
            }
        }
        input.markAsFinished()
        await writer.finishWriting()
        print("Exported \(output.path) (\(String(format: "%.1f", duration)) s)")
    }
}
