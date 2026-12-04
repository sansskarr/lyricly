import SwiftUI
import AppKit

/// Reviews the visual engine: what every known word shows, how often real-sounding lines get a visual,
/// and a contact sheet of every symbol in use so each one can be judged by eye.
/// Usage: SymbolAudit <output-directory>
@main struct SymbolAudit {
    /// Original lines written for this audit in the vocabulary lyrics actually use. Not quoted from any song.
    static let corpus = [
        "I keep your photograph beside my bed", "we were dancing in the kitchen light", "you said forever like a promise",
        "hold me closer when the night gets cold", "I never meant to break your heart", "the city sleeps but I am wide awake",
        "meet me where the river bends", "all my friends are falling in love", "I am a thousand miles away from home",
        "say my name like you mean it", "no more tears left to cry", "we could run until the morning comes",
        "I was lost until I found your hand", "there is fire in the way you move", "you are the dream I cannot keep",
        "call me when you make it home", "the rain keeps knocking on my window", "I gave you all my time",
        "nothing ever really changes here", "tell me that you need me too", "the stars are out and so are we",
        "I am not afraid of the dark", "you make my heart beat faster", "every road leads back to you",
        "we were young and we were free", "the ocean knows my secrets", "I still remember how you smiled",
        "put your records on and stay", "this house is not a home without you", "I will wait for you by the door",
        "money cannot buy me another chance", "the wind is calling out my name", "we lit a candle for the ones we lost",
        "drive all night with the radio on", "I saw the whole world in your eyes", "one more kiss before you go",
        "the snow fell soft on our street", "I am alone again tonight", "you hold the key to my heart",
        "sing me something sweet and slow", "the sun came up and you were gone", "we are just strangers on a train",
        "I hope you find what you are looking for", "dance with me under the moonlight", "broken glass on the bathroom floor",
        "the clock keeps running out on us", "send me a letter when you land", "I am sorry that I let you down",
        "wake me up when the storm is over", "you were my shelter and my flame", "tere bina zindagi adhoori hai",
        "dil ki baatein sun le zara", "chaand sitaare tere naam", "yaad teri aati hai har pal",
        "raat bhar jaagu main tere liye", "तेरे बिना ज़िंदगी से कोई शिकवा नहीं", "दिल की बातें सुन ले ज़रा",
        "बारिश में भीगता शहर", "चाँद सितारे तेरे नाम", "यादें तेरी आती हैं"
    ]

    @MainActor static func main() throws {
        let directory = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

        // 1. Every word the engine knows.
        var rows = ["word\tmotif\tbefore\tnow"]
        var before = 0, now = 0, total = 0
        var used: [String: [String]] = [:]
        var silent: [String] = []
        for motif in VisualMotif.allCases where !motif.isSignature {
            for alias in motif.aliases.split(separator: " ").map(String.init) {
                let words = [alias]
                guard let cue = VisualCueScore.cues(words: words, range: words.indices).first else { continue }
                total += 1
                var old = ""
                if case .symbol(let name)? = VisualWordArt.mark(for: cue, words: words) { old = name; before += 1 }
                let new = VisualSymbolBook.symbol(for: cue, words: words) ?? ""
                if new.isEmpty { silent.append("\(alias)(\(cue.motif.rawValue))") } else { now += 1; used[new, default: []].append(alias) }
                rows.append("\(alias)\t\(cue.motif.rawValue)\t\(old)\t\(new)")
            }
        }
        try rows.joined(separator: "\n").write(to: directory.appendingPathComponent("words.tsv"), atomically: true, encoding: .utf8)
        print("known words: \(total)   with a symbol before: \(before) (\(before * 100 / max(1, total))%)   now: \(now) (\(now * 100 / max(1, total))%)")
        print("distinct symbols in use: \(used.count)")
        try silent.joined(separator: " ").write(to: directory.appendingPathComponent("silent.txt"), atomically: true, encoding: .utf8)

        // 2. Lines that sound like lyrics.
        var report: [String] = []
        var covered = 0
        for line in corpus {
            let words = line.split(separator: " ").map(String.init)
            let found = VisualSymbolBook.symbols(in: words)
            if !found.isEmpty { covered += 1 }
            let picks = found.sorted { $0.key < $1.key }.map { "\(words[$0.key])→\($0.value)" }.joined(separator: ", ")
            report.append("\(found.isEmpty ? "·" : "✓") \(line)    [\(picks)]")
        }
        try report.joined(separator: "\n").write(to: directory.appendingPathComponent("lines.txt"), atomically: true, encoding: .utf8)
        print("lines with at least one visual: \(covered) of \(corpus.count)")
        print(report.joined(separator: "\n"))

        // 3. Every symbol in use, as it will be seen.
        let names = used.keys.sorted()
        let columns = 12, cell: CGFloat = 132
        let sheet = Canvas { c, size in
            c.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(red: 0.09, green: 0.08, blue: 0.14)))
            for (index, name) in names.enumerated() {
                let x = CGFloat(index % columns) * cell + cell / 2, y = CGFloat(index / columns) * cell + 52
                c.fill(Path(ellipseIn: CGRect(x: x - 34, y: y - 34, width: 68, height: 68)), with: .color(.white.opacity(0.12)))
                c.stroke(Path(ellipseIn: CGRect(x: x - 34, y: y - 34, width: 68, height: 68)), with: .color(.white.opacity(0.5)), lineWidth: 1.2)
                c.draw(c.resolve(Text(Image(systemName: name)).font(.system(size: 32, weight: .bold)).foregroundColor(.white)), at: CGPoint(x: x, y: y), anchor: .center)
                c.draw(c.resolve(Text(name).font(.system(size: 8.5)).foregroundColor(.white.opacity(0.6))), at: CGPoint(x: x, y: y + 48), anchor: .center)
                c.draw(c.resolve(Text(String((used[name] ?? []).prefix(3).joined(separator: " ").prefix(24))).font(.system(size: 8)).foregroundColor(.white.opacity(0.38))),
                       at: CGPoint(x: x, y: y + 60), anchor: .center)
            }
        }.frame(width: CGFloat(columns) * cell, height: CGFloat((names.count + columns - 1) / columns) * cell + 8)
        let renderer = ImageRenderer(content: sheet)
        renderer.scale = 1
        if let image = renderer.cgImage, let data = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) {
            try data.write(to: directory.appendingPathComponent("symbols.png"))
        }
    }
}
