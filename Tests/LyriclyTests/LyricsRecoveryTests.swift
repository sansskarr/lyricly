import Foundation
import Testing
@testable import Lyricly

struct LyricsRecoveryTests {
    private var track: SpotifyTrack {
        SpotifyTrack(title:"Test",artist:"Artist",album:"Album",artworkURL:nil,position:0,duration:100,isPlaying:true)
    }
    private actor Provider: TimedLyricsProviding {
        var failures: [LyricsLookupError]
        var calls=0
        init(_ failures: [LyricsLookupError]) { self.failures=failures }
        func fetch(for track: SpotifyTrack) async throws -> TimedLyrics {
            calls += 1
            if !failures.isEmpty { throw failures.removeFirst() }
            return TimedLyrics(lines:[.init(timestamp:1,text:"Recovered")],precision:.line,providerName:"Fixture")
        }
    }
    private actor Delays {
        var values: [Double]=[]
        func record(_ delay: Double) { values.append(delay) }
    }

    @Test func transientFailureRecoversWithoutUserAction() async throws {
        let provider=Provider([.network,.server(503),.server(502)])
        let delays=Delays()
        let result=try await LyricsRecovery.fetch(for:track,provider:provider,sleep:{ await delays.record($0) })
        #expect(result.lines.first?.text == "Recovered")
        #expect(await provider.calls == 4)
        #expect(await delays.values == [2,5,15])
    }

    @Test func genuineCatalogMissDoesNotLoop() async {
        let provider=Provider([.unavailable])
        let delays=Delays()
        do {
            _ = try await LyricsRecovery.fetch(for:track,provider:provider,sleep:{ await delays.record($0) })
            Issue.record("A catalog miss should remain unavailable")
        } catch LyricsLookupError.unavailable { } catch { Issue.record("Unexpected error: \(error)") }
        #expect(await provider.calls == 1)
        #expect(await delays.values.isEmpty)
    }

    @Test func recoveryBacksOffAndHonorsServiceRateLimits() {
        #expect(LyricsRecovery.delay(for:LyricsLookupError.network,attempt:100) == 60)
        #expect(LyricsRecovery.delay(for:LyricsLookupError.rateLimited(120),attempt:0) == 120)
        #expect(LyricsRecovery.delay(for:LyricsLookupError.rateLimited(.nan),attempt:0) == 60)
        #expect(LyricsRecovery.delay(for:LyricsLookupError.server(400),attempt:0) == nil)
        #expect(LyricsRecovery.delay(for:LyricsLookupError.malformed,attempt:0) == nil)
        #expect(LyricsRecovery.delay(for:LyricsLookupError.responseTooLarge,attempt:0) == nil)
    }

    @Test func trackChangeCancelsPendingRecovery() async {
        let provider=Provider([.network])
        let (events,continuation)=AsyncStream<Void>.makeStream()
        let track=track
        let task=Task {
            try await LyricsRecovery.fetch(for:track,provider:provider,onRetry:{ _ in continuation.yield(()) })
        }
        var iterator=events.makeAsyncIterator()
        _ = await iterator.next()
        task.cancel()
        do {
            _ = try await task.value
            Issue.record("Cancelled track must not receive lyrics")
        } catch is CancellationError { } catch { Issue.record("Unexpected cancellation error: \(error)") }
        continuation.finish()
        #expect(await provider.calls == 1)
    }
}
