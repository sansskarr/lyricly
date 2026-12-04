import Testing
@testable import Lyricly

@Test func parsesLineTimedLRC() {
    let lines = LRCParser.parse("""
    [00:01.20]First line
    [00:04.50]Second line
    """)

    #expect(lines.count == 2)
    #expect(lines[0].timestamp == 1.2)
    #expect(lines[0].text == "First line")
    #expect(lines[0].words.isEmpty)
}

@Test func parsesEnhancedWordTiming() {
    let lines = LRCParser.parse("[00:10.00]<00:10.00>stay <00:10.42>here <00:10.88>longer")

    #expect(lines.count == 1)
    #expect(lines[0].text == "stay here longer")
    #expect(lines[0].words.map(\.text) == ["stay", "here", "longer"])
    #expect(lines[0].words.map(\.timestamp) == [10.0, 10.42, 10.88])
}

@Test func preservesMultipleLineTimestamps() {
    let lines = LRCParser.parse("[00:02.00][00:12.00]Again")

    #expect(lines.map(\.timestamp) == [2.0, 12.0])
    #expect(lines.allSatisfy { $0.text == "Again" })
}
