import Foundation

/// Applies the server's rules before an event is queued, because the server refuses the whole event otherwise.
///
/// What identifies an event (its name, its keys, its path) is refused when it does not fit; texts are cut.
enum EventValidator {

    // MARK: - Constants

    /// The server refuses names and tags that start like a spreadsheet formula.
    private static let formulaTriggers: Set<Character> = ["=", "+", "-", "@"]

    // MARK: - Events

    static func name(_ name: String) throws -> String {
        let name = clean(name)

        guard let first = name.first else {
            throw ValidationError.emptyName
        }

        guard !formulaTriggers.contains(first) else {
            throw ValidationError.forbiddenFirstCharacter
        }

        guard name.utf16.count <= FieldLimit.name else {
            throw ValidationError.nameTooLong
        }

        return name
    }

    /// `nil` when there is nothing to send.
    static func data(_ data: EventData) throws -> EventData? {
        guard !data.values.isEmpty else {
            return nil
        }

        guard data.values.count <= FieldLimit.properties else {
            throw ValidationError.tooManyProperties
        }

        var valid = EventData()

        for (key, value) in data.values {
            let name = clean(key)

            guard !name.isEmpty, name.utf16.count <= FieldLimit.key else {
                throw ValidationError.invalidKey
            }

            valid[name] = try self.value(value)
        }

        return valid
    }

    /// The path of a screen, always with one leading slash: with two, the server would read a site's address.
    static func path(_ path: String) throws -> String {
        let path = clean(path)

        guard !path.isEmpty else {
            throw ValidationError.invalidPath
        }

        let absolute = "/" + path.drop { $0 == "/" }

        guard absolute.utf16.count <= FieldLimit.path else {
            throw ValidationError.invalidPath
        }

        return absolute
    }

    // MARK: - Labels

    /// A text that only describes the event: cut to the column, `nil` when empty.
    static func label(_ text: String?, limit: Int) -> String? {
        guard let text = text.map(clean), !text.isEmpty else {
            return nil
        }

        return cut(text, to: limit)
    }

    /// `nil` when the server would refuse it.
    static func tag(_ tag: String?) -> String? {
        guard
            let tag = label(tag, limit: FieldLimit.tag), let first = tag.first,
            !formulaTriggers.contains(first)
        else {
            return nil
        }

        return tag
    }

    /// `nil` when it is not the bare name of a host.
    static func hostname(_ hostname: String?) -> String? {
        guard
            let hostname = hostname.map(clean),
            !hostname.isEmpty,
            hostname.utf16.count <= FieldLimit.hostname,
            let components = URLComponents(string: "https://\(hostname)"),
            components.host == hostname,
            !endsInNumber(hostname) || isIPv4(hostname)
        else {
            return nil
        }

        return hostname
    }

    // MARK: - Private Methods

    /// Whether the server reads the host as an IPv4 address, as the URL standard does when the last label is a number.
    /// `com.company.360` is a valid bundle id, but not a valid address.
    private static func endsInNumber(_ hostname: String) -> Bool {
        let name = hostname.hasSuffix(".") ? hostname.dropLast() : hostname[...]
        let label = name.split(separator: ".", omittingEmptySubsequences: false).last?.lowercased() ?? ""

        if label.hasPrefix("0x") {
            return label.dropFirst(2).allSatisfy { $0.isASCII && $0.isHexDigit }
        }

        return !label.isEmpty && label.allSatisfy { ("0"..."9").contains($0) }
    }

    private static func isIPv4(_ hostname: String) -> Bool {
        let parts = hostname.split(separator: ".", omittingEmptySubsequences: false)

        return parts.count == 4 && parts.allSatisfy { UInt8($0).map(String.init) == String($0) }
    }

    private static func value(_ value: EventValue) throws -> EventValue {
        switch value {
        case let .string(text):
            return .string(cut(withoutNull(text), to: FieldLimit.text))

        case let .int(number):
            guard number.magnitude < UInt(FieldLimit.number) else {
                throw ValidationError.numberOutOfRange
            }

        case let .double(number):
            guard number.isFinite, abs(number) < FieldLimit.number else {
                throw ValidationError.numberOutOfRange
            }

        case .bool:
            break
        }

        return value
    }

    private static func clean(_ text: String) -> String {
        withoutNull(text).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// The database refuses the null character, and the server would answer with an error every time.
    private static func withoutNull(_ text: String) -> String {
        text.replacingOccurrences(of: "\0", with: "")
    }

    /// Cuts between characters, never inside an emoji.
    private static func cut(_ text: String, to limit: Int) -> String {
        guard text.utf16.count > limit else {
            return text
        }

        var length = 0

        return String(text.prefix { character in
            length += character.utf16.count
            return length <= limit
        })
    }
}
