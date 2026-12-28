import Foundation

/// Answers `URLSession` requests without the network. The reply is read from the request path itself, so there is
/// no shared state between tests:
///
/// - `/status/<code>/…` answers with that status;
/// - `/status/<code>/retry-after/<seconds>/…` also sets `Retry-After`;
/// - `/redirect` sends the request to another site;
/// - `/hang/…` never answers, so the task can only end by cancellation.
final class StubURLProtocol: URLProtocol {

    // MARK: - Public Methods

    /// A real `URLSession` whose requests are served by this stub.
    static func session() -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [StubURLProtocol.self]
        return URLSession(configuration: configuration)
    }

    // MARK: - URLProtocol

    override static func canInit(with request: URLRequest) -> Bool {
        true
    }

    override static func canonicalRequest(for request: URLRequest) -> URLRequest {
        request
    }

    override func startLoading() {
        guard let url = request.url else {
            client?.urlProtocol(self, didFailWithError: URLError(.badURL))
            return
        }

        let segments = url.pathComponents

        guard !segments.contains("hang") else {
            return
        }

        if segments.contains("redirect") {
            redirect(from: url)
            return
        }

        let status = value(after: "status", in: segments).flatMap(Int.init) ?? 200

        var headers = ["Content-Type": "application/json"]

        if let retryAfter = value(after: "retry-after", in: segments) {
            headers["Retry-After"] = retryAfter
        }

        answer(url, status: status, headers: headers)
    }

    override func stopLoading() {}

    // MARK: - Private Methods

    private func answer(_ url: URL, status: Int, headers: [String: String]) {
        guard let response = response(url, status: status, headers: headers) else {
            client?.urlProtocol(self, didFailWithError: URLError(.badServerResponse))
            return
        }

        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data("{\"status\":\(status)}".utf8))
        client?.urlProtocolDidFinishLoading(self)
    }

    private func redirect(from url: URL) {
        guard
            let target = URL(string: "https://other.example.com/status/200"),
            let response = response(url, status: 307, headers: ["Location": target.absoluteString])
        else {
            client?.urlProtocol(self, didFailWithError: URLError(.badServerResponse))
            return
        }

        client?.urlProtocol(self, wasRedirectedTo: URLRequest(url: target), redirectResponse: response)
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocolDidFinishLoading(self)
    }

    private func response(_ url: URL, status: Int, headers: [String: String]) -> HTTPURLResponse? {
        HTTPURLResponse(url: url, statusCode: status, httpVersion: "HTTP/1.1", headerFields: headers)
    }

    private func value(after key: String, in segments: [String]) -> String? {
        guard let index = segments.firstIndex(of: key), segments.indices.contains(index + 1) else {
            return nil
        }

        return segments[index + 1]
    }
}
