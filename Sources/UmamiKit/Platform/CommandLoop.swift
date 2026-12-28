import Foundation

/// Handles the commands of the hub, one at a time, before and after the start.
struct CommandLoop {

    // MARK: - Properties

    let queueStore: any EventQueueStore

    let installationIDs: any InstallationIDStore

    let makeClient: UmamiHub.ClientFactory

    /// Called once, after the first valid start.
    let didStart: @Sendable () -> Void

    private var client: UmamiClient?

    /// What the app chose before the start; it wins over the option.
    private var earlyChoice: Bool?

    // MARK: - Initializer

    init(
        queueStore: any EventQueueStore,
        installationIDs: any InstallationIDStore,
        makeClient: @escaping UmamiHub.ClientFactory,
        didStart: @escaping @Sendable () -> Void
    ) {
        self.queueStore = queueStore
        self.installationIDs = installationIDs
        self.makeClient = makeClient
        self.didStart = didStart
    }

    // MARK: - Methods

    mutating func handle(_ command: UmamiCommand) async {
        if case let .start(host, websiteID, options) = command {
            await start(host: host, websiteID: websiteID, options: options)
        } else if let client {
            await forward(command, to: client)
        } else {
            handleBeforeStart(command)
        }
    }

    // MARK: - Private Methods

    private mutating func start(host: URL, websiteID: String, options: Options) async {
        guard client == nil else {
            Log.sdk.warning("Umami.start was called more than once; the first call is kept.")
            return
        }

        var options = options

        options.isEnabled = earlyChoice ?? options.isEnabled

        do {
            let configuration = try Configuration(host: host, websiteID: websiteID, options: options)
            let client = await makeClient(configuration, queueStore, installationIDs)

            self.client = client
            await client.triggerFlush()
            didStart()
        } catch {
            Log.sdk.error("Umami.start failed and nothing is collected: \(String(describing: error), privacy: .public)")
        }
    }

    private func forward(_ command: UmamiCommand, to client: UmamiClient) async {
        switch command {
        case let .track(name, data, date):
            await client.track(name, data: data, at: date)

        case let .trackScreen(path, title, date):
            await client.trackScreen(path, title: title, at: date)

        case let .setEnabled(isEnabled):
            await client.setEnabled(isEnabled)

        case .reset:
            await client.reset()

        case .triggerFlush:
            await client.triggerFlush()

        case .connectivityRestored:
            await client.connectivityRestored()

        case let .flush(done):
            // Apart from the loop: the next commands do not wait for the network.
            Task {
                await client.flush()
                done.resume()
            }

        case let .barrier(done):
            done.resume()

        case .start:
            return
        }
    }

    /// Nothing is collected yet, but what the app decides about privacy already counts.
    private mutating func handleBeforeStart(_ command: UmamiCommand) {
        switch command {
        case let .setEnabled(isEnabled):
            earlyChoice = isEnabled

            if !isEnabled {
                queueStore.removeAll()
                installationIDs.remove()
            }

        case .reset:
            installationIDs.remove()

        case let .flush(done), let .barrier(done):
            done.resume()

        case .start, .track, .trackScreen, .triggerFlush, .connectivityRestored:
            return
        }
    }
}
