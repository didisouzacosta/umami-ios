import Foundation
import Testing
@testable import UmamiKit

@Suite("Event data")
struct EventDataTests {

    // MARK: - Helpers

    private var encoder: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        return encoder
    }

    // MARK: - Encoding

    @Test("literals keep their types in the JSON")
    func literals() throws {
        let data: EventData = ["text": "a", "int": 3, "double": 0.5, "yes": true]
        let json = try #require(String(bytes: encoder.encode(data), encoding: .utf8))

        #expect(json == #"{"double":0.5,"int":3,"text":"a","yes":true}"#)
    }

    @Test("reads back what it wrote, without turning booleans into numbers")
    func roundTrip() throws {
        let data: EventData = ["text": "1", "one": 1, "half": 0.5, "yes": true, "no": false]
        let decoded = try JSONDecoder().decode(EventData.self, from: encoder.encode(data))

        #expect(decoded == data)
    }

    @Test("accepts values built at run time")
    func variables() {
        var data = EventData()

        data["plan"] = .string("pro")
        data["count"] = .int(2)
        data["gone"] = .bool(true)
        data["gone"] = nil

        #expect(data == ["plan": "pro", "count": 2])
    }

    @Test("a repeated key keeps the last value instead of crashing")
    func repeatedKey() {
        let data = EventData(dictionaryLiteral: ("plan", "free"), ("plan", "pro"))

        #expect(data == ["plan": "pro"])
    }
}
