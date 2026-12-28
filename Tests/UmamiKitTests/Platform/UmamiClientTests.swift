import Foundation
import Testing
@testable import UmamiKit

@Suite("Client: collecting and sending")
struct UmamiClientTests {

    // MARK: - Waiting

    @Test("an event waits for others, then goes")
    func waits() async throws {
        try await ClientStage.run { stage in
            let http = GatedHTTPClient()
            let client = try stage.launch(http)

            await stage.track("a", "b", on: client)
            await stage.sleep.waitForSleeps(1)

            #expect(await stage.sleep.delays == [30])
            #expect(await http.requests.isEmpty)

            await stage.sleep.wake()
            await http.waitForRequests(1)
            await http.open()
            await client.flush()

            #expect(await http.requests.count == 1)
            #expect(try stage.queueStore.load().isEmpty)
        }
    }

    @Test("twenty events do not wait")
    func threshold() async throws {
        try await ClientStage.run { stage in
            let http = GatedHTTPClient()
            let client = try stage.launch(http)

            for index in 1...20 {
                await stage.track("event \(index)", on: client)
            }

            await http.waitForRequests(1)
            await http.open()
            await client.flush()

            #expect(try stage.queueStore.load().isEmpty)
        }
    }

    // MARK: - Sending

    @Test("sends everything in order, fifty at a time")
    func batches() async throws {
        try await ClientStage.run { stage in
            let http = FakeHTTPClient(.failure(.notConnectedToInternet))
            let client = try stage.launch(http)

            for index in 1...60 {
                await stage.track("event \(index)", on: client)
            }

            await client.flush()

            let offlineRequests = await http.requests.count

            await http.setReply(.accepted)
            await client.connectivityRestored()
            await client.flush()

            let names = try await http.sentPayloads.suffix(60).map(\.name)

            #expect(names == (1...60).map { "event \($0)" })
            #expect(await http.requests.count == offlineRequests + 2)
            #expect(try stage.queueStore.load().isEmpty)
        }
    }

    @Test("an event that arrives during a send is not lost")
    func duringSend() async throws {
        try await ClientStage.run { stage in
            let http = GatedHTTPClient()
            let client = try stage.launch(http)

            await stage.track("first", on: client)

            let sending = Task {
                await client.flush()
            }

            await http.waitForRequests(1)
            await stage.track("second", on: client)

            #expect(try stage.queueStore.load().map(\.payload.name) == ["first", "second"])

            await http.open()
            await sending.value
            await client.flush()

            #expect(await http.requests.count == 2)
            #expect(try stage.queueStore.load().isEmpty)
        }
    }

    @Test("what the last launch left goes as it was")
    func earlierLaunch() async throws {
        try await ClientStage.run { stage in
            let offline = try stage.launch(FakeHTTPClient(.failure(.notConnectedToInternet))) { $0.tag = "1.0" }

            await stage.track("purchase", on: offline)
            stage.clock.advance(by: 3600)

            let http = FakeHTTPClient()

            try await stage.launch(http) { $0.tag = "1.1" }.flush()

            let payload = try #require(await http.sentPayloads.first)

            #expect(payload.tag == "1.0")
            #expect(payload.timestamp == Int(Samples.date.timeIntervalSince1970))
        }
    }

    @Test("with nothing waiting, sends nothing")
    func emptyQueue() async throws {
        try await ClientStage.run { stage in
            let http = FakeHTTPClient()

            try await stage.launch(http).flush()

            #expect(await http.requests.isEmpty)
        }
    }

    // MARK: - Dropping

    @Test("an event the server would refuse is dropped before the queue, and the next one goes")
    func invalidEvent() async throws {
        try await ClientStage.run { stage in
            let http = FakeHTTPClient()
            let client = try stage.launch(http)

            await stage.track("", "=sum", "valid", on: client)
            await client.trackScreen(" ", title: nil, at: Samples.date)
            await client.flush()

            #expect(try await http.sentPayloads.map(\.name) == ["valid"])
        }
    }

    @Test("does not send what is older than seven days")
    func expired() async throws {
        try await ClientStage.run { stage in
            let http = FakeHTTPClient()
            let client = try stage.launch(http)

            await stage.track("old", on: client)
            stage.clock.advance(by: 8 * 24 * 60 * 60)
            await stage.track("new", on: client)
            await client.flush()

            #expect(try await http.sentPayloads.map(\.name) == ["new"])
        }
    }

    @Test("without the disk, the queue lives only in memory and an earlier one is erased")
    func memoryOnly() async throws {
        try await ClientStage.run { stage in
            try stage.queueStore.save([QueuedEvent(payload: Samples.payload(name: "earlier"))])

            let http = FakeHTTPClient()
            let client = try stage.launch(http) { $0.persistsQueue = false }

            await stage.track("a", on: client)

            #expect(!FileManager.default.fileExists(atPath: stage.queueStore.file.path))

            await client.flush()

            #expect(try await http.sentPayloads.map(\.name) == ["a"])
        }
    }
}
