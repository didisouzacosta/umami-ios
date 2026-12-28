/// Keeps the queue between launches.
protocol EventQueueStore: Sendable {

    // MARK: - Methods

    /// Empty when nothing was saved or what was saved is damaged. Throws when it is there but cannot be read yet, as
    /// before the first unlock of the device; saving then would erase it.
    func load() throws -> [QueuedEvent]

    func save(_ events: [QueuedEvent]) throws

    func removeAll()
}
