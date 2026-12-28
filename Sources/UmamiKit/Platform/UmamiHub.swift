import Foundation

/// Turns the synchronous public API into ordered work for the client.
///
/// Calls go into an `AsyncStream` (in order, never blocking the caller) and a single task handles them one by one. No
/// command waits for the network. The app has exactly one hub, inside `Umami`; tests create their own.
final class UmamiHub: Sendable {

    // MARK: - Types

    typealias ClientFactory = @Sendable (
        _ configuration: Configuration,
        _ queueStore: any EventQueueStore,
        _ installationIDs: any InstallationIDStore
    ) async -> UmamiClient

    // MARK: - Properties

    private let commands: AsyncStream<UmamiCommand>.Continuation

    // MARK: - Initializer

    /// - Parameters:
    ///   - queueStore: also erased by a `setEnabled(false)` that comes before the start.
    ///   - installationIDs: the same.
    ///   - observesSystem: watches the network and the app's life to send the queue (off in tests).
    init(
        queueStore: any EventQueueStore,
        installationIDs: any InstallationIDStore,
        observesSystem: Bool = true,
        makeClient: @escaping ClientFactory
    ) {
        let (stream, commands) = AsyncStream.makeStream(of: UmamiCommand.self)

        self.commands = commands

        Task {
            var loop = CommandLoop(
                queueStore: queueStore,
                installationIDs: installationIDs,
                makeClient: makeClient,
                didStart: { observesSystem ? Self.observeSystem(commands) : () }
            )

            for await command in stream {
                await loop.handle(command)
            }
        }
    }

    // MARK: - Type Methods

    /// Sends the queue when the network comes back and when the app goes to or returns from the background (or, on
    /// macOS, quits). Lasts as long as the process.
    private static func observeSystem(_ commands: AsyncStream<UmamiCommand>.Continuation) {
        Task {
            var wasOnline = true

            for await isOnline in ConnectivityMonitor.updates() {
                if isOnline, !wasOnline {
                    commands.yield(.connectivityRestored)
                }

                wasOnline = isOnline
            }
        }

        LifecycleObserver.observe(
            .live,
            flush: {
                await withCheckedContinuation { continuation in
                    _ = commands.yield(.flush(continuation))
                }
            },
            triggerFlush: {
                commands.yield(.triggerFlush)
            }
        )
    }

    // MARK: - Methods

    func send(_ command: UmamiCommand) {
        commands.yield(command)
    }

    // MARK: - Deinitializer

    deinit {
        commands.finish()
    }
}
