/// Keeps the random id that stands for this installation.
protocol InstallationIDStore: Sendable {

    // MARK: - Methods

    func load() -> String?

    func save(_ id: String)

    func remove()
}
