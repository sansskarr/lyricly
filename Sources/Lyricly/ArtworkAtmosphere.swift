import SwiftUI
import AppKit

/// Local artwork is read once and kept; remote artwork goes through AsyncImage.
@MainActor enum LocalArtwork {
    private static var cache: [URL: NSImage] = [:]
    static func image(_ url: URL) -> NSImage? {
        if let hit = cache[url] { return hit }
        guard let image = NSImage(contentsOf: url) else { return nil }
        if cache.count > 8 { cache.removeAll() }
        cache[url] = image
        return image
    }
}

/// The cover used when a track has none (the built-in demo). A real composition with real colour,
/// so the room behaves exactly as it will with a listener's own albums.
struct DemoCover: View {
    var body: some View {
        Canvas { context, size in
            let w = size.width, h = size.height
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(
                Gradient(colors: [Color(red: 0.10, green: 0.07, blue: 0.36), Color(red: 0.55, green: 0.12, blue: 0.48),
                                  Color(red: 0.98, green: 0.36, blue: 0.34)]),
                startPoint: .zero, endPoint: CGPoint(x: w, y: h)))
            context.fill(Path(ellipseIn: CGRect(x: w * 0.38, y: h * 0.30, width: w * 0.74, height: w * 0.74)),
                         with: .color(Color(red: 1.0, green: 0.62, blue: 0.22)))
            context.fill(Path(ellipseIn: CGRect(x: -w * 0.22, y: h * 0.48, width: w * 0.70, height: w * 0.70)),
                         with: .color(Color(red: 0.10, green: 0.62, blue: 0.80)))
            context.fill(Path(ellipseIn: CGRect(x: w * 0.10, y: -h * 0.20, width: w * 0.46, height: w * 0.46)),
                         with: .color(Color(red: 0.93, green: 0.25, blue: 0.56)))
            context.fill(Path(ellipseIn: CGRect(x: w * 0.60, y: h * 0.04, width: w * 0.22, height: w * 0.22)),
                         with: .color(Color(red: 1.0, green: 0.90, blue: 0.55)))
        }
    }
}

/// The song's cover as a room: several soft, slowly turning copies of the artwork, the way a
/// lyric view on the Mac fills the screen with an album's own colours.
/// Everything is composed and blurred at thumbnail size, then enlarged, so a full-screen
/// display costs no more than a small one.
struct LivingArtwork: View {
    let url: URL?
    /// Seconds, already scaled by the listener's motion setting. Zero holds still.
    let phase: Double
    var saturation: Double = 1

    var body: some View {
        GeometryReader { geometry in
            let base: CGFloat = 220
            let aspect = max(0.3, min(3, geometry.size.height / max(1, geometry.size.width)))
            Canvas { context, size in
                guard let cover = context.resolveSymbol(id: 0) else { return }
                context.addFilter(.saturation(1.9 * saturation))
                context.addFilter(.blur(radius: 21))
                context.drawLayer { layer in
                    // The whole cover fills the room, past the edges so the blur never fades to black.
                    let reach = max(size.width, size.height) * 1.5
                    layer.draw(cover, in: CGRect(x: size.width / 2 - reach / 2, y: size.height / 2 - reach / 2, width: reach, height: reach))
                    // Three more copies drift and turn at their own pace, so the colours never sit still.
                    for copy in 0..<3 {
                        let direction: Double = copy.isMultiple(of: 2) ? 1 : -1
                        let side = size.width * (0.95 - Double(copy) * 0.12)
                        var turning = layer
                        turning.opacity = 0.80
                        turning.translateBy(
                            x: size.width / 2 + cos(phase * 0.07 * Double(copy + 1) + Double(copy) * 2.1) * size.width * 0.34,
                            y: size.height / 2 + sin(phase * 0.05 * Double(copy + 2) + Double(copy) * 1.3) * size.height * 0.36)
                        turning.rotate(by: .degrees(phase * (2.4 + Double(copy) * 0.9) * direction + Double(copy) * 115))
                        turning.clip(to: Path(ellipseIn: CGRect(x: -side / 2, y: -side / 2, width: side, height: side)))
                        turning.draw(cover, in: CGRect(x: -side / 2, y: -side / 2, width: side, height: side))
                    }
                }
            } symbols: {
                cover.frame(width: 180, height: 180).clipped().tag(0)
            }
            .frame(width: base, height: base * aspect)
            .scaleEffect(geometry.size.width / base, anchor: .topLeading)
            .frame(width: geometry.size.width, height: geometry.size.height, alignment: .topLeading)
        }
        .clipped()
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }

    @ViewBuilder private var cover: some View {
        if let url, url.isFileURL, let image = LocalArtwork.image(url) {
            Image(nsImage: image).resizable().scaledToFill()
        } else if let url, !url.isFileURL {
            AsyncImage(url: url) { $0.resizable().scaledToFill() } placeholder: { Color(white: 0.10) }
        } else {
            DemoCover()
        }
    }
}
