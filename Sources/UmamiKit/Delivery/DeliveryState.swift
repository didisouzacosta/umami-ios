import Foundation

/// When the package may send: respects the wait the server asks for and, without one, backs off after failures (30 s,
/// 60 s, 120 s… up to one hour).
struct DeliveryState: Sendable {

    // MARK: - Constants

    static let initialBackoff: TimeInterval = 30

    static let maxBackoff: TimeInterval = 3600

    /// The shortest wait, even when the server asks for none.
    static let minDelay: TimeInterval = 5

    // MARK: - Properties

    /// The wait the server asked for, with a 429 or a `Retry-After`.
    private var requestedUntil: Date?

    /// The package's own wait after a failure.
    private var backoffUntil: Date?

    private var failures = 0

    /// When sending may resume, or `nil` when nothing blocks it.
    var nextAttempt: Date? {
        [requestedUntil, backoffUntil].compactMap(\.self).max()
    }

    // MARK: - Methods

    func canSend(at date: Date) -> Bool {
        nextAttempt.map { date >= $0 } ?? true
    }

    mutating func record(_ result: TransportResult, at date: Date) {
        switch result {
        case let .answered(outcome) where !outcome.failed.isEmpty:
            backOff(at: date)

        case .answered, .rejected:
            failures = 0
            backoffUntil = nil
            requestedUntil = nil

        case let .rateLimited(retryAfter):
            wait(for: retryAfter, at: date)

        case let .retryLater(after?):
            failures += 1
            wait(for: after, at: date)

        case .retryLater(nil):
            backOff(at: date)
        }
    }

    /// The network came back: try again now instead of waiting. A wait the server asked for still applies.
    mutating func connectivityRestored() {
        backoffUntil = nil
    }

    // MARK: - Private Methods

    private mutating func wait(for delay: TimeInterval, at date: Date) {
        backoffUntil = nil
        requestedUntil = date.addingTimeInterval(max(Self.minDelay, delay))
    }

    private mutating func backOff(at date: Date) {
        let exponent = Double(min(failures, 16))
        let backoff = min(Self.maxBackoff, Self.initialBackoff * pow(2, exponent))

        failures += 1
        backoffUntil = date.addingTimeInterval(backoff)
    }
}
