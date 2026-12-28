import Foundation
import Testing
@testable import UmamiKit

@Suite("Delivery state")
struct DeliveryStateTests {

    // MARK: - Helpers

    private let start = Samples.date

    // MARK: - Results

    @Test("an answer of the server, even a refusal, blocks nothing")
    func answered() {
        var state = DeliveryState()

        state.record(.answered(BatchOutcome()), at: start)
        state.record(.answered(BatchOutcome(refused: [0])), at: start)
        state.record(.rejected(statusCode: 400), at: start)

        #expect(state.canSend(at: start))
        #expect(state.nextAttempt == nil)
    }

    @Test("rate limiting pauses sending for Retry-After")
    func rateLimited() {
        var state = DeliveryState()

        state.record(.rateLimited(retryAfter: 120), at: start)

        #expect(!state.canSend(at: start.addingTimeInterval(119)))
        #expect(state.canSend(at: start.addingTimeInterval(120)))
    }

    @Test("failures back off 30 s, then 60 s, up to one hour")
    func backoff() {
        var state = DeliveryState()

        for expected in [30, 60, 120, 240, 480, 960, 1920, 3600, 3600] as [TimeInterval] {
            state.record(.retryLater(after: nil), at: start)

            #expect(state.nextAttempt == start.addingTimeInterval(expected))
        }
    }

    @Test("an event the server failed to store backs off too")
    func partialFailure() {
        var state = DeliveryState()

        state.record(.answered(BatchOutcome(failed: [1])), at: start)

        #expect(state.nextAttempt == start.addingTimeInterval(30))
    }

    @Test("Retry-After overrides the backoff, and success resets it")
    func retryAfterAndReset() {
        var state = DeliveryState()

        state.record(.retryLater(after: 5), at: start)

        #expect(state.nextAttempt == start.addingTimeInterval(5))

        state.record(.answered(BatchOutcome()), at: start)
        state.record(.retryLater(after: nil), at: start)

        #expect(state.nextAttempt == start.addingTimeInterval(30))
    }

    @Test("a server that asks for no wait still gets a few seconds, so the package never insists in a loop")
    func shortestWait() {
        var rateLimited = DeliveryState()
        var unavailable = DeliveryState()

        rateLimited.record(.rateLimited(retryAfter: 0), at: start)
        unavailable.record(.retryLater(after: 0), at: start)

        #expect(rateLimited.nextAttempt == start.addingTimeInterval(5))
        #expect(unavailable.nextAttempt == start.addingTimeInterval(5))
    }

    @Test("the network coming back lifts the backoff but not a wait the server asked for")
    func connectivityRestored() {
        var network = DeliveryState()
        var rateLimited = DeliveryState()
        var unavailable = DeliveryState()

        network.record(.retryLater(after: nil), at: start)
        rateLimited.record(.rateLimited(retryAfter: 600), at: start)
        network.connectivityRestored()
        rateLimited.connectivityRestored()

        unavailable.record(.retryLater(after: 600), at: start)
        unavailable.connectivityRestored()

        #expect(network.canSend(at: start))
        #expect(!rateLimited.canSend(at: start))
        #expect(!unavailable.canSend(at: start.addingTimeInterval(599)))
        #expect(unavailable.canSend(at: start.addingTimeInterval(600)))
    }
}
