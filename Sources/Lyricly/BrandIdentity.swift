import AppKit
import SwiftUI

/// One approved bitmap identity for the studio and the saver's waiting state.
/// This is deliberately separate from scene palettes and lyric artwork.
@MainActor
enum LyriclyBrand {
    private final class BundleAnchor: NSObject {}

    static let image: NSImage? = {
        #if SWIFT_PACKAGE
        // SwiftPM's generated accessor searches beside the executable bundle.
        // A distributable .app keeps resources in Contents/Resources instead.
        let resourceBundle = Bundle.main.url(forResource: "Lyricly_Lyricly", withExtension: "bundle")
            .flatMap { Bundle(url: $0) } ?? Bundle.module
        #else
        // Screen savers are loaded into a macOS host. Bundle.main is that host,
        // not Lyricly's saver, so resolve resources relative to our own class.
        let resourceBundle = Bundle(for: BundleAnchor.self)
        #endif
        guard let url = resourceBundle.url(forResource: "LyriclyBrand", withExtension: "png") else { return nil }
        return NSImage(contentsOf: url)
    }()
}

struct LyriclyBrandMark: View {
    let size: CGFloat

    var body: some View {
        Group {
            if let image = LyriclyBrand.image {
                Image(nsImage: image)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
            } else {
                // Remain identifiable if an externally copied bundle is damaged.
                Text("L").font(.system(size: size * 0.72, weight: .black, design: .rounded))
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
}

struct LyriclyBrandLockup: View {
    var markSize: CGFloat = 36

    var body: some View {
        HStack(spacing: 10) {
            LyriclyBrandMark(size: markSize)
            Text("lyricly")
                .font(.system(size: 17, weight: .bold, design: .rounded))
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Lyricly")
    }
}
