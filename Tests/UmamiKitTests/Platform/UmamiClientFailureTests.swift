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
            #expect(try stage.queueStore.load().count == 1)

            await http.setReply(.accepted)
            stage.clock.advance(by: 30)
            await stage.sleep.wake()
            await client.flush()

            #expect(try stage.queueStore.load().isEmpty)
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

            #expect(try stage.queueStore.load().isEmpty)
        }
    }

    // MARK: - Server

    @Test("a wait the server asks for is respected even when the network comes back", arguments: [429, 503])
    func requestedWait(_ status: Int) async throws {
        try await ClientStage.run { stage in
            let http = FakeHTTPClient(.status(status, headers: ["Retry-After": "300"]))
            let client = try stage.launch(http)

            await stage.track("a", on: client)
            await client.flush()
            await client.connectivityRestored()
            await client.flush()

            #expect(await http.requests.count == 1)
            #expect(try stage.queueStore.load().count == 1)

            await http.setReply(.accepted)
            stage.clock.advance(by: 300)
            await client.flush()

            #expect(try stage.queueStore.load().isEmpty)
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
            #expect(try stage.queueStore.load().isEmpty)
        }
    }

    @Test("keeps only what the server failed to store")
    func partialFailure() async throws {
        try await ClientStage.run { stage in
            let http = FakeHTTPClient(.details([0: 400, 1: 500]))
            let client = try stage.launch(http)

            await stage.track("refused", "failed", "stored", on: client)
            await client.flush()

            #expect(try stage.queueStore.load().map(\.payload.name) == ["failed"])
        }
    }

    @Test("an event that fails five times while others are stored is dropped")
    func badEvent() async throws {
        try await ClientStage.run { stage in
            let http = FakeHTTPClient(.details([0: 500]))
            let client = try stage.launch(http)

            await stage.track("bad", on: client)

            for attempt in 1...5 {
                #expect(try stage.queueStore.load().map(\.payload.name) == ["bad"], "before attempt \(attempt)")

                stage.clock.advance(by: 3600)
                await stage.track("good", on: client)
                await client.flush()
            }

            #expect(await http.requests.count == 5)
            #expect(try stage.queueStore.load().isEmpty)
        }
    }

    /// With its database down, the server still answers 200, with a 500 for each event.
    @Test("a server that stores nothing for hours loses no event, however many times it is tried")
    func databaseDown() async throws {
        try await ClientStage.run { stage in
            let http = FakeHTTPClient(.details([0: 500, 1: 500]))
            let client = try stage.launch(http)

            await stage.track("a", "b", on: client)

            for _ in 1...8 {
                await client.flush()
                stage.clock.advance(by: 3600)
            }

            #expect(await http.requests.count == 8)
            #expect(try stage.queueStore.load().map(\.payload.name) == ["a", "b"])

            await http.setReply(.accepted)
            await client.flush()

            #expect(try stage.queueStore.load().isEmpty)
        }
    }

    @Test("a refusal does not prove the server can store, so it does not count against the events that failed")
    func databaseDownWithRefusals() async throws {
        try await ClientStage.run { stage in
            let client = try stage.launch(FakeHTTPClient(.details([0: 500, 1: 400])))

            await stage.track("waiting", on: client)

            for _ in 1...8 {
                await stage.track("refused", on: client)
                await client.flush()
                stage.clock.advance(by: 3600)
            }

            #expect(try stage.queueStore.load().map(\.payload.name) == ["waiting"])
        }
    }

    @Test("what the bot filter dropped is gone: sending again would not help")
    func ignoredAsBot() async throws {
        try await ClientStage.run { stage in
            let http = FakeHTTPClient(.status(200, body: #"{"processed":1,"errors":0,"details":[]}"#))
            let client = try stage.launch(http)

            await stage.track("a", on: client)
            await client.flush()

            #expect(try stage.queueStore.load().isEmpty)
        }
    }

    // MARK: - Storage

    @Test("a queue that cannot be read at the start, before the first unlock, is kept and sent first")
    func lateQueue() async throws {
        try await ClientStage.run { stage in
            try stage.queueStore.save([QueuedEvent(payload: Samples.payload(name: "earlier"))])
            try stage.setQueueReadable(false)

            let http = FakeHTTPClient()
            let client = try stage.launch(http)

            await stage.track("locked", on: client)
            try stage.setQueueReadable(true)

            #expect(try stage.queueStore.load().map(\.payload.name) == ["earlier"])

            await stage.track("unlocked", on: client)

            #expect(try stage.queueStore.load().map(\.payload.name) == ["earlier", "locked", "unlocked"])

            await client.flush()

            #expect(try await http.sentPayloads.map(\.name) == ["earlier", "locked", "unlocked"])
            #expect(try stage.queueStore.load().isEmpty)
        }
    }

    @Test("events saved before are sent after the unlock even when nothing new happens")
    func lateQueueAlone() async throws {
        try await ClientStage.run { stage in
            try stage.queueStore.save([QueuedEvent(payload: Samples.payload(name: "earlier"))])
            try stage.setQueueReadable(false)

            let http = FakeHTTPClient()
            let client = try stage.launch(http)

            try stage.setQueueReadable(true)
            await client.flush()

            #expect(try await http.sentPayloads.map(\.name) == ["earlier"])
        }
    }

    @Test("turned off while the queue cannot be read, it is erased and does not come back")
    func lateQueueTurnedOff() async throws {
        try await ClientStage.run { stage in
            try stage.queueStore.save([QueuedEvent(payload: Samples.payload(name: "earlier"))])
            try stage.setQueueReadable(false)

            let http = FakeHTTPClient()
            let client = try stage.launch(http)

            await client.setEnabled(false)
            await client.setEnabled(true)
            await stage.track("new", on: client)
            await client.flush()

            #expect(try await http.sentPayloads.map(\.name) == ["new"])
        }
    }
}
