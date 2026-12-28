import Foundation
import Testing
@testable import UmamiKit

/// End to end against a real Umami server, through the real `URLSession`. Skipped unless both variables are set:
///
/// ```sh
/// UMAMI_HOST="http://localhost:3000" UMAMI_WEBSITE_ID="<test site>" swift test --filter LiveServer
/// ```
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
