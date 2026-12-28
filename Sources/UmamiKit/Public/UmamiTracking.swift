/// What an app needs from the package, so its own code and tests can receive a double instead of `Umami`.
public protocol UmamiTracking: Sendable {

    // MARK: - Methods

    func track(_ name: String, data: EventData)

    func trackScreen(_ path: String, title: String?)

    func setEnabled(_ isEnabled: Bool)

    func reset()

    func flush() async
}

// MARK: - Defaults

public extension UmamiTracking {
    func track(_ name: String) {
        track(name, data: [:])
    }

    func trackScreen(_ path: String) {
        trackScreen(path, title: nil)
    }
}
