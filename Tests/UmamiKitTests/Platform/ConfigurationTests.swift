import Foundation
import Testing
@testable import UmamiKit

@Suite("Configuration")
struct ConfigurationTests {

    // MARK: - Website

    @Test("accepts a website id in any case and with spaces around")
    func validID() throws {
        let configuration = try Configuration(
            host: #require(Samples.host),
            websiteID: " \(Samples.websiteID.uppercased())\n",
            options: Options()
        )

        #expect(configuration.websiteID == Samples.websiteID)
    }

    @Test("refuses anything that is not a website id", arguments: ["", "papinho", "8f0c2c1e"])
    func invalidID(_ websiteID: String) throws {
        let host = try #require(Samples.host)

        #expect(throws: ConfigurationError.invalidWebsiteID) {
            try Configuration(host: host, websiteID: websiteID, options: Options())
        }
    }

    // MARK: - Limits

    @Test(
        "a wait that makes no sense becomes one that does",
        arguments: [(-1, 0), (.nan, 30), (.infinity, 3600), (45, 45)]
    )
    func flushInterval(_ given: TimeInterval, _ expected: TimeInterval) throws {
        var options = Options()

        options.flushInterval = given

        let configuration = try Configuration(
            host: #require(Samples.host),
            websiteID: Samples.websiteID,
            options: options
        )

        #expect(configuration.flushInterval == expected)
    }
}
