import Foundation

/// Settings of the opt-in live-server tests, read from the environment (empty counts as unset).
enum LiveServerEnvironment {

    // MARK: - Constants

    static let host = value("UMAMI_HOST").flatMap(URL.init(string:))

    /// Website ID of a site made for tests on that server.
    static let websiteID = value("UMAMI_WEBSITE_ID")

    static let isAvailable = host != nil && websiteID != nil

    // MARK: - Type Methods

    private static func value(_ name: String) -> String? {
        ProcessInfo.processInfo.environment[name].flatMap { $0.isEmpty ? nil : $0 }
    }
}
