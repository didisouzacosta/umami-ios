import Foundation
import Testing
@testable import UmamiKit

@Suite("Retry-After")
struct RetryAfterTests {

    // MARK: - Parsing

    @Test("reads seconds and HTTP dates")
    func valid() {
        #expect(RetryAfter.seconds(from: " 60 ", now: Samples.date) == 60)
        #expect(RetryAfter.seconds(from: "Mon, 28 Dec 2026 12:01:30 GMT", now: Samples.date) == 90)
        #expect(RetryAfter.seconds(from: "Mon, 28 Dec 2026 11:00:00 GMT", now: Samples.date) == 0)
    }

    @Test("ignores anything else", arguments: [nil, "", "-5", "soon"])
    func invalid(_ value: String?) {
        #expect(RetryAfter.seconds(from: value, now: Samples.date) == nil)
    }
}
