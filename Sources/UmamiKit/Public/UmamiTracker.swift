/// `UmamiTracking` that sends to the real `Umami`.
public struct UmamiTracker: UmamiTracking {

    // MARK: - Initializer

    public init() {}

    // MARK: - UmamiTracking

    public func track(_ name: String, data: EventData) {
        Umami.track(name, data: data)
    }

    public func trackScreen(_ path: String, title: String?) {
        Umami.trackScreen(path, title: title)
    }

    public func setEnabled(_ isEnabled: Bool) {
        Umami.setEnabled(isEnabled)
    }

    public func reset() {
        Umami.reset()
    }

    public func flush() async {
        await Umami.flush()
    }
}
