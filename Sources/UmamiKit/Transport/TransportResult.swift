import Foundation

/// What to do with a batch after trying to send it.
enum TransportResult: Equatable, Sendable {
    /// The server read the batch and answered for each event.
    case answered(BatchOutcome)
    /// The server refused the whole batch (bad request, blocked, too large); sending again would not help.
    case rejected(statusCode: Int)
    /// Too many events: keep them and wait before sending anything else.
    case rateLimited(retryAfter: TimeInterval)
    /// Network failure or server error: keep them and try later.
    case retryLater(after: TimeInterval?)
}
