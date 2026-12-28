import Foundation

/// Settings passed to `Umami.start(host:websiteID:configure:)`.
public struct Options: Sendable {

    // MARK: - Privacy

    /// Whether to collect from the start. Pass the choice the app saved; `Umami.setEnabled(_:)` changes it later.
    public var isEnabled = true

    /// Defaults to `false`: the package asks the server not to store the country, region and city of the connection.
    ///
    /// With `true`, the server uses the person's real address, both for the location and to tell sessions apart. The
    /// same person is then counted again whenever the network changes.
    public var collectsLocation = false

    // MARK: - Labels

    /// Shown as the site's host in Umami. Defaults to the bundle identifier.
    public var hostname: String?

    /// Shown as the event's tag in Umami, up to 50 characters. Defaults to the app's version.
    public var tag: String?

    /// Shown as the browser in Umami, up to 20 characters. Defaults to the app's name.
    public var appName: String?

    // MARK: - Delivery

    /// How long an event waits for others before the queue is sent, in seconds.
    public var flushInterval: TimeInterval = 30

    /// How many events wait on the device; past that, the oldest is dropped.
    public var maxQueueSize = 100

    /// Whether the queue survives closing the app. With `false` it lives only in memory.
    public var persistsQueue = true

    // MARK: - Initializer

    public init() {}
}
