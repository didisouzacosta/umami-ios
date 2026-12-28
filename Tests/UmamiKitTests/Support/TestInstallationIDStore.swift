import Foundation
@testable import UmamiKit

/// A `UserDefaultsInstallationIDStore` on its own suite, so tests never touch the real defaults.
struct TestInstallationIDStore: InstallationIDStore {

    // MARK: - Properties

    let suiteName = "UmamiKitTests.\(UUID().uuidString)"

    private var store: UserDefaultsInstallationIDStore {
        UserDefaultsInstallationIDStore(suiteName: suiteName)
    }

    // MARK: - InstallationIDStore

    func load() -> String? {
        store.load()
    }

    func save(_ id: String) {
        store.save(id)
    }

    func remove() {
        store.remove()
    }

    // MARK: - Methods

    func removeSuite() {
        UserDefaults().removePersistentDomain(forName: suiteName)
    }
}
