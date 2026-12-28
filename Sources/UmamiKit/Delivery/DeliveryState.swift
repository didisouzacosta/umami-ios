import Foundation

/// When the package may send: respects the server's rate limit and backs off after failures (30 s, 60 s, 120 s… up to
/// one hour).
struct DeliveryState: Sendable {

    // MARK: - Constants

    static let initialBackoff: TimeInterval = 30

    static let maxBackoff: TimeInterval = 3600

    /// The shortest wait, even when the server asks for none.
    static let minDelay: TimeInterval = 5

    // MARK: - Properties

    private var rateLimitedUntil: Date?

    private var backoffUntil: Date?

    private var failures = 0

    /// When sending may resume, or `nil` when nothing blocks it.
    var nextAttempt: Date? {
        [rateLimitedUntil, backoffUntil].compactMap(\.self).max()
    }

    // MARK: - Methods

    func canSend(at date: Date) -> Bool {
        nextAttempt.map { date >= $0 } ?? true
    }

    mutating func record(_ result: TransportResult, at date: Date) {
        switch result {
        case let .answered(outcome) where !outcome.failed.isEmpty:
            backOff(for: nil, at: date)

        case .answered, .rejected:
            failures = 0
            backoffUntil = nil
            rateLimitedUntil = nil

        case let .rateLimited(retryAfter):
            rateLimitedUntil = date.addingTimeInterval(max(Self.minDelay, retryAfter))

        case let .retryLater(after):
            backOff(for: after, at: date)
        }
    }

    /// The network came back: try again now instead of waiting. The rate limit still applies.
    mutating func connectivityRestored() {
        backoffUntil = nil
    }

    // MARK: - Private Methods

    private mutating func backOff(for delay: TimeInterval?, at date: Date) {
        let exponent = Double(min(failures, 16))
        let backoff = min(Self.maxBackoff, Self.initialBackoff * pow(2, exponent))

        failures += 1
        backoffUntil = date.addingTimeInterval(max(Self.minDelay, delay ?? backoff))
    }
}
