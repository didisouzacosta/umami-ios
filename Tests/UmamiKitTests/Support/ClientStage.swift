import Foundation
@testable import UmamiKit

/// A `UmamiClient` over real storage in a temporary folder, with the clock, the timer and the network in the test's
/// hands.
struct ClientStage {

    // MARK: - Properties

    let queueStore: FileEventQueueStore

    let ids = TestInstallationIDStore()

    let clock = TestClock()

    let sleep = ManualSleep()

    // MARK: - Type Methods

    static func run(_ body: (ClientStage) async throws -> Void) async throws {
        try await withTemporaryDirectory { directory in
            let stage = ClientStage(queueStore: FileEventQueueStore(directory: directory))

            defer {
                stage.ids.removeSuite()
            }

            try await body(stage)
        }
    }

    // MARK: - Methods

    /// Each call is a new launch of the app over the same storage.
    func launch(
        _ http: any HTTPClient,
        configure: (inout Options) -> Void = { _ in }
    ) throws -> UmamiClient {
        var options = Options()

        configure(&options)

        return try UmamiClient(
            configuration: Configuration(
                host: Samples.host ?? URL(fileURLWithPath: "/"),
                websiteID: Samples.websiteID,
                options: options
            ),
            context: Samples.context,
            httpClient: http,
            queueStore: queueStore,
            installationIDs: ids,
            now: clock.now,
            sleep: { [sleep] in try await sleep.sleep($0) }
        )
    }

    /// Without it, reading the file fails as it does before the first unlock of the iPhone.
    func setQueueReadable(_ isReadable: Bool) throws {
        try FileManager.default.setAttributes(
            [.posixPermissions: isReadable ? 0o600 : 0],
            ofItemAtPath: queueStore.file.path
        )
    }

    func track(_ names: String..., on client: UmamiClient) async {
        for name in names {
            await client.track(name, data: [:], at: clock.now())
        }
    }
}
