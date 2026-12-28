import Foundation
import Testing
@testable import UmamiKit

@Suite("Hub")
struct UmamiHubTests {

    // MARK: - Order

    @Test("handles the calls in the order they were made, with the time of each call")
    func order() async throws {
        try await ClientStage.run { stage in
            let http = FakeHTTPClient()
            let hub = makeHub(stage, http: http)

            try start(hub)
            hub.send(.trackScreen("/home", title: "Home", date: Samples.date))
            hub.send(.track("tap", data: ["n": 1], date: Samples.date.addingTimeInterval(2)))
            await flush(hub)

            let payloads = try await http.sentPayloads
            let start = Int(Samples.date.timeIntervalSince1970)

            #expect(payloads.map(\.url) == ["/home", nil])
            #expect(payloads.map(\.name) == [nil, "tap"])
            #expect(payloads.map(\.timestamp) == [start, start + 2])
        }
    }

    @Test("a flush waiting for the network does not hold the next calls")
    func flushDoesNotBlock() async throws {
        try await ClientStage.run { stage in
            let http = GatedHTTPClient()
            let hub = makeHub(stage, http: http)

            try start(hub)
            hub.send(.track("first", data: [:], date: Samples.date))

            let waiting = Task {
                await flush(hub)
            }

            await http.waitForRequests(1)
            hub.send(.track("second", data: [:], date: Samples.date))
            await barrier(hub)

            #expect(try stage.queueStore.load().count == 2)

            await http.open()
            await waiting.value
        }
    }

    // MARK: - Start

    @Test("ignores events before the start, and a second start")
    func startRules() async throws {
        try await ClientStage.run { stage in
            let http = FakeHTTPClient()
            let hub = makeHub(stage, http: http)
            let other = try #require(URL(string: "https://other.example.com"))

            hub.send(.track("too early", data: [:], date: Samples.date))
            try start(hub)
            hub.send(.start(host: other, websiteID: Samples.websiteID, options: Options()))
            hub.send(.track("after", data: [:], date: Samples.date))
            await flush(hub)

            #expect(try await http.sentPayloads.map(\.name) == ["after"])
            #expect(await http.requests.first?.url?.host == Samples.host?.host)
        }
    }

    @Test("a wrong address or website id leaves the package off, and a right start still works")
    func invalidStart() async throws {
        try await ClientStage.run { stage in
            let http = FakeHTTPClient()
            let hub = makeHub(stage, http: http)
            let insecure = try #require(URL(string: "http://umami.example.com"))

            hub.send(.start(host: insecure, websiteID: Samples.websiteID, options: Options()))
            try hub.send(.start(host: #require(Samples.host), websiteID: "", options: Options()))
            hub.send(.track("ignored", data: [:], date: Samples.date))
            await flush(hub)

            #expect(await http.requests.isEmpty)

            try start(hub)
            hub.send(.track("sent", data: [:], date: Samples.date))
            await flush(hub)

            #expect(try await http.sentPayloads.map(\.name) == ["sent"])
        }
    }

    // MARK: - Turning off before the start

    @Test("turned off before the start, it erases what was waiting and stays off")
    func offBeforeStart() async throws {
        try await ClientStage.run { stage in
            try stage.queueStore.save([QueuedEvent(payload: Samples.payload())])
            stage.ids.save(Samples.installationID)

            let http = FakeHTTPClient()
            let hub = makeHub(stage, http: http)

            hub.send(.setEnabled(false))
            await barrier(hub)

            #expect(try stage.queueStore.load().isEmpty)
            #expect(stage.ids.load() == nil)

            try start(hub)
            hub.send(.track("a", data: [:], date: Samples.date))
            await flush(hub)

            #expect(await http.requests.isEmpty)

            hub.send(.setEnabled(true))
            hub.send(.track("b", data: [:], date: Samples.date))
            await flush(hub)

            #expect(try await http.sentPayloads.map(\.name) == ["b"])
        }
    }

    // MARK: - Helpers

    private func makeHub(_ stage: ClientStage, http: any HTTPClient) -> UmamiHub {
        UmamiHub(
            queueStore: stage.queueStore,
            installationIDs: stage.ids,
            observesSystem: false
        ) { configuration, queueStore, installationIDs in
            UmamiClient(
                configuration: configuration,
                context: Samples.context,
                httpClient: http,
                queueStore: queueStore,
                installationIDs: installationIDs,
                now: stage.clock.now,
                sleep: { try await stage.sleep.sleep($0) }
            )
        }
    }

    private func start(_ hub: UmamiHub) throws {
        try hub.send(.start(host: #require(Samples.host), websiteID: Samples.websiteID, options: Options()))
    }

    private func flush(_ hub: UmamiHub) async {
        await withCheckedContinuation { hub.send(.flush($0)) }
    }

    private func barrier(_ hub: UmamiHub) async {
        await withCheckedContinuation { hub.send(.barrier($0)) }
    }
}
