/// Keeps the queue between launches.
protocol EventQueueStore: Sendable {

    // MARK: - Methods

    /// Empty when there is nothing saved or it cannot be read.
    func load() -> [QueuedEvent]

    func save(_ events: [QueuedEvent]) throws

    func removeAll()
}
