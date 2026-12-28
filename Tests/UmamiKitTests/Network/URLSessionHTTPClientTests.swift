import Foundation
import Testing
@testable import UmamiKit

@Suite("URLSession client")
struct URLSessionHTTPClientTests {

    // MARK: - Responses

    @Test("returns the status, headers and body")
    func response() async throws {
        let client = URLSessionHTTPClient(session: StubURLProtocol.session())
        let response = try await client.send(request("/status/429/retry-after/12"))

        #expect(response.statusCode == 429)
        #expect(response.header("retry-after") == "12")
        #expect(String(bytes: response.body, encoding: .utf8) == #"{"status":429}"#)
    }

    @Test("does not follow a redirect, which could take the events to another site")
    func redirect() async throws {
        let client = URLSessionHTTPClient(session: StubURLProtocol.session())
        let response = try await client.send(request("/redirect"))

        #expect(response.statusCode == 307)
    }

    @Test("cancelling the task cancels the request")
    func cancellation() async throws {
        let client = URLSessionHTTPClient(session: StubURLProtocol.session())
        let request = try request("/hang")
        let task = Task {
            try await client.send(request)
        }

        task.cancel()

        await #expect(throws: (any Error).self) {
            try await task.value
        }
    }

    // MARK: - Session

    @Test("the session keeps no cookies, cache or credentials")
    func ephemeral() {
        let configuration = URLSessionConfiguration.umami

        #expect(configuration.httpCookieStorage == nil)
        #expect(!configuration.httpShouldSetCookies)
        #expect(configuration.urlCache == nil)
        #expect(configuration.urlCredentialStorage == nil)
        #expect(configuration.timeoutIntervalForRequest == 30)
        #expect(configuration.timeoutIntervalForResource == 60)
    }

    // MARK: - Helpers

    private func request(_ path: String) throws -> URLRequest {
        try URLRequest(url: #require(URL(string: "https://stub.example.com\(path)")))
    }
}
