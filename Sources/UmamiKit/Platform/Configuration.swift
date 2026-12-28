import Foundation

/// The values of `Umami.start`, checked.
struct Configuration: Sendable {

    // MARK: - Constants

    private static let maxFlushInterval: TimeInterval = 3600

    private static let maxQueueCapacity = 1000

    // MARK: - Properties

    let endpoint: Endpoint

    let websiteID: String

    let options: Options

    let flushInterval: TimeInterval

    let queueCapacity: Int

    // MARK: - Initializer

    init(host: URL, websiteID: String, options: Options) throws {
        guard let id = UUID(uuidString: websiteID.trimmingCharacters(in: .whitespacesAndNewlines)) else {
            throw ConfigurationError.invalidWebsiteID
        }

        endpoint = try Endpoint(host: host)
        self.websiteID = id.uuidString.lowercased()
        self.options = options
        flushInterval = options.flushInterval.isNaN
            ? Options().flushInterval
            : min(max(0, options.flushInterval), Self.maxFlushInterval)
        queueCapacity = min(max(1, options.maxQueueSize), Self.maxQueueCapacity)
    }
}
