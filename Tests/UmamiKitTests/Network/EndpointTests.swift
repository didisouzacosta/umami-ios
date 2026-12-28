import Foundation
import Testing
@testable import UmamiKit

@Suite("Endpoint")
struct EndpointTests {

    // MARK: - Address

    @Test(
        "adds the collection route to the server's address",
        arguments: [
            ("https://umami.example.com", "https://umami.example.com/api/batch"),
            ("https://umami.example.com/", "https://umami.example.com/api/batch"),
            ("https://example.com/stats/", "https://example.com/stats/api/batch"),
            ("https://umami.example.com:8443?x=1#y", "https://umami.example.com:8443/api/batch"),
            ("HTTPS://umami.example.com", "https://umami.example.com/api/batch"),
        ]
    )
    func address(_ host: String, _ expected: String) throws {
        let endpoint = try Endpoint(host: #require(URL(string: host)))

        #expect(endpoint.url.absoluteString == expected)
    }

    // MARK: - Policy

    @Test(
        "accepts http only for this computer",
        arguments: ["http://localhost:3000", "http://127.0.0.1:3000", "http://[::1]:3000"]
    )
    func localServer(_ host: String) throws {
        #expect(throws: Never.self) {
            try Endpoint(host: #require(URL(string: host)))
        }
    }

    @Test(
        "refuses http, other schemes and addresses without a host",
        arguments: [
            "http://umami.example.com",
            "http://localhost.example.com",
            "ftp://umami.example.com",
            "umami.example.com",
            "https://",
            "/api",
        ]
    )
    func refused(_ host: String) throws {
        let url = try #require(URL(string: host))

        #expect(throws: EndpointError.insecureOrInvalidHost) {
            try Endpoint(host: url)
        }
    }

    @Test("refuses an address with a password in it")
    func credentials() throws {
        let url = try #require(URL(string: "https://user:pass@umami.example.com"))

        #expect(throws: EndpointError.credentialsInHost) {
            try Endpoint(host: url)
        }
    }
}
