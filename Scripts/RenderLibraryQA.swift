import SwiftUI
import AppKit

// Developer-only artwork review. Compile with Tools/VisualLibraryBrowser.swift.
// The gallery is excluded from the customer application target.

@main struct RenderLibraryQA {
    @MainActor static func main() throws {
        _ = NSApplication.shared
        NSApp.setActivationPolicy(.prohibited)
        let directory = URL(fileURLWithPath: CommandLine.arguments[1])
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        for (name, width) in [("library-browser", 850.0), ("library-browser-wide", 1060.0)] {
            let view = VisualLibraryBrowser(initiallyExpanded: true)
                .padding(22).frame(width: width)
                .foregroundStyle(Color(red: 0.96, green: 0.95, blue: 0.89))
                .tint(Color(red: 0.10, green: 0.24, blue: 0.94))
                .background(Color(red: 0.047, green: 0.055, blue: 0.082))
                .environment(\.colorScheme, .dark)
            // Native controls and lazy scroll content need an AppKit host;
            // ImageRenderer draws unsupported-control placeholders instead.
            let host = NSHostingView(rootView: view)
            let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: width, height: 560),
                                  styleMask: [.borderless], backing: .buffered, defer: false)
            window.contentView = host
            host.frame = CGRect(x: 0, y: 0, width: width, height: 560)
            host.layoutSubtreeIfNeeded()
            RunLoop.main.run(until: Date().addingTimeInterval(0.25))
            host.layoutSubtreeIfNeeded()
            guard let bitmap = host.bitmapImageRepForCachingDisplay(in: host.bounds) else {
                throw NSError(domain: "LibraryQA", code: 1)
            }
            host.cacheDisplay(in: host.bounds, to: bitmap)
            guard let data = bitmap.representation(using: .png, properties: [:]) else {
                throw NSError(domain: "LibraryQA", code: 2)
            }
            try data.write(to: directory.appendingPathComponent(name + ".png"))
            window.close()
        }
    }
}
