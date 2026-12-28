import Foundation

/// The installation id in `UserDefaults`, so it goes away with the app.
struct UserDefaultsInstallationIDStore: InstallationIDStore {

    // MARK: - Constants

    static let key = "UmamiKit.installationID"

    // MARK: - Properties

    /// `nil` for the app's own defaults.
    private let suiteName: String?

    private var defaults: UserDefaults {
        suiteName.flatMap(UserDefaults.init(suiteName:)) ?? .standard
    }

    // MARK: - Initializer

    init(suiteName: String? = nil) {
        self.suiteName = suiteName
    }

    // MARK: - InstallationIDStore

    /// Only a UUID counts, so nothing personal written there by mistake is ever sent.
    func load() -> String? {
        guard let id = defaults.string(forKey: Self.key), UUID(uuidString: id) != nil else {
            return nil
        }

        return id
    }

    func save(_ id: String) {
        defaults.set(id, forKey: Self.key)
    }

    func remove() {
        defaults.removeObject(forKey: Self.key)
    }
}
