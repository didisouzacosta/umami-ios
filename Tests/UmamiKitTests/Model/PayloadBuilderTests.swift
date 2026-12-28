import Foundation
import Testing
@testable import UmamiKit

@Suite("Payload builder")
struct PayloadBuilderTests {

    // MARK: - Contract

    @Test("a screen and an event match the JSON the server accepts")
    func contract() throws {
        let builder = Samples.builder()
        let screen = try builder.screen(
            path: "/checkout",
            title: "Checkout",
            at: Samples.date,
            installationID: Samples.installationID
        )
        let event = try builder.event(
            name: "purchase",
            data: ["plan": "pro", "items": 3, "discount": 0.5, "is_first": true],
            at: Samples.date.addingTimeInterval(5.9),
            installationID: Samples.installationID
        )
        let url = try #require(Bundle.module.url(forResource: "batch", withExtension: "json", subdirectory: "Fixtures"))
        let expected = try #require(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? NSArray)
        let body = try RequestBuilder.body(for: [screen, event])
        let actual = try #require(JSONSerialization.jsonObject(with: body) as? NSArray)

        #expect(actual == expected)
    }

    @Test("an event without data sends no empty object")
    func emptyData() throws {
        #expect(try Samples.payload().data == nil)
    }

    // MARK: - Privacy

    @Test("sends the neutral address, so the server stores no location")
    func neutralAddress() throws {
        #expect(try Samples.payload().address == "192.0.2.1")
    }

    @Test("sends no address when the app chose to collect the location")
    func location() throws {
        var options = Options()

        options.collectsLocation = true

        let payload = try Samples.builder(options)
            .event(name: "open", data: [:], at: Samples.date, installationID: Samples.installationID)

        #expect(payload.address == nil)
    }

    // MARK: - Options

    @Test("the hostname, tag and app name of the options win over the app's own")
    func options() throws {
        var options = Options()

        options.hostname = "shop.example.com"
        options.tag = "beta"
        options.appName = "Shop Beta"

        let payload = try Samples.builder(options)
            .event(name: "open", data: [:], at: Samples.date, installationID: Samples.installationID)

        #expect(payload.hostname == "shop.example.com")
        #expect(payload.tag == "beta")
        #expect(payload.browser == "Shop Beta")
    }

    @Test("a hostname the server would refuse is left out", arguments: [
        "", "a b", "shop.com/x", "shop.com:80", "com.company.360", "com.company.360.", "com.foo.0x1", "256.1.1.1",
    ])
    func invalidHostname(_ hostname: String) throws {
        var options = Options()

        options.hostname = hostname

        let payload = try Samples.builder(options)
            .event(name: "open", data: [:], at: Samples.date, installationID: Samples.installationID)

        #expect(payload.hostname == nil)
    }

    @Test(
        "a hostname with numbers that the server accepts is kept",
        arguments: ["com.company.app360", "com.360.app", "com.foo.0xzz", "192.168.0.10"]
    )
    func hostnameWithNumbers(_ hostname: String) throws {
        var options = Options()

        options.hostname = hostname

        let payload = try Samples.builder(options)
            .event(name: "open", data: [:], at: Samples.date, installationID: Samples.installationID)

        #expect(payload.hostname == hostname)
    }

    @Test("a tag the server would refuse is left out", arguments: ["", "=1+1", "-1", "@x"])
    func invalidTag(_ tag: String) throws {
        var options = Options()

        options.tag = tag

        let payload = try Samples.builder(options)
            .event(name: "open", data: [:], at: Samples.date, installationID: Samples.installationID)

        #expect(payload.tag == nil)
    }

    @Test("context longer than the server's columns is cut")
    func longContext() throws {
        let context = DeviceContext(
            appName: String(repeating: "a", count: 40),
            appVersion: String(repeating: "1", count: 80),
            bundleIdentifier: nil,
            operatingSystem: String(repeating: "o", count: 40),
            device: "mobile",
            screen: "123456x123456",
            language: String(repeating: "l", count: 60)
        )
        let payload = try Samples.builder(context: context)
            .event(name: "open", data: [:], at: Samples.date, installationID: Samples.installationID)

        #expect(payload.browser?.count == 20)
        #expect(payload.operatingSystem?.count == 20)
        #expect(payload.tag?.count == 50)
        #expect(payload.screen?.count == 11)
        #expect(payload.language?.count == 35)
        #expect(payload.hostname == nil)
    }
}
