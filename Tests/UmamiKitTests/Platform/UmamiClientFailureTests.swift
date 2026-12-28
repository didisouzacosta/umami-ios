import Foundation
import Testing
@testable import UmamiKit

@Suite("Client: failures")
struct UmamiClientFailureTests {

    // MARK: - Network

    @Test("offline keeps the events and tries again by itself")
    func offline() async throws {
        try await ClientStage.run { stage in
            let http = FakeHTTPClient(.failure(.notConnectedToInternet))
            let client = try stage.launch(http) { $0.flushInterval = 5 }

            await stage.track("a", on: client)
            await client.flush()
            await stage.sleep.waitForSleeps(2)

            #expect(await stage.sleep.delays.last == 30)
            #expect(stage.queueStore.load().count == 1)

            await http.setReply(.accepted)
            stage.clock.advance(by: 30)
            await stage.sleep.wake()
            await client.flush()

            #expect(stage.queueStore.load().isEmpty)
        }
    }

    @Test("during the wait, new events and the app coming back do not insist")
    func respectsBackoff() async throws {
        try await ClientStage.run { stage in
            let http = FakeHTTPClient(.failure(.timedOut))
            let client = try stage.launch(http)

            await stage.track("a", on: client)
            await client.flush()
            await stage.track("b", on: client)
            await client.flush()

            #expect(await http.requests.count == 1)
        }
    }

    @Test("the network coming back ends the wait")
    func connectivityRestored() async throws {
        try await ClientStage.run { stage in
            let http = FakeHTTPClient(.failure(.notConnectedToInternet))
            let client = try stage.launch(http)

            await stage.track("a", on: client)
            await client.flush()
            await http.setReply(.accepted)
            await client.connectivityRestored()
            await client.flush()

            #expect(stage.queueStore.load().isEmpty)
        }
    }

    // MARK: - Server

    @Test("a rate limit is respected even when the network comes back")
    func rateLimited() async throws {
        try await ClientStage.run { stage in
            let http = FakeHTTPClient(.status(429, headers: ["Retry-After": "300"]))
            let client = try stage.launch(http)

            await stage.track("a", on: client)
            await client.flush()
            await client.connectivityRestored()
            await client.flush()

            #expect(await http.requests.count == 1)
            #expect(stage.queueStore.load().count == 1)

            await http.setReply(.accepted)
            stage.clock.advance(by: 300)
            await client.flush()

            #expect(stage.queueStore.load().isEmpty)
        }
    }

    @Test("a refused batch is dropped, not repeated")
    func rejected() async throws {
        try await ClientStage.run { stage in
            let http = FakeHTTPClient(.status(400))
            let client = try stage.launch(http)

            await stage.track("a", on: client)
            await client.flush()
            await client.flush()

            #expect(await http.requests.count == 1)
            #expect(stage.queueStore.load().isEmpty)
        }
    }

    @Test("keeps only what the server failed to store, and gives up after five times")
    func partialFailure() async throws {
        try await ClientStage.run { stage in
            let body = """
            {"cache":"t","details":[{"index":0,"response":{"error":{"status":400}}},
            {"index":1,"response":{"error":{"status":500}}}]}
            """
            let failing = #"{"details":[{"index":0,"response":{"error":{"status":500}}}]}"#
            let http = FakeHTTPClient(.status(200, body: body))
            let client = try stage.launch(http)

            await stage.track("refused", "failed", "stored", on: client)
            await client.flush()

            #expect(stage.queueStore.load().map(\.payload.name) == ["failed"])

            await http.setReply(.status(200, body: failing))

            for _ in 1...4 {
                stage.clock.advance(by: 3600)
                await client.flush()
            }

            #expect(await http.requests.count == 5)
            #expect(stage.queueStore.load().isEmpty)
        }
    }

    @Test("what the bot filter dropped is gone: sending again would not help")
    func ignoredAsBot() async throws {
        try await ClientStage.run { stage in
            let http = FakeHTTPClient(.status(200, body: #"{"processed":1,"errors":0,"details":[]}"#))
            let client = try stage.launch(http)

            await stage.track("a", on: client)
            await client.flush()

            #expect(stage.queueStore.load().isEmpty)
        }
    }
}
