/// Sizes of the server's columns (`FIELD_LENGTH` in Umami's `src/lib/constants.ts`), in UTF-16 units, plus two limits
/// of our own that keep a request small.
enum FieldLimit {

    // MARK: - Server

    static let name = 50

    static let tag = 50

    static let text = 500

    static let path = 500

    static let title = 500

    static let hostname = 100

    static let browser = 20

    static let operatingSystem = 20

    static let screen = 11

    static let language = 35

    /// Numbers must stay below this, in either direction.
    static let number = 1e15

    // MARK: - Package

    static let key = 100

    static let properties = 50
}
