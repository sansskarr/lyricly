import AppKit
import SwiftUI
import Testing
@testable import Lyricly

/// The first-run tour and the screen saver it installs.
@MainActor @Suite(.serialized) struct OnboardingTests {
    @Test func theTourGoesForwardAndBackWithoutAGap() {
        // From the welcome, Continue reaches every step once and then ends.
        var seen: [TourStep] = []
        var step: TourStep? = .welcome
        while let now = step { seen.append(now); step = now.next }
        #expect(seen == TourStep.allCases)
        #expect(TourStep.guided == Array(TourStep.allCases.dropFirst()))
        // Back stops at the first guided step: the welcome is not somewhere to go back to.
        #expect(TourStep.music.previous == nil)
        #expect(TourStep.ready.previous == .beyond)
        // Every step says what it is, and review slugs are distinct.
        #expect(TourStep.allCases.allSatisfy { !$0.title.isEmpty })
        #expect(Set(TourStep.allCases.map(\.slug)).count == TourStep.allCases.count)
    }

    private func saver(_ folder: URL, build: String?) throws -> URL {
        let bundle = folder.appendingPathComponent(ScreenSaverInstaller.fileName)
        try FileManager.default.createDirectory(at: bundle.appendingPathComponent("Contents/MacOS"), withIntermediateDirectories: true)
        if let build {
            let info: NSDictionary = ["CFBundleVersion": build]
            #expect(info.write(to: bundle.appendingPathComponent("Contents/Info.plist"), atomically: true))
        }
        try Data("binary \(build ?? "none")".utf8).write(to: bundle.appendingPathComponent("Contents/MacOS/LyriclyScreenSaver"))
        return bundle
    }

    @Test func theScreenSaverIsInstalledOnlyWhenAskedAndWhole() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("lyricly-saver-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let shipped = try saver(root.appendingPathComponent("app"), build: "200")
        let home = root.appendingPathComponent("home/Library/Screen Savers")
        let installed = home.appendingPathComponent(ScreenSaverInstaller.fileName)

        // Nothing there yet, and nothing put there by looking.
        #expect(ScreenSaverInstaller.state(bundled: shipped, installed: installed) == .missing)
        #expect(!FileManager.default.fileExists(atPath: installed.path))
        // Run from a build with no screen saver inside it: there is nothing to offer.
        #expect(ScreenSaverInstaller.state(bundled: nil, installed: installed) == .unavailable)
        #expect(throws: (any Error).self) { try ScreenSaverInstaller.install(from: nil, to: installed) }

        // Installing makes the folder and puts the whole bundle in it.
        try ScreenSaverInstaller.install(from: shipped, to: installed)
        #expect(ScreenSaverInstaller.state(bundled: shipped, installed: installed) == .current)
        #expect(try String(contentsOf: installed.appendingPathComponent("Contents/MacOS/LyriclyScreenSaver"), encoding: .utf8) == "binary 200")

        // An older one on disk is offered an update, and the update replaces it without leaving anything behind.
        let newer = try saver(root.appendingPathComponent("next"), build: "300")
        #expect(ScreenSaverInstaller.state(bundled: newer, installed: installed) == .outdated)
        try ScreenSaverInstaller.install(from: newer, to: installed)
        #expect(ScreenSaverInstaller.state(bundled: newer, installed: installed) == .current)
        #expect(try String(contentsOf: installed.appendingPathComponent("Contents/MacOS/LyriclyScreenSaver"), encoding: .utf8) == "binary 300")
        #expect(try FileManager.default.contentsOfDirectory(atPath: home.path) == [ScreenSaverInstaller.fileName])
        // A newer one on disk than the app carries is left alone.
        #expect(ScreenSaverInstaller.state(bundled: shipped, installed: installed) == .current)
        // One with no version cannot be trusted to be current.
        let unknown = try saver(root.appendingPathComponent("odd"), build: nil)
        #expect(ScreenSaverInstaller.state(bundled: shipped, installed: unknown) == .missing)
    }

    @Test func aScreenSaverMacOSMayBlockIsToldApart() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("lyricly-quarantine-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let bundle = try saver(root, build: "200")
        #expect(!ScreenSaverInstaller.isQuarantined(bundle))
        // The mark macOS puts on something that was downloaded.
        let mark = Array("0081;00000000;Safari;".utf8)
        #expect(setxattr(bundle.path, "com.apple.quarantine", mark, mark.count, 0, 0) == 0)
        #expect(ScreenSaverInstaller.isQuarantined(bundle))
        // Installing copies the bundle as it is; the mark is neither hidden nor removed.
        let installed = root.appendingPathComponent("home/Screen Savers/\(ScreenSaverInstaller.fileName)")
        try ScreenSaverInstaller.install(from: bundle, to: installed)
        #expect(ScreenSaverInstaller.isQuarantined(installed))
        #expect(!ScreenSaverInstaller.isQuarantined(root.appendingPathComponent("nothing here")))
    }

    @Test func aCoverIsOnlyAskedForTheSongItIsFor() {
        // Titles go into the question as written, quotes and backslashes included.
        #expect(SpotifyPlaybackProvider.quoted("Plain") == "\"Plain\"")
        #expect(SpotifyPlaybackProvider.quoted("Say \"Hi\"") == "\"Say \\\"Hi\\\"\"")
        #expect(SpotifyPlaybackProvider.quoted("AC\\DC") == "\"AC\\\\DC\"")
        let script = SpotifyPlaybackProvider.artworkScript(title: "Say \"Hi\"")
        #expect(script.contains("if name of current track is not \"Say \\\"Hi\\\"\" then return missing value"))
        var error: NSDictionary?
        #expect(NSAppleScript(source: script)?.compileAndReturnError(&error) == true, "\(String(describing: error))")
    }

    /// `LYRICLY_TOUR_PROBE=<folder>` draws the window on every step of the tour, offscreen, for looking at.
    /// `LYRICLY_TOUR_SIZE=WxH` changes the window size.
    @Test func tourProbe() async throws {
        guard let folder = ProcessInfo.processInfo.environment["LYRICLY_TOUR_PROBE"] else { return }
        let directory = URL(fileURLWithPath: folder)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let parts = (ProcessInfo.processInfo.environment["LYRICLY_TOUR_SIZE"] ?? "1320x820").split(separator: "x").compactMap { Double($0) }
        let size = NSSize(width: parts.first ?? 1320, height: parts.last ?? 820)
        let player = LyricPlayer()
        defer { UserDefaults.standard.removeObject(forKey: "tourStep") }
        func capture(_ host: NSView, _ name: String) throws {
            host.layoutSubtreeIfNeeded()
            let bitmap = try #require(host.bitmapImageRepForCachingDisplay(in: host.bounds))
            host.cacheDisplay(in: host.bounds, to: bitmap)
            let data = try #require(bitmap.representation(using: .png, properties: [:]))
            try data.write(to: directory.appendingPathComponent(name))
        }
        let only = ProcessInfo.processInfo.environment["LYRICLY_TOUR_ONLY"]
        // `LYRICLY_TOUR_CARD=1` draws with the Now Playing card chosen instead of the visuals.
        let card = ProcessInfo.processInfo.environment["LYRICLY_TOUR_CARD"] != nil
        UserDefaults.standard.set(card, forKey: "stageMinimised")
        defer { UserDefaults.standard.removeObject(forKey: "stageMinimised") }
        for step in TourStep.allCases where only == nil || only == step.slug {
            UserDefaults.standard.set(step.rawValue, forKey: "tourStep")
            let host = NSHostingView(rootView: StudioWindow().environmentObject(player).frame(width: size.width, height: size.height))
            let window = NSWindow(contentRect: NSRect(origin: .zero, size: size), styleMask: [.borderless], backing: .buffered, defer: false)
            window.contentView = host
            host.layoutSubtreeIfNeeded()
            if step == .welcome {
                // The opening is a montage: one picture from the middle of every shot.
                for shot in MontageShot.reel.indices {
                    try await Task.sleep(for: .seconds(shot == 0 ? MontageShot.length * 0.7 : MontageShot.length))
                    try capture(host, "tour-0-welcome-\(shot + 1)-\(MontageShot.reel[shot].style.rawValue).png")
                }
            } else {
                // Thumbnails are drawn a little after the strip asks for them.
                try await Task.sleep(for: .seconds(step == .styles ? 2.6 : 2.0))
                try capture(host, "tour-\(step.rawValue)-\(step.slug)\(card ? "-card" : "").png")
                // `LYRICLY_TOUR_CLICK=x,y` clicks the window there (points from the bottom left), to prove a
                // control under the tour can be reached, and draws what follows.
                if let click = ProcessInfo.processInfo.environment["LYRICLY_TOUR_CLICK"]?.split(separator: ",").compactMap({ Double($0) }), click.count == 2 {
                    let before = UserDefaults.standard.bool(forKey: "stageMinimised")
                    // A click only reaches a window that is on screen. It is put far off any display for that.
                    window.setFrameOrigin(NSPoint(x: -20_000, y: -20_000))
                    window.orderFrontRegardless()
                    try await Task.sleep(for: .milliseconds(300))
                    for kind in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
                        if let event = NSEvent.mouseEvent(with: kind, location: NSPoint(x: click[0], y: click[1]), modifierFlags: [],
                                                          timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                                                          context: nil, eventNumber: 0, clickCount: 1, pressure: 1) {
                            window.sendEvent(event)
                        }
                        try await Task.sleep(for: .milliseconds(80))
                    }
                    try await Task.sleep(for: .seconds(1.2))
                    print("tour click at \(click): Now Playing card was \(before), is now \(UserDefaults.standard.bool(forKey: "stageMinimised")); tour step was \(step.rawValue), is now \(UserDefaults.standard.integer(forKey: "tourStep"))")
                    try capture(host, "tour-\(step.rawValue)-\(step.slug)\(card ? "-card" : "")-after-click.png")
                }
            }
            window.contentView = nil
        }
    }
}
