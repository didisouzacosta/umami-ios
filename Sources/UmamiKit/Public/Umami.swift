import Foundation

/// Sends the app's events to a Umami server.
///
/// Every call returns at once and never fails: a problem shows up in the system log, not in the app.
///
/// ```swift
/// Umami.start(host: URL(string: "https://umami.example.com")!, websiteID: "<website id>")
/// Umami.trackScreen("/home")
/// Umami.track("purchase", data: ["plan": "pro"])
/// ```
public enum Umami {

    // MARK: - Properties

    private static let hub = UmamiHub.live()

    // MARK: - Start

    /// Call once, when the app opens. Events tracked before it are ignored.
    ///
    /// - Parameters:
    ///   - host: the server's address. Must be `https`, except for a server on this same computer.
    ///   - websiteID: the id of the website in Umami. It is public: it only lets events in.
    ///   - configure: changes the options.
    public static func start(host: URL, websiteID: String, configure: (inout Options) -> Void = { _ in }) {
        var options = Options()

        configure(&options)
        hub.send(.start(host: host, websiteID: websiteID, options: options))
    }

    // MARK: - Events

    /// - Parameters:
    ///   - name: up to 50 characters, not starting with `=`, `+`, `-` or `@`. A longer one is dropped.
    ///   - data: up to 50 properties, without personal data. Texts are cut at 500 characters.
    public static func track(_ name: String, data: EventData = [:]) {
        hub.send(.track(name, data: data, date: Date()))
    }

    /// Counts a view, as a page of a site.
    ///
    /// - Parameter path: for example `/settings`. Without anything that identifies a person.
    public static func trackScreen(_ path: String, title: String? = nil) {
        hub.send(.trackScreen(path, title: title, date: Date()))
    }

    // MARK: - Privacy

    /// Turning off stops the send in course, erases what was waiting on the device and forgets the installation. The
    /// app is the one that saves the choice, and passes it to `Options.isEnabled` the next time it opens.
    public static func setEnabled(_ isEnabled: Bool) {
        hub.send(.setEnabled(isEnabled))
    }

    /// Makes the next events count as another person, for example after signing out.
    public static func reset() {
        hub.send(.reset)
    }

    // MARK: - Sending

    /// Sends what is waiting and returns when it is done, or when it has to wait. Not needed in normal use.
    public static func flush() async {
        await withCheckedContinuation { hub.send(.flush($0)) }
    }
}
