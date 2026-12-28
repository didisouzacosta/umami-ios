/// One item of a batch. Screens and events share the same type; the name tells them apart.
struct CollectionRequest: Codable, Hashable, Sendable {

    // MARK: - Properties

    let type: Kind

    let payload: CollectionPayload

    // MARK: - Initializer

    init(payload: CollectionPayload) {
        type = .event
        self.payload = payload
    }

    // MARK: - Types

    enum Kind: String, Codable, Sendable {
        case event
    }
}
