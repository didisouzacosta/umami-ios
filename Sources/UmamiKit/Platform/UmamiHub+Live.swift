import Foundation

extension UmamiHub {

    // MARK: - Type Methods

    /// The hub of the app: real storage, network, device and lifecycle.
    static func live() -> UmamiHub {
        let directory = FileEventQueueStore.defaultDirectory(bundleIdentifier: Bundle.main.bundleIdentifier)

        return UmamiHub(
            queueStore: FileEventQueueStore(directory: directory),
            installationIDs: UserDefaultsInstallationIDStore()
        ) { configuration, queueStore, installationIDs in
            await UmamiClient(
                configuration: configuration,
                context: DeviceContextProvider.current(bundle: .main),
                httpClient: URLSessionHTTPClient(),
                queueStore: queueStore,
                installationIDs: installationIDs
            )
        }
    }
}
