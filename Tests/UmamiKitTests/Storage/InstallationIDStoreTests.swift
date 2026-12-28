import Foundation
import Testing
@testable import UmamiKit

@Suite("Installation id")
struct InstallationIDStoreTests {

    // MARK: - Storage

    @Test("saves, reads and forgets the id")
    func lifecycle() {
        let store = TestInstallationIDStore()

        defer {
            store.removeSuite()
        }

        #expect(store.load() == nil)

        store.save(Samples.installationID)

        #expect(store.load() == Samples.installationID)

        store.remove()

        #expect(store.load() == nil)
    }

    @Test("anything that is not a UUID is ignored")
    func invalid() {
        let store = TestInstallationIDStore()

        defer {
            store.removeSuite()
        }

        store.save("ana@example.com")

        #expect(store.load() == nil)
    }
}
