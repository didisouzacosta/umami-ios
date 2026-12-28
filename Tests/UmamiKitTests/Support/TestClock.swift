import Foundation

/// A clock the test moves by hand.
final class TestClock: Sendable {

    // MARK: - Properties

    private let storage: Storage

    /// The current time, as the package reads it.
    var now: @Sendable () -> Date {
        { [storage] in storage.date }
    }

    // MARK: - Initializer

    init(_ date: Date = Samples.date) {
        storage = Storage(date)
    }

    // MARK: - Methods

    func advance(by seconds: TimeInterval) {
        storage.date = storage.date.addingTimeInterval(seconds)
    }

    // MARK: - Types

    /// `@unchecked`: the only state is behind the lock. `Mutex` needs iOS 18 and macOS 15.
    private final class Storage: @unchecked Sendable {

        // MARK: - Properties

        private let lock = NSLock()

        private var value: Date

        var date: Date {
            get { lock.withLock { value } }
            set { lock.withLock { value = newValue } }
        }

        // MARK: - Initializer

        init(_ value: Date) {
            self.value = value
        }
    }
}
