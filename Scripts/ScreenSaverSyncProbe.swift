import AppKit
import Foundation

/// Read-only cross-process proof against the same handoff reader as the saver.
@main struct ScreenSaverSyncProbe {
    @MainActor static func main() async throws {
        var liveDates = Set<Date>()
        var fileDates = Set<Date>()
        var positions = Set<String>()
        var sawPlaying = false
        var boundaryStates = 0
        var studioStates = 0
        var studioSummary = ""
        var afterglowStates = 0
        let file = URL(fileURLWithPath: "/Users/Shared/Lyricly-\(getuid())/now-playing.json")
        for _ in 0..<120 {
            if let snapshot = LyricSnapshotStore.read() {
                guard snapshot.isFresh() else { throw failure("Stale state reached the saver reader") }
                if CommandLine.arguments.contains("--studio") {
                    guard let settings = snapshot.studioSettings, settings == settings.normalized else {
                        throw failure("Missing or invalid shared studio settings")
                    }
                    studioStates += 1
                    studioSummary = "\(snapshot.palette ?? "album") / \(snapshot.typography ?? "modern") / \(snapshot.atmosphere ?? "soft"); background=\(settings.background.rawValue), composition=\(settings.composition.rawValue), motion=\(settings.motion.rawValue), typeScale=\(settings.textScale)"
                }
                if let date = snapshot.generatedAt { liveDates.insert(date) }
                if CommandLine.arguments.contains("--afterglow") {
                    guard snapshot.scene == "mercury", let lines = snapshot.afterglowLines,
                          !lines.isEmpty, lines.allSatisfy(\.isValid), snapshot.playbackPosition?.isFinite == true else {
                        throw failure("Missing or invalid Afterglow handoff")
                    }
                    afterglowStates += 1
                }
                sawPlaying = sawPlaying || snapshot.isPlaying
                positions.insert("\(snapshot.playbackID ?? "")|\(snapshot.activeWordPosition ?? 0)")
                if !snapshot.isAmbient, !snapshot.currentLine.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    let count = snapshot.currentLine.split(whereSeparator: \.isWhitespace).count
                    guard let boundaries = snapshot.wordBoundaries, boundaries.count == count + 1,
                          zip(boundaries, boundaries.dropFirst()).allSatisfy({ $0.isFinite && $1.isFinite && $1 > $0 }),
                          snapshot.playbackPosition?.isFinite == true else {
                        throw failure("Missing or invalid shared graphics clock")
                    }
                    boundaryStates += 1
                }
            }
            if let data = try? Data(contentsOf: file),
               let snapshot = try? JSONDecoder().decode(LyricSnapshot.self, from: data), snapshot.isFresh(),
               let date = snapshot.generatedAt { fileDates.insert(date) }
            try await Task.sleep(for: .milliseconds(15))
        }
        guard !liveDates.isEmpty else { throw failure("No fresh app state received") }
        print("Observed: \(liveDates.count) live states, \(fileDates.count) file states, \(positions.count) word positions; playing=\(sawPlaying); \(boundaryStates) valid clocks")
        if sawPlaying {
            guard liveDates.count >= 20, positions.count >= 10 else {
                throw failure("Live feed too slow: \(liveDates.count) live states, \(fileDates.count) file states, \(positions.count) positions, \(boundaryStates) valid clocks")
            }
            guard fileDates.count >= 10 else { throw failure("File fallback is not advancing at the intended rate") }
        } else {
            guard positions.count == 1 else { throw failure("Paused word position is drifting") }
        }
        print("PASS: \(liveDates.count) fresh live states, \(fileDates.count) file fallback states, \(positions.count) distinct positions; playing=\(sawPlaying); \(boundaryStates) validated graphics clocks")
        if studioStates > 0 { print("PASS: \(studioStates) shared studio settings: \(studioSummary)") }
        if afterglowStates > 0 { print("PASS: \(afterglowStates) valid Afterglow score windows") }
    }

    static func failure(_ message: String) -> NSError {
        NSError(domain: "ScreenSaverSync", code: 1, userInfo: [NSLocalizedDescriptionKey: message])
    }
}
