import Foundation

/// The events waiting to be sent, oldest first, within the limits of size, age and attempts.
struct EventQueue: Sendable {

    // MARK: - Constants

    static let maxAge: TimeInterval = 7 * 24 * 60 * 60

    static let maxAttempts = 5

    // MARK: - Properties

    let capacity: Int

    private(set) var events: [QueuedEvent]

    // MARK: - Initializer

    init(_ events: [QueuedEvent] = [], capacity: Int) {
        self.capacity = max(1, capacity)
        self.events = events.suffix(self.capacity)
    }

    // MARK: - Methods

    /// Puts what was saved before the events already here.
    mutating func restore(_ saved: [QueuedEvent]) {
        events = (saved + events).suffix(capacity)
    }

    /// Drops the oldest event when the queue is full.
    mutating func append(_ payload: CollectionPayload) {
        events.append(QueuedEvent(payload: payload))
        events.removeFirst(max(0, events.count - capacity))
    }

    func first(_ count: Int) -> [QueuedEvent] {
        Array(events.prefix(count))
    }

    mutating func remove(_ sent: [QueuedEvent]) {
        let ids = Set(sent.map(\.id))

        events.removeAll { ids.contains($0.id) }
    }

    /// Counts one more attempt and drops the events that used them all.
    mutating func recordFailure(of failed: [QueuedEvent]) {
        let ids = Set(failed.map(\.id))

        for index in events.indices where ids.contains(events[index].id) {
            events[index].attempts += 1
        }

        events.removeAll { $0.attempts >= Self.maxAttempts }
    }

    /// Returns whether something was dropped.
    @discardableResult
    mutating func removeExpired(at date: Date) -> Bool {
        let limit = Int(date.timeIntervalSince1970 - Self.maxAge)
        let count = events.count

        events.removeAll { $0.payload.timestamp < limit }

        return events.count < count
    }
}
