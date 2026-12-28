import Foundation
import Testing
@testable import UmamiKit

@Suite("Client: privacy")
struct UmamiClientPrivacyTests {

    // MARK: - Installation id

    @Test("the same installation keeps its id between launches")
    func stableID() async throws {
        try await ClientStage.run { stage in
            let http = FakeHTTPClient()

            for _ in 1...2 {
                let client = try stage.launch(http)

                await stage.track("open", on: client)
                await client.flush()
            }

            let ids = try await http.sentPayloads.map(\.id)

            #expect(ids.count == 2)
            #expect(Set(ids).count == 1)
            #expect(UUID(uuidString: ids[0]) != nil)
        }
    }

    @Test("no id is created before there is something to send")
    func lazyID() async throws {
        try await ClientStage.run { stage in
            let client = try stage.launch(FakeHTTPClient())

            await stage.track("", on: client)

            #expect(stage.ids.load() == nil)
        }
    }

    @Test("an id that could not be read at the start, before the first unlock, is not replaced by a new one")
    func lateID() async throws {
        try await ClientStage.run { stage in
            let http = FakeHTTPClient()
            let client = try stage.launch(http)

            stage.ids.save(Samples.installationID)
            await stage.track("open", on: client)
            await client.flush()

            #expect(try await http.sentPayloads.map(\.id) == [Samples.installationID])
            #expect(stage.ids.load() == Samples.installationID)
        }
    }

    @Test("a reset starts another id and leaves the waiting events with the old one")
    func reset() async throws {
        try await ClientStage.run { stage in
            let http = FakeHTTPClient()
            let client = try stage.launch(http)

            await stage.track("before", on: client)

            let oldID = stage.ids.load()

            await client.reset()
            await stage.track("after", on: client)
            await client.flush()

            let ids = try await http.sentPayloads.map(\.id)

            #expect(ids.first == oldID)
            #expect(Set(ids).count == 2)
        }
    }

    // MARK: - Turning off

    @Test("turned off from the start, it erases what was waiting and collects nothing")
    func disabledAtStart() async throws {
        try await ClientStage.run { stage in
            try stage.queueStore.save([QueuedEvent(payload: Samples.payload())])
            stage.ids.save(Samples.installationID)

            let http = FakeHTTPClient()
            let client = try stage.launch(http) { $0.isEnabled = false }

            await stage.track("a", on: client)
            await client.trackScreen("/home", title: nil, at: Samples.date)
            await client.flush()

            #expect(await http.requests.isEmpty)
            #expect(try stage.queueStore.load().isEmpty)
            #expect(stage.ids.load() == nil)
        }
    }

    @Test("turning off cancels the send in course and erases the queue and the id")
    func turnOff() async throws {
        try await ClientStage.run { stage in
            let http = GatedHTTPClient()
            let client = try stage.launch(http)

            await stage.track("a", on: client)

            let sending = Task {
                await client.flush()
            }

            await http.waitForRequests(1)
            await client.setEnabled(false)
            await sending.value
            await http.waitForCancellations(1)
            await stage.track("b", on: client)

            #expect(try stage.queueStore.load().isEmpty)
            #expect(stage.ids.load() == nil)
            #expect(await http.requests.count == 1)
        }
    }

    @Test("turned off and on with a send in course, only what came after is sent")
    func turnOnAgainWhileSending() async throws {
        try await ClientStage.run { stage in
            let http = GatedHTTPClient()
            let client = try stage.launch(http)

            await stage.track("before", on: client)
            await client.triggerFlush()
            await http.waitForRequests(1)
            await client.setEnabled(false)
            await client.setEnabled(true)
            await stage.track("after", on: client)
            await http.open()
            await client.flush()

            let body = try #require(await http.requests.last?.httpBody)
            let sent = try JSONDecoder().decode([CollectionRequest].self, from: body)

            #expect(await http.requests.count == 2)
            #expect(sent.map(\.payload.name) == ["after"])
            #expect(try stage.queueStore.load().isEmpty)
        }
    }

    @Test("turned on again, the person is someone new")
    func turnOnAgain() async throws {
        try await ClientStage.run { stage in
            let http = FakeHTTPClient()
            let client = try stage.launch(http)

            await stage.track("a", on: client)
            await client.flush()
            await client.setEnabled(false)
            await client.setEnabled(true)
            await stage.track("b", on: client)
            await client.flush()

            let ids = try await http.sentPayloads.map(\.id)

            #expect(ids.count == 2)
            #expect(Set(ids).count == 2)
        }
    }

    @Test("turning on what is already on changes nothing")
    func alreadyOn() async throws {
        try await ClientStage.run { stage in
            let client = try stage.launch(FakeHTTPClient())

            await stage.track("a", on: client)

            let id = stage.ids.load()

            await client.setEnabled(true)

            #expect(stage.ids.load() == id)
            #expect(try stage.queueStore.load().count == 1)
        }
    }
}
