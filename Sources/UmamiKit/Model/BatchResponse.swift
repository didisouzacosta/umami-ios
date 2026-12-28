/// What `/api/batch` answers. Every field is optional, so a server update does not make the package send again what
/// was already stored.
struct BatchResponse: Decodable, Equatable, Sendable {

    // MARK: - Properties

    /// The items that failed, by position in the request.
    let details: [Detail]?

    /// Session token of the first item stored. The package does not use it, but without it nothing was stored.
    let cache: String?

    // MARK: - Types

    struct Detail: Decodable, Equatable, Sendable {
        let index: Int?
        let response: Response?
    }

    struct Response: Decodable, Equatable, Sendable {
        let error: Failure?
    }

    struct Failure: Decodable, Equatable, Sendable {
        let status: Int?
    }
}
