import Foundation
import Testing
@testable import UmamiKit

@Suite("Event queue")
struct EventQueueTests {

    // MARK: - Limits

    @Test("drops the oldest event when it is full")
    func capacity() throws {
        var queue = EventQueue(capacity: 2)

        for name in ["a", "b", "c"] {
            try queue.append(Samples.payload(name: name))
        }

        #expect(queue.events.map(\.payload.name) == ["b", "c"])
    }

    @Test("a queue read from the disk respects the capacity too")
    func restoredCapacity() throws {
        let events = try ["a", "b", "c"].map { try QueuedEvent(payload: Samples.payload(name: $0)) }
        let queue = EventQueue(events, capacity: 2)

        #expect(queue.events.map(\.payload.name) == ["b", "c"])
    }

    @Test("a capacity below one still keeps one event")
    func invalidCapacity() throws {
        var queue = EventQueue(capacity: 0)

        try queue.append(Samples.payload())

        #expect(queue.events.count == 1)
    }

    @Test("forgets what is older than seven days")
    func expiration() throws {
        var queue = EventQueue(capacity: 10)

        let week: TimeInterval = 7 * 24 * 60 * 60

        try queue.append(Samples.payload(name: "old", at: Samples.date))
        try queue.append(Samples.payload(name: "new", at: Samples.date.addingTimeInterval(60)))

        let droppedAtTheLimit = queue.removeExpired(at: Samples.date.addingTimeInterval(week))
        let droppedAfterIt = queue.removeExpired(at: Samples.date.addingTimeInterval(week + 1))

        #expect(!droppedAtTheLimit)
        #expect(droppedAfterIt)
        #expect(queue.events.map(\.payload.name) == ["new"])
    }

    // MARK: - Delivery

    @Test("removes only the events that were sent")
    func remove() throws {
        var queue = EventQueue(capacity: 10)

        for name in ["a", "b", "c"] {
            try queue.append(Samples.payload(name: name))
        }

        queue.remove(Array(queue.first(2)))

        #expect(queue.events.map(\.payload.name) == ["c"])
    }

    @Test("an event the server fails to store five times is dropped, so it does not block the others")
    func attempts() throws {
        var queue = EventQueue(capacity: 10)

        try queue.append(Samples.payload())

        for _ in 1...4 {
            queue.recordFailure(of: queue.events)
        }

        #expect(queue.events.count == 1)

        queue.recordFailure(of: queue.events)

        #expect(queue.events.isEmpty)
    }
}
