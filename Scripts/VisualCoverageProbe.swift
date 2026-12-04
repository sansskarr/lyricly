import Foundation

struct VisualCoverageCase: Codable {
    let id: String
    let line: String
    let expected: [String]
    let cohort: String
    let language: String
}

enum VisualCoverageProbe {
    static func run(input: URL, output: URL, baseline: Bool = false) throws {
        let probes = try JSONDecoder().decode([VisualCoverageCase].self, from: Data(contentsOf: input))
        var cohorts: [String: [String: Int]] = [:]
        var failures: [[String: Any]] = []
        for probe in probes {
            let words = probe.line.split(whereSeparator: \.isWhitespace).map(String.init)
            let actual = VisualCueScore.cues(words: words, range: words.indices).map { $0.motif.rawValue }
            let passed = actual == probe.expected
            cohorts[probe.cohort, default: [:]]["total", default: 0] += 1
            cohorts[probe.cohort, default: [:]]["passed", default: 0] += passed ? 1 : 0
            if !passed { failures.append(["id": probe.id, "line": probe.line, "expected": probe.expected, "actual": actual]) }
        }
        let result: [String: Any] = ["catalogVersion": VisualCueScore.catalogVersion, "probes": probes.count,
                                   "passed": probes.count - failures.count, "cohorts": cohorts, "failures": failures,
                                   "scope": "Original authored regression probes, not a real-song listening benchmark"]
        let data = try JSONSerialization.data(withJSONObject: result, options: [.prettyPrinted, .sortedKeys])
        try data.write(to: output)
        print("Coverage: \(probes.count - failures.count)/\(probes.count), catalog v\(VisualCueScore.catalogVersion)")
        if !baseline, !failures.isEmpty {
            throw NSError(domain: "VisualCoverage", code: failures.count,
                          userInfo: [NSLocalizedDescriptionKey: "\(failures.count) authored probes failed; see \(output.path)"])
        }
    }
}

#if COVERAGE_STANDALONE
@main struct VisualCoverageMain {
    static func main() throws {
        try VisualCoverageProbe.run(input: URL(fileURLWithPath: CommandLine.arguments[1]),
                                    output: URL(fileURLWithPath: CommandLine.arguments[2]),
                                    baseline: CommandLine.arguments.contains("--baseline"))
    }
}
#endif
