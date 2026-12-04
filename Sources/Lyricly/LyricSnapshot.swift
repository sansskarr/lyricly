import Foundation
import AppKit

struct LyricSnapshot: Codable, Equatable {
    let title: String
    let artist: String
    let previousLine: String
    let currentLine: String
    let nextLine: String
    let activeWordIndex: Int
    let activeWordPosition: Double?
    let scene: String?
    let palette: String?
    let typography: String?
    let density: String?
    let atmosphere: String?
    let isPlaying: Bool
    let isAmbient: Bool
    let playbackPosition: Double?
    let duration: Double?
    let album: String?
    let artworkURL: URL?
    var generatedAt: Date? = nil
    var visualFamily: String? = nil
    var playbackID: String? = nil
    var visualTags: String? = nil
    // Wire name retained for compatibility; populated only for the opening countdown.
    var nextLyricTimestamp: Double? = nil
    var wordBoundaries: [Double]? = nil
    var studioSettings: StudioSettings? = nil
    var afterglowLines: [AfterglowLine]? = nil
    var holdsFinalLyric: Bool? = nil
    var supportsWordTiming: Bool? = nil

    /// Use the same absolute word boundaries in every rendering surface.
    func wordPosition(at time: Double) -> Double? {
        guard time.isFinite else { return nil }
        if holdsFinalLyric == true { return max(0, Double(currentLine.split(whereSeparator: \.isWhitespace).count)-0.001) }
        guard let boundaries = wordBoundaries, boundaries.count > 1,
              boundaries.count == currentLine.split(whereSeparator: \.isWhitespace).count + 1,
              zip(boundaries, boundaries.dropFirst()).allSatisfy({ $0.isFinite && $1.isFinite && $1 > $0 }) else { return nil }
        if time <= boundaries[0] { return 0 }
        let count = boundaries.count - 1
        guard time < boundaries[count] else { return Double(count) - 0.001 }
        let index = (0..<count).first { time < boundaries[$0 + 1] } ?? count - 1
        return Double(index) + (time - boundaries[index]) / (boundaries[index + 1] - boundaries[index])
    }

    func isFresh(at now: Date = Date()) -> Bool {
        guard let generatedAt else { return false }
        let age = now.timeIntervalSince(generatedAt)
        return age >= -2 && age <= 5
    }

    static func freshest(in snapshots: [Self], at now: Date = Date()) -> Self? {
        snapshots.filter { $0.isFresh(at: now) }
            .max { ($0.generatedAt ?? .distantPast) < ($1.generatedAt ?? .distantPast) }
    }
}

/// Where the app leaves things for the screen saver. The screen saver runs in another process with its
/// own idea of the home folder, so the place has to be the same absolute path for both; and it is one
/// folder for each user of the Mac, because a folder the first user made is closed to the second.
enum HandOff {
    static var folder: URL { URL(fileURLWithPath: "/Users/Shared/Lyricly-\(getuid())", isDirectory: true) }
}

@MainActor
enum LyricSnapshotStore {
    private static let preferenceDomain = "xyz.lyricly.app"
    private static let preferenceKey = "screenSaverSnapshot"
    private static let pasteboard = NSPasteboard(name: NSPasteboard.Name("xyz.lyricly.now-playing"))
    private static let pasteboardType = NSPasteboard.PasteboardType("xyz.lyricly.snapshot")
    private static var lastLiveFileWrite = Date.distantPast
    private static var lastDurableWrite = Date.distantPast
    private static var lastDurableContent = ""
    /// A public, machine-local hand-off location.  A screen saver runs in a
    /// different process from the app (and can run while the session is locked),
    /// so Application Support is not a dependable shared location.
    private static var sharedFileURL: URL { HandOff.folder.appendingPathComponent("now-playing.json") }

    /// Where builds before the folder was made per user left the hand-off. Still read, never written.
    private static var earlierSharedFileURL: URL { URL(fileURLWithPath: "/Users/Shared/Lyricly/now-playing.json") }

    private static var legacyFileURL: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("Lyricly", isDirectory: true).appendingPathComponent("now-playing.json")
    }

    /// Disk and preference writes happen here, in order, never on the main thread: at the old rate they
    /// cost the window more time than drawing some of the styles did.
    private static let disk = DispatchQueue(label: "xyz.lyricly.snapshot-disk", qos: .utility)
    nonisolated(unsafe) private static var preparedDirectories: Set<String> = []

    /// The full hand-off: the live lane plus the durable copies a freshly started screen saver reads.
    static func write(_ snapshot: LyricSnapshot) {
        guard let data = try? JSONEncoder().encode(snapshot) else { return }
        pasteboard.clearContents()
        pasteboard.setData(data, forType: pasteboardType)
        // The durable copies are for a screen saver that starts later or cannot read the pasteboard. They
        // go stale after five seconds, so they are rewritten when what is on screen changes and otherwise
        // every two and a half seconds. Writing them at every tick rewrote the whole preferences file and
        // cost a tenth of everything Lyricly did.
        let now = Date()
        let content = [snapshot.playbackID ?? "", snapshot.title, snapshot.currentLine, snapshot.scene ?? "", snapshot.palette ?? "",
                       snapshot.typography ?? "", snapshot.atmosphere ?? "", snapshot.visualTags ?? "", snapshot.isPlaying ? "1" : "0",
                       snapshot.studioSettings.map { String(describing: $0) } ?? ""].joined(separator: "\u{1F}")
        guard content != lastDurableContent || now.timeIntervalSince(lastDurableWrite) >= 2.5 else { return }
        lastDurableContent = content
        lastDurableWrite = now
        lastLiveFileWrite = now
        let key = preferenceKey, file = sharedFileURL
        disk.async {
            // The host app owns this preference domain. ScreenSaverEngine can
            // then read that named domain without needing filesystem access.
            UserDefaults.standard.set(data, forKey: key)
            store(data, at: file)
        }
    }

    /// The live lane, for a screen saver that is already running. The file copy is throttled and
    /// supports hosts that cannot read the pasteboard.
    static func writeLive(_ snapshot: LyricSnapshot) {
        guard let data = try? JSONEncoder().encode(snapshot) else { return }
        pasteboard.clearContents()
        pasteboard.setData(data, forType: pasteboardType)
        let now = Date()
        if now.timeIntervalSince(lastLiveFileWrite) >= 0.1 {
            lastLiveFileWrite = now
            let file = sharedFileURL
            disk.async { store(data, at: file) }
        }
    }

    nonisolated private static func store(_ data: Data, at fileURL: URL) {
        let parent = fileURL.deletingLastPathComponent()
        if !preparedDirectories.contains(parent.path) {
            try? FileManager.default.createDirectory(at: parent, withIntermediateDirectories: true)
            try? FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: parent.path)
            preparedDirectories.insert(parent.path)
        }
        try? data.write(to: fileURL, options: .atomic)
        try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: fileURL.path)
    }

    static func read() -> LyricSnapshot? {
        let now = Date()
        if let data = pasteboard.data(forType: pasteboardType),
           let snapshot = try? JSONDecoder().decode(LyricSnapshot.self, from: data), snapshot.isFresh(at: now) {
            return snapshot
        }
        // A stale or inaccessible live lane must not shadow newer fallback
        // data. Select by generation time rather than transport priority.
        var candidates: [LyricSnapshot] = []
        if let data = UserDefaults(suiteName: preferenceDomain)?.data(forKey: preferenceKey),
           let snapshot = try? JSONDecoder().decode(LyricSnapshot.self, from: data) {
            candidates.append(snapshot)
        }
        for fileURL in [sharedFileURL, earlierSharedFileURL, legacyFileURL] {
            guard let data = try? Data(contentsOf: fileURL),
                  let snapshot = try? JSONDecoder().decode(LyricSnapshot.self, from: data) else { continue }
            candidates.append(snapshot)
        }
        return LyricSnapshot.freshest(in: candidates, at: now)
    }
}
