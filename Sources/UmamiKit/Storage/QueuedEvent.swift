import Foundation

/// An event waiting on the device, with its own identity: two equal events are still two events.
struct QueuedEvent: Codable, Hashable, Identifiable, Sendable {

    // MARK: - Properties

    let id: UUID

    let payload: CollectionPayload

    /// How many times the server stored other events of the same batch but not this one.
    var attempts: Int

    // MARK: - Initializer

    init(id: UUID = UUID(), payload: CollectionPayload, attempts: Int = 0) {
        self.id = id
        self.payload = payload
        self.attempts = attempts
    }
}
