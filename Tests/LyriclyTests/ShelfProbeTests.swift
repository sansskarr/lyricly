import AppKit
import SwiftUI
import Foundation
import Testing
@testable import Lyricly

/// `LYRICLY_SHELF_PROBE=<shelf file>` prints what the styles are told for a kept song, moment by moment.
struct ShelfProbeTests {
    @Test func printsTheFramesOfAKeptSong() throws {
        guard let path = ProcessInfo.processInfo.environment["LYRICLY_SHELF_PROBE"] else { return }
        let entry = try JSONDecoder().decode(LyricsShelf.Entry.self, from: Data(contentsOf: URL(fileURLWithPath: path)))
        let lyrics = try #require(entry.lyrics)
        let from = Double(ProcessInfo.processInfo.environment["LYRICLY_SHELF_FROM"] ?? "") ?? 0
        var time = from
        while time < from + 14 {
            let frame = PlaybackPresentation.frame(lines: lyrics.lines, time: time, enhanced: lyrics.precision == .word, title: "T", artist: "A")
            print(String(format: "%6.2f %@ pos %5.2f  %@ | prev=%@ next=%@ | %@", time, frame.kind.rawValue, frame.position,
                         frame.current, String(frame.previous.prefix(18)), String(frame.next.prefix(18)),
                         frame.boundaries.prefix(9).map { String(format: "%.2f", $0) }.joined(separator: " ")))
            time += 0.5
        }
    }

    /// `LYRICLY_RECORDS_PROBE=<saved catalogue answer>` prints how each entry in it is read.
    @Test func printsHowACatalogueAnswerIsRead() throws {
        guard let path = ProcessInfo.processInfo.environment["LYRICLY_RECORDS_PROBE"] else { return }
        struct Entry: Decodable { let id: Int; let duration: Double?; let hasWordSync: Bool?; let syncedLyrics: String?; let lyricsfile: String? }
        for entry in try JSONDecoder().decode([Entry].self, from: Data(contentsOf: URL(fileURLWithPath: path))) {
            guard let lyrics = try? LyricsDocumentDecoder.decode(lyricsfile: entry.lyricsfile, syncedLyrics: entry.syncedLyrics) else { continue }
            let sung = lyrics.lines.filter { !$0.text.isEmpty }
            print(String(format: "record %d  %.0fs  claims-words %@  read-as %@  word-share %.2f  first lines at %@", entry.id, entry.duration ?? 0,
                         entry.hasWordSync == true ? "yes" : "no", lyrics.precision.rawValue, LyricMatch.wordShare(of: lyrics),
                         sung.prefix(4).map { String(format: "%.2f", $0.timestamp) }.joined(separator: " ")))
        }
    }

    /// `LYRICLY_LIVE_SONG="Title|Artist|Album|seconds"` asks the real catalogue and prints the song's first lines as the styles get them.
    @Test func printsALiveSong() async throws {
        guard let parts = ProcessInfo.processInfo.environment["LYRICLY_LIVE_SONG"]?.components(separatedBy: "|"), parts.count == 4,
              let duration = Double(parts[3]) else { return }
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("lyricly-probe-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let provider = SyncedLyricsProvider(shelf: LyricsShelf(folder: folder), localFolder: folder.appendingPathComponent("none"))
        let lyrics = try await provider.fetch(for: SpotifyTrack(title: parts[0], artist: parts[1], album: parts[2], artworkURL: nil,
                                                                position: 0, duration: duration, isPlaying: true))
        print(String(format: "LIVE %@: %@, word share %.2f", parts[0], lyrics.precision.rawValue, LyricMatch.wordShare(of: lyrics)))
        let sung = lyrics.lines.indices.filter { !lyrics.lines[$0].text.isEmpty }
        for index in sung.prefix(8) {
            let times = PlaybackPresentation.sungBoundaries(lines: lyrics.lines, index: index, enhanced: lyrics.precision == .word)
            print(String(format: "LIVE %6.2f-%6.2f  %@  %@", times.first ?? 0, times.last ?? 0, lyrics.lines[index].words.isEmpty ? "paced" : "words",
                         lyrics.lines[index].text), times.map { String(format: "%.2f", $0) }.joined(separator: " "))
        }
    }
}

struct BundleProbeTests {
    @MainActor @Test func printsWhereShadersWouldBeFound() {
        guard ProcessInfo.processInfo.environment["LYRICLY_BUNDLE_PROBE"] != nil else { return }
        let bundle = Bundle(for: LyricPlayer.self)
        print("PROBE bundle", bundle.bundlePath)
        print("PROBE metallib", bundle.url(forResource: "default", withExtension: "metallib")?.path ?? "none")
        print("PROBE main", Bundle.main.bundlePath, Bundle.main.url(forResource: "default", withExtension: "metallib")?.path ?? "none")
        print("PROBE carries", Trip.carries("lensFocus"), Trip.hasShaders)
    }
}

@MainActor struct LockScreenProbeTests {
    /// `LYRICLY_LOCK_PROBE=<folder>` writes the lock screen's card and its animation as pictures.
    @Test func picturesTheLockScreen() throws {
        guard let folder = ProcessInfo.processInfo.environment["LYRICLY_LOCK_PROBE"] else { return }
        let player = LyricPlayer()
        for (name, minimised) in [("card", true), ("animation", false)] {
            UserDefaults.standard.set(minimised, forKey: "stageMinimised")
            let view = LockScreenView(isPreview: false, dismiss: {}).environmentObject(player).frame(width: 1440, height: 900)
            let renderer = ImageRenderer(content: view)
            renderer.scale = 1
            let image = try #require(renderer.cgImage)
            try FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
            try NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: folder).appendingPathComponent("lock-\(name).png"))
        }
        UserDefaults.standard.removeObject(forKey: "stageMinimised")
    }
}
