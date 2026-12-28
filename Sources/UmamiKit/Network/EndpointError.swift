/// Why the address given to `Umami.start` cannot be used.
enum EndpointError: Error, Equatable, Sendable {
    /// Not `https`, or no host. Plain `http` is accepted only for a server on the same computer.
    case insecureOrInvalidHost
    case credentialsInHost
}
