import Foundation
import Testing
@testable import UmamiKit

@Suite("Request builder")
struct RequestBuilderTests {

    // MARK: - Request

    @Test("posts JSON with the package's User-Agent and no cookies")
    func request() throws {
        let endpoint = try Endpoint(host: #require(Samples.host))
        let request = try RequestBuilder(endpoint: endpoint).request(for: [Samples.payload()])

        #expect(request.url == endpoint.url)
        #expect(request.httpMethod == "POST")
        #expect(request.value(forHTTPHeaderField: "Content-Type") == "application/json")
        #expect(request.value(forHTTPHeaderField: "User-Agent") == UserAgent.current)
        #expect(!request.httpShouldHandleCookies)
        #expect(request.httpBody?.isEmpty == false)
    }

    /// The server's bot filter (`isbot`) answers 200 and drops the event when it dislikes the User-Agent. These two
    /// texts were checked against `isbot` 5.2; a change here must be checked again.
    @Test("the User-Agent is one the bot filter lets through, without a version that would split sessions")
    func userAgent() {
        #if os(macOS)
            #expect(UserAgent.current == "UmamiKit (Apple; macOS)")
        #else
            #expect(UserAgent.current == "UmamiKit (Apple; iOS)")
        #endif
    }
}
