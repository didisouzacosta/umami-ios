/// What the server did with each event of a batch, by position. Events in neither set were stored.
struct BatchOutcome: Equatable, Sendable {

    // MARK: - Properties

    /// Refused for good: sending again would not help.
    var refused: Set<Int> = []

    /// The server failed to store them: worth sending again.
    var failed: Set<Int> = []

    /// The server answered 200 but stored nothing, which is what its bot filter does.
    var wasIgnored = false

    // MARK: - Methods

    /// Whether the server stored at least one event of a batch of `count`. When it stored none, what failed says
    /// nothing
    /// about the events: its database may be down, and it still answers 200, with a 500 for each event.
    func storedSome(of count: Int) -> Bool {
        !wasIgnored && refused.count + failed.count < count
    }
}
