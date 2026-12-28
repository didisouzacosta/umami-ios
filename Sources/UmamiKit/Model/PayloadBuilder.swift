import Foundation

/// Turns a call to the public API into the payload the server receives, refusing what the server would refuse.
struct PayloadBuilder: Sendable {

    // MARK: - Constants

    /// Reserved for documentation (RFC 5737), so it belongs to nobody. A payload with an address makes the server skip
    /// the location of the connection, and this one has no location of its own.
    static let neutralAddress = "192.0.2.1"

    // MARK: - Properties

    private let websiteID: String

    private let hostname: String?

    private let tag: String?

    private let appName: String?

    private let address: String?

    private let context: DeviceContext

    // MARK: - Initializer

    init(websiteID: String, options: Options, context: DeviceContext) {
        self.websiteID = websiteID
        self.context = context
        hostname = EventValidator.hostname(options.hostname ?? context.bundleIdentifier)
        tag = EventValidator.tag(options.tag ?? context.appVersion)
        appName = EventValidator.label(options.appName ?? context.appName, limit: FieldLimit.browser)
        address = options.collectsLocation ? nil : Self.neutralAddress
    }

    // MARK: - Methods

    func event(name: String, data: EventData, at date: Date, installationID: String) throws -> CollectionPayload {
        try payload(
            name: EventValidator.name(name),
            data: EventValidator.data(data),
            at: date,
            installationID: installationID
        )
    }

    func screen(path: String, title: String?, at date: Date, installationID: String) throws -> CollectionPayload {
        try payload(
            url: EventValidator.path(path),
            title: EventValidator.label(title, limit: FieldLimit.title),
            at: date,
            installationID: installationID
        )
    }

    // MARK: - Private Methods

    private func payload(
        name: String? = nil,
        url: String? = nil,
        title: String? = nil,
        data: EventData? = nil,
        at date: Date,
        installationID: String
    ) -> CollectionPayload {
        CollectionPayload(
            website: websiteID,
            hostname: hostname,
            name: name,
            url: url,
            title: title,
            data: data,
            tag: tag,
            timestamp: Int(date.timeIntervalSince1970),
            id: installationID,
            address: address,
            browser: appName,
            operatingSystem: EventValidator.label(context.operatingSystem, limit: FieldLimit.operatingSystem),
            device: context.device,
            screen: EventValidator.label(context.screen, limit: FieldLimit.screen),
            language: EventValidator.label(context.language, limit: FieldLimit.language)
        )
    }
}
