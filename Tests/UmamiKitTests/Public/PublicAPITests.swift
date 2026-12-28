import Foundation
import Testing
import UmamiKit

/// Uses only what an app sees (no `@testable`).
@Suite("Public API")
struct PublicAPITests {

    // MARK: - Injection

    @Test("an app can put its own tracker in the place of the package")
    @MainActor
    func injection() async {
        let spy = SpyTracker()
        let tracker: any UmamiTracking = spy

        tracker.track("open")
        tracker.track("purchase", data: ["plan": "pro"])
        tracker.trackScreen("/home")
        tracker.setEnabled(false)
        await tracker.flush()

        #expect(spy.log == ["open 0", "purchase 1", "/home", "enabled false", "flush"])
    }

    // MARK: - Before the start

    @Test("without a start, every call returns and nothing happens")
    func withoutStart() async {
        let tracker = UmamiTracker()

        tracker.track("open")
        tracker.trackScreen("/home", title: "Home")
        await tracker.flush()
        await Umami.flush()
    }

    // MARK: - Doubles

    @MainActor
    private final class SpyTracker: UmamiTracking {

        // MARK: - Properties

        private(set) var log: [String] = []

        // MARK: - UmamiTracking

        nonisolated func track(_ name: String, data: EventData) {
            add("\(name) \(data.values.count)")
        }

        nonisolated func trackScreen(_ path: String, title: String?) {
            add(path)
        }

        nonisolated func setEnabled(_ isEnabled: Bool) {
            add("enabled \(isEnabled)")
        }

        nonisolated func reset() {
            add("reset")
        }

        func flush() {
            log.append("flush")
        }

        // MARK: - Private Methods

        nonisolated private func add(_ line: String) {
            MainActor.assumeIsolated { log.append(line) }
        }
    }
}
