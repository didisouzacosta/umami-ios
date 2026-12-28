import Foundation
import Testing
@testable import UmamiKit

/// End to end against a real Umami server, through the real `URLSession`. Skipped unless `UMAMI_HOST` and
/// `UMAMI_WEBSITE_ID` are set; the README has the command.
///
/// The server must run with its bot check on (without `DISABLE_BOT_CHECK`): passing it is half of what is tested.
@Suite("Live server", .enabled(if: LiveServerEnvironment.isAvailable))
struct LiveServerTests {

    // MARK: - Delivery

    @Test("the server stores a screen and an event, and the bot filter lets them through")
    func stores() async throws {
        let configuration = try makeConfiguration()
        let transport = Transport(endpoint: configuration.endpoint, client: URLSessionHTTPClient())
        let builder = await PayloadBuilder(
            websiteID: configuration.websiteID,
            options: configuration.options,
            context: DeviceContextProvider.current(bundle: .main)
        )
        let id = UUID().uuidString.lowercased()
        let result = try await transport.send([
            builder.screen(path: "/umamikit-test", title: "UmamiKit", at: Date(), installationID: id),
            builder.event(
                name: "umamikit_test",
                data: ["text": "olá", "int": 1, "double": 0.5, "bool": true],
                at: Date(),
                installationID: id
            ),
        ])

        #expect(result == .answered(BatchOutcome()))
    }

    /// The server handles a batch one event at a time. If it took longer than the client waits, the batch would be sent
    /// again and counted twice.
    @Test("the server stores the largest batch before the client gives up")
    func fullBatch() async throws {
        let configuration = try makeConfiguration()
        let transport = Transport(endpoint: configuration.endpoint, client: URLSessionHTTPClient())
        let builder = PayloadBuilder(
            websiteID: configuration.websiteID,
            options: configuration.options,
            context: Samples.context
        )
        let id = UUID().uuidString.lowercased()
        let payloads = try (1...UmamiClient.batchSize).map { number in
            try builder.event(name: "umamikit_batch", data: ["number": .int(number)], at: Date(), installationID: id)
        }

        #expect(try await transport.send(payloads) == .answered(BatchOutcome()))
    }

    @Test("a site that does not exist is refused, not repeated")
    func unknownSite() async throws {
        let configuration = try makeConfiguration()
        let transport = Transport(endpoint: configuration.endpoint, client: URLSessionHTTPClient())
        let builder = PayloadBuilder(
            websiteID: UUID().uuidString.lowercased(),
            options: Options(),
            context: Samples.context
        )
        let payload = try builder.event(
            name: "umamikit_test",
            data: [:],
            at: Date(),
            installationID: Samples.installationID
        )

        #expect(try await transport.send([payload]) == .answered(BatchOutcome(refused: [0])))
    }

    // MARK: - Helpers

    private func makeConfiguration() throws -> Configuration {
        var options = Options()

        options.hostname = "umamikit.test"
        options.appName = "UmamiKit"
        options.tag = "test"

        return try Configuration(
            host: #require(LiveServerEnvironment.host),
            websiteID: #require(LiveServerEnvironment.websiteID),
            options: options
        )
    }
}
