import Foundation

/// `HTTPClient` backed by `URLSession`.
struct URLSessionHTTPClient: HTTPClient {

    // MARK: - Properties

    private let session: URLSession

    // MARK: - Initializer

    init(session: URLSession = URLSession(configuration: .umami)) {
        self.session = session
    }

    // MARK: - HTTPClient

    func send(_ request: URLRequest) async throws -> HTTPResponse {
        let (body, response) = try await session.data(for: request, delegate: RedirectRefusal())

        guard let http = response as? HTTPURLResponse else {
            throw HTTPClientError.invalidResponse
        }

        let headers = http.allHeaderFields.reduce(into: [String: String]()) { result, field in
            if let name = field.key as? String, let value = field.value as? String {
                result[name] = value
            }
        }

        return HTTPResponse(statusCode: http.statusCode, headers: headers, body: body)
    }
}

// MARK: - Configuration

extension URLSessionConfiguration {

    // MARK: - Type Properties

    /// Ephemeral session without cookies, cache or credentials and with short timeouts: the package must never hold the
    /// app's network.
    static var umami: URLSessionConfiguration {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpCookieStorage = nil
        configuration.httpShouldSetCookies = false
        configuration.urlCache = nil
        configuration.urlCredentialStorage = nil
        configuration.timeoutIntervalForRequest = 30
        configuration.timeoutIntervalForResource = 60
        configuration.waitsForConnectivity = false
        return configuration
    }
}
