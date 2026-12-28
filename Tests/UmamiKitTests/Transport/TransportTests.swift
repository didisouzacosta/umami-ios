import Foundation
import Testing
@testable import UmamiKit

@Suite("Transport")
struct TransportTests {

    // MARK: - Accepted

    @Test("everything accepted")
    func accepted() async throws {
        let result = try await send(.accepted, count: 2)

        #expect(result == .answered(BatchOutcome()))
    }

    @Test("separates what the server refused from what it failed to store")
    func partial() async throws {
        let body = """
        {"size":3,"processed":1,"errors":2,"cache":"t","details":[
        {"index":0,"response":{"error":{"message":"Bad request","status":400}}},
        {"index":2,"response":{"error":{"message":"Server error","status":500}}}]}
        """
        let result = try await send(.status(200, body: body), count: 3)

        #expect(result == .answered(BatchOutcome(refused: [0], failed: [2])))
    }

    @Test("a detail without a status counts as refused, and one out of range is ignored")
    func strangeDetails() async throws {
        let body = #"{"processed":0,"details":[{"index":0},{"index":9,"response":{}},{"index":-1}]}"#
        let result = try await send(.status(200, body: body), count: 1)

        #expect(result == .answered(BatchOutcome(refused: [0])))
    }

    @Test("a 200 without a session means the bot filter dropped the events")
    func ignoredAsBot() async throws {
        let result = try await send(.status(200, body: #"{"size":1,"processed":1,"errors":0,"details":[]}"#), count: 1)

        #expect(result == .answered(BatchOutcome(wasIgnored: true)))
    }

    // MARK: - Failures

    @Test("a 200 that is not JSON, such as a sign-in page, keeps the events")
    func signInPage() async throws {
        #expect(try await send(.status(200, body: "<html></html>"), count: 1) == .retryLater(after: nil))
    }

    @Test("refused for good", arguments: [400, 401, 403, 404, 413])
    func rejected(_ status: Int) async throws {
        #expect(try await send(.status(status), count: 1) == .rejected(statusCode: status))
    }

    @Test("worth trying again", arguments: [302, 307, 408, 425, 500, 502, 503])
    func retry(_ status: Int) async throws {
        #expect(try await send(.status(status), count: 1) == .retryLater(after: nil))
    }

    @Test("waits what the server asks for")
    func retryAfter() async throws {
        let headers = ["Retry-After": "120"]

        #expect(try await send(.status(429, headers: headers), count: 1) == .rateLimited(retryAfter: 120))
        #expect(try await send(.status(503, headers: headers), count: 1) == .retryLater(after: 120))
        #expect(try await send(.status(429), count: 1) == .rateLimited(retryAfter: 60))
    }

    @Test("a huge wait is limited to one day, so the queue does not stop forever")
    func longRetryAfter() async throws {
        let result = try await send(.status(429, headers: ["Retry-After": "99999999"]), count: 1)

        #expect(result == .rateLimited(retryAfter: 86400))
    }

    @Test("a network failure is worth trying again")
    func offline() async throws {
        #expect(try await send(.failure(.notConnectedToInternet), count: 1) == .retryLater(after: nil))
    }

    // MARK: - Cancellation

    @Test(
        "cancellation is thrown, not treated as a failure",
        arguments: [FakeHTTPClient.Reply.cancelled, .failure(.cancelled)]
    )
    func cancellation(_ reply: FakeHTTPClient.Reply) async {
        await #expect(throws: CancellationError.self) {
            try await send(reply, count: 1)
        }
    }

    // MARK: - Helpers

    private func send(_ reply: FakeHTTPClient.Reply, count: Int) async throws -> TransportResult {
        let endpoint = try Endpoint(host: #require(Samples.host))
        let transport = Transport(endpoint: endpoint, client: FakeHTTPClient(reply), now: { Samples.date })

        return try await transport.send(Array(repeating: Samples.payload(), count: count))
    }
}
