import Foundation

/// Builds the request that sends a batch.
struct RequestBuilder: Sendable {

    // MARK: - Properties

    let endpoint: Endpoint

    // MARK: - Type Methods

    static func body(for payloads: [CollectionPayload]) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]

        return try encoder.encode(payloads.map(CollectionRequest.init(payload:)))
    }

    // MARK: - Methods

    func request(for payloads: [CollectionPayload]) throws -> URLRequest {
        var request = URLRequest(url: endpoint.url)
        request.httpMethod = "POST"
        request.httpBody = try Self.body(for: payloads)
        request.httpShouldHandleCookies = false
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(UserAgent.current, forHTTPHeaderField: "User-Agent")
        return request
    }
}
