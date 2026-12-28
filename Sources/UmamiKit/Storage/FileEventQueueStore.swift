import Foundation

/// The queue in one JSON file, written atomically and kept out of the backup.
struct FileEventQueueStore: EventQueueStore {

    // MARK: - Properties

    let directory: URL

    var file: URL {
        directory.appendingPathComponent("queue.json", isDirectory: false)
    }

    // MARK: - Type Methods

    /// Application Support is private to the app on iOS and inside a sandbox. A Mac app without a sandbox shares it
    /// with every other app, so there each app gets its own folder.
    static func defaultDirectory(bundleIdentifier: String?) -> URL {
        let manager = FileManager.default
        let base = manager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? manager.temporaryDirectory

        #if os(macOS)
            let owner = bundleIdentifier ?? ProcessInfo.processInfo.processName

            return base
                .appendingPathComponent(owner, isDirectory: true)
                .appendingPathComponent("UmamiKit", isDirectory: true)
        #else
            return base.appendingPathComponent("UmamiKit", isDirectory: true)
        #endif
    }

    // MARK: - EventQueueStore

    func load() throws -> [QueuedEvent] {
        let data: Data

        do {
            data = try Data(contentsOf: file)
        } catch CocoaError.fileReadNoSuchFile {
            return []
        }

        do {
            return try JSONDecoder().decode([QueuedEvent].self, from: data)
        } catch {
            Log.sdk.warning("The saved queue is damaged and was ignored.")
            return []
        }
    }

    func save(_ events: [QueuedEvent]) throws {
        guard !events.isEmpty else {
            removeAll()
            return
        }

        try createDirectory()
        try JSONEncoder().encode(events).write(to: file, options: .atomic)
    }

    func removeAll() {
        do {
            try FileManager.default.removeItem(at: file)
        } catch CocoaError.fileNoSuchFile {
            return
        } catch {
            Log.sdk.error("The saved queue could not be erased: \(error.localizedDescription, privacy: .public)")
        }
    }

    // MARK: - Private Methods

    private func createDirectory() throws {
        guard !FileManager.default.fileExists(atPath: directory.path) else {
            return
        }

        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

        var folder = directory
        var values = URLResourceValues()

        values.isExcludedFromBackup = true
        try folder.setResourceValues(values)
    }
}
