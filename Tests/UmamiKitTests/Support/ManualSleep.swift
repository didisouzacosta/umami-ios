import Foundation

/// Stands in for `Task.sleep`: records what was asked and only wakes up when the test says so.
actor ManualSleep {

    // MARK: - Properties

    /// Every delay asked for, in order.
    private(set) var delays: [TimeInterval] = []

    private var sleeping: [UUID: CheckedContinuation<Void, any Error>] = [:]

    private var cancelled: Set<UUID> = []

    private var waiters: [CheckedContinuation<Void, Never>] = []

    // MARK: - Methods

    func sleep(_ delay: TimeInterval) async throws {
        let id = UUID()

        try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                start(continuation, id: id, delay: delay)
            }
        } onCancel: {
            Task {
                await self.cancel(id)
            }
        }
    }

    /// Waits until at least `count` sleeps were asked for.
    func waitForSleeps(_ count: Int) async {
        while delays.count < count {
            await withCheckedContinuation { waiters.append($0) }
        }
    }

    /// Ends every sleep in course.
    func wake() {
        sleeping.values.forEach { $0.resume() }
        sleeping.removeAll()
    }

    // MARK: - Private Methods

    private func start(_ continuation: CheckedContinuation<Void, any Error>, id: UUID, delay: TimeInterval) {
        delays.append(delay)
        waiters.forEach { $0.resume() }
        waiters.removeAll()

        if cancelled.remove(id) != nil {
            continuation.resume(throwing: CancellationError())
        } else {
            sleeping[id] = continuation
        }
    }

    private func cancel(_ id: UUID) {
        if let continuation = sleeping.removeValue(forKey: id) {
            continuation.resume(throwing: CancellationError())
        } else {
            cancelled.insert(id)
        }
    }
}
