/// Why the values given to `Umami.start` cannot be used, besides the address.
enum ConfigurationError: Error, Equatable, Sendable {
    case invalidWebsiteID
}
