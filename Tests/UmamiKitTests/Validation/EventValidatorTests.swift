import Foundation
import Testing
@testable import UmamiKit

@Suite("Event validator")
struct EventValidatorTests {

    // MARK: - Names

    @Test("accepts names up to 50 characters and trims spaces")
    func validNames() throws {
        let longest = String(repeating: "a", count: 50)

        #expect(try EventValidator.name(" purchase \n") == "purchase")
        #expect(try EventValidator.name(longest) == longest)
        #expect(try EventValidator.name("análise concluída") == "análise concluída")
    }

    @Test("refuses an empty name, which the server would store as a screen", arguments: ["", "  ", "\n", "\0"])
    func emptyName(_ name: String) {
        #expect(throws: ValidationError.emptyName) {
            try EventValidator.name(name)
        }
    }

    @Test("refuses a long name instead of cutting it, which could merge two events")
    func longName() {
        #expect(throws: ValidationError.nameTooLong) {
            try EventValidator.name(String(repeating: "a", count: 51))
        }
    }

    @Test("refuses the first characters the server refuses", arguments: ["=sum", "+1", "-1", "@me"])
    func formulaTrigger(_ name: String) {
        #expect(throws: ValidationError.forbiddenFirstCharacter) {
            try EventValidator.name(name)
        }
    }

    // MARK: - Data

    @Test("cuts long texts and removes the null character the database refuses")
    func texts() throws {
        let data = try EventValidator.data([
            "long": .string(String(repeating: "é", count: 600)),
            "null": .string("a\0b"),
        ])

        #expect(data?["long"] == .string(String(repeating: "é", count: 500)))
        #expect(data?["null"] == .string("ab"))
    }

    @Test("counts like the server, in UTF-16 units, without breaking an emoji")
    func emoji() throws {
        let data = try EventValidator.data(["text": .string(String(repeating: "😀", count: 251))])

        #expect(data?["text"] == .string(String(repeating: "😀", count: 250)))
    }

    @Test(
        "refuses numbers the server refuses",
        arguments: [
            EventValue.int(1_000_000_000_000_000),
            .int(.min),
            .double(1e15),
            .double(-1e16),
            .double(.infinity),
            .double(.nan),
        ]
    )
    func numbers(_ value: EventValue) {
        #expect(throws: ValidationError.numberOutOfRange) {
            try EventValidator.data(["n": value])
        }
    }

    @Test("accepts the largest numbers")
    func largestNumbers() throws {
        let data: EventData = ["a": 999_999_999_999_999, "b": -999_999_999_999_999, "c": 0.0001]

        #expect(try EventValidator.data(data) == data)
    }

    @Test("refuses empty and long keys", arguments: ["", " ", String(repeating: "k", count: 101)])
    func keys(_ key: String) {
        #expect(throws: ValidationError.invalidKey) {
            try EventValidator.data(EventData([key: 1]))
        }
    }

    @Test("refuses more than 50 properties, so a request stays small")
    func tooManyProperties() {
        let values = Dictionary(uniqueKeysWithValues: (0..<51).map { ("k\($0)", EventValue.int($0)) })

        #expect(throws: ValidationError.tooManyProperties) {
            try EventValidator.data(EventData(values))
        }
    }

    // MARK: - Paths

    @Test(
        "a path always starts with one slash, so it is never read as another site",
        arguments: [
            ("/home", "/home"),
            ("home", "/home"),
            ("//evil.com/x", "/evil.com/x"),
            (" /a b ", "/a b"),
            ("/", "/")
        ]
    )
    func paths(_ path: String, _ expected: String) throws {
        #expect(try EventValidator.path(path) == expected)
    }

    @Test("a path that is a full address becomes a path, so the server does not read it as another site")
    func fullAddress() throws {
        #expect(try EventValidator.path("https://example.com/a") == "/https://example.com/a")
    }

    @Test(
        "refuses an empty path and one longer than the column",
        arguments: ["", " ", "/" + String(repeating: "a", count: 500)]
    )
    func invalidPaths(_ path: String) {
        #expect(throws: ValidationError.invalidPath) {
            try EventValidator.path(path)
        }
    }
}
