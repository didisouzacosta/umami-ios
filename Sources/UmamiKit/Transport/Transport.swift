import Foundation

/// Sends batches to the server and says what to do with each event.
struct Transport: Sendable {

    // MARK: - Constants

    static let defaultRateLimitDelay: TimeInterval = 60

    /// The longest wait the package accepts from the server.
    static let maxDelay: TimeInterval = 24 * 60 * 60

    /// Client errors that are about the moment, not about the request.
    private static let temporaryClientErrors: Set<Int> = [408, 425]

    // MARK: - Properties

    private let requests: RequestBuilder

    private let client: any HTTPClient

    private let now: @Sendable () -> Date

    // MARK: - Initializer

    init(endpoint: Endpoint, client: any HTTPClient, now: @escaping @Sendable () -> Date = Date.init) {
        requests = RequestBuilder(endpoint: endpoint)
        self.client = client
        self.now = now
    }

    // MARK: - Methods

    /// Network failures become `.retryLater` and are never thrown; what is thrown is cancellation or a batch that
    /// cannot
    /// be encoded.
    func send(_ payloads: [CollectionPayload]) async throws -> TransportResult {
        let request = try requests.request(for: payloads)
        let response: HTTPResponse

        do {
            response = try await client.send(request)
        } catch let error as URLError where error.code == .cancelled {
            throw CancellationError()
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            Log.sdk.notice("The server could not be reached: \(error.localizedDescription, privacy: .public)")
            return .retryLater(after: nil)
        }

        return result(for: response, count: payloads.count)
    }

    // MARK: - Private Methods

    private func result(for response: HTTPResponse, count: Int) -> TransportResult {
        let retryAfter = RetryAfter.seconds(from: response.header("Retry-After"), now: now())
            .map { min($0, Self.maxDelay) }

        switch response.statusCode {
        case 200..<300:
            return outcome(in: response.body, count: count)

        case 429:
            Log.sdk.notice("The server asked for fewer requests (429).")
            return .rateLimited(retryAfter: retryAfter ?? Self.defaultRateLimitDelay)

        case 400..<500 where !Self.temporaryClientErrors.contains(response.statusCode):
            return .rejected(statusCode: response.statusCode)

        case 300..<400:
            Log.sdk.error("The server redirects (\(response.statusCode)), and redirects are refused. Check the host.")
            return .retryLater(after: retryAfter)

        default:
            Log.sdk.notice("The server failed with status \(response.statusCode).")
            return .retryLater(after: retryAfter)
        }
    }

    /// A 200 that is not the server's JSON came from something in the way, such as a sign-in page: nothing was stored.
    private func outcome(in body: Data, count: Int) -> TransportResult {
        guard let response = try? JSONDecoder().decode(BatchResponse.self, from: body) else {
            Log.sdk.error("The answer did not come from Umami. Check the host and whether something asks for sign-in.")
            return .retryLater(after: nil)
        }

        var outcome = BatchOutcome()

        for detail in response.details ?? [] {
            guard let index = detail.index, (0..<count).contains(index) else {
                continue
            }

            if let status = detail.response?.error?.status, status >= 500 {
                outcome.failed.insert(index)
            } else {
                outcome.refused.insert(index)
            }
        }

        outcome.wasIgnored = response.cache == nil && outcome.refused.count + outcome.failed.count < count

        return .answered(outcome)
    }
}
