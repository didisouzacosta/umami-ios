/// What an event carries besides its name. No personal data.
///
/// ```swift
/// Umami.track("purchase", data: ["plan": "pro", "items": 3])
/// ```
public struct EventData: Hashable, Sendable {

    // MARK: - Properties

    public var values: [String: EventValue]

    // MARK: - Initializer

    public init(_ values: [String: EventValue] = [:]) {
        self.values = values
    }

    // MARK: - Subscripts

    /// `nil` removes the property.
    public subscript(key: String) -> EventValue? {
        get { values[key] }
        set { values[key] = newValue }
    }
}

// MARK: - Literals

extension EventData: ExpressibleByDictionaryLiteral {
    /// A repeated key keeps its last value.
    public init(dictionaryLiteral elements: (String, EventValue)...) {
        self.init(Dictionary(elements, uniquingKeysWith: { _, last in last }))
    }
}

// MARK: - Codable

extension EventData: Codable {
    public init(from decoder: any Decoder) throws {
        try self.init([String: EventValue](from: decoder))
    }

    public func encode(to encoder: any Encoder) throws {
        try values.encode(to: encoder)
    }
}
