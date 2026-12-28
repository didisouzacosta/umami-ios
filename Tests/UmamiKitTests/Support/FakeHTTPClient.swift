import Foundation
@testable import UmamiKit

/// Records every request and answers with a scripted status, headers, body or error.
actor FakeHTTPClient: HTTPClient {

    // MARK: - Properties

    private(set) var requests: [URLRequest] = []

    private var reply: Reply

    /// The events of every request, in order.
    var sentPayloads: [CollectionPayload] {
        get throws {
            try requests.flatMap { request in
                try JSONDecoder().decode([CollectionRequest].self, from: request.httpBody ?? Data()).map(\.payload)
            }
        }
    }

    // MARK: - Initializer

    init(_ reply: Reply = .accepted) {
        self.reply = reply
    }

    // MARK: - Methods

    /// Changes the answer for the next requests (for example, the network coming back).
    func setReply(_ reply: Reply) {
        self.reply = reply
    }

    // MARK: - HTTPClient

    func send(_ request: URLRequest) throws -> HTTPResponse {
        requests.append(request)

        switch reply {
        case let .status(code, headers, body):
            return HTTPResponse(statusCode: code, headers: headers, body: Data(body.utf8))

        case let .failure(code):
            throw URLError(code)

        case .cancelled:
            throw CancellationError()
        }
    }

    // MARK: - Types

    enum Reply: Sendable {

        // MARK: - Cases

        case status(Int, headers: [String: String] = [:], body: String = "")
        case failure(URLError.Code)
        case cancelled

        // MARK: - Type Properties

        static let accepted = Reply.status(200, body: #"{"errors":0,"details":[],"cache":"token"}"#)

        // MARK: - Type Methods

        /// A 200 in which the events at these positions got these statuses, and the others were stored.
        static func details(_ statuses: [Int: Int]) -> Reply {
            let details = statuses
                .map { #"{"index":\#($0.key),"response":{"error":{"status":\#($0.value)}}}"# }
                .joined(separator: ",")

            return .status(200, body: #"{"details":[\#(details)],"cache":"token"}"#)
        }
    }
}
