import Foundation

/// The collection route of a Umami server.
struct Endpoint: Hashable, Sendable {

    // MARK: - Constants

    private static let localHosts: Set<String> = ["localhost", "127.0.0.1", "::1", "[::1]"]

    // MARK: - Properties

    let url: URL

    // MARK: - Initializer

    /// - Parameter host: the server's address, with its base path if it has one.
    init(host: URL) throws {
        guard
            var components = URLComponents(url: host, resolvingAgainstBaseURL: true),

            let scheme = components.scheme?.lowercased(),
            let name = components.host?.lowercased(),
            !name.isEmpty,
            scheme == "https" || (scheme == "http" && Self.localHosts.contains(name))
        else {
            throw EndpointError.insecureOrInvalidHost
        }

        guard components.user == nil, components.password == nil else {
            throw EndpointError.credentialsInHost
        }

        let basePath = components.path.hasSuffix("/") ? String(components.path.dropLast()) : components.path

        components.scheme = scheme
        components.path = basePath + "/api/batch"
        components.query = nil
        components.fragment = nil

        guard let url = components.url else {
            throw EndpointError.insecureOrInvalidHost
        }

        self.url = url
    }
}
