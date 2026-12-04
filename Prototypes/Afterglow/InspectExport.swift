import AppKit
import AVFoundation

@main struct InspectExport {
    static func main() async throws {
        let url = URL(fileURLWithPath: CommandLine.arguments[1])
        let generator = AVAssetImageGenerator(asset: AVURLAsset(url: url))
        generator.appliesPreferredTrackTransform = true
        generator.requestedTimeToleranceBefore = .zero
        generator.requestedTimeToleranceAfter = .zero
        let context = CGContext(data: nil, width: 1280, height: 1080, bitsPerComponent: 8,
            bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        let times = CommandLine.arguments.contains("--v2") ? [4.78, 5.15, 9.35, 13.75, 18.0, 19.95] : [3.4, 4.55, 6.8, 7.8, 12.7, 15.8]
        for (index, time) in times.enumerated() {
            let (image, _) = try await generator.image(at: CMTime(seconds: time, preferredTimescale: 60))
            context.draw(image, in: CGRect(x: index % 2 * 640, y: (2 - index / 2) * 360, width: 640, height: 360))
        }
        let image = context.makeImage()!
        let data = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])!
        let destination = url.deletingLastPathComponent().appendingPathComponent("encoded-review.png")
        try data.write(to: destination)
        print("Decoded six frames from the actual exported clip: \(destination.path)")
    }
}
