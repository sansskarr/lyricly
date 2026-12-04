import Foundation

@main
struct VisualTaggerSmoke {
    static func main() async {
        guard #available(macOS 26.0, *) else { return }
        let tagger = VisualTagger()
        for line in [
            "The city melted into blue",
            "You pulled me backwards into yesterday",
            "I can still feel you close",
            "All the lights went out on us",
            "There is a distance I cannot name",
            "The walls remembered what we lost",
            "A thousand voices carried me home",
            "I am falling through the years",
            "Every little thing we never said",
            "The room held its breath",
            "बारिश की रात में"
        ] {
            let tag = await tagger.tags(for: line) ?? "local fallback"
            let words = line.split(whereSeparator: \.isWhitespace).map(String.init)
            let cues = VisualCueScore.cues(words: words, range: words.indices, semanticTags: tag)
            print("\(line) => \(tag) => \(cues.map { $0.motif.rawValue }.joined(separator: ", "))")
        }
    }
}
