import Foundation
import Testing
@testable import UmamiKit

@Suite("Queue file")
struct FileEventQueueStoreTests {

    // MARK: - Round trip

    @Test("reads back what it saved, with the attempts")
    func roundTrip() async throws {
        try await withTemporaryDirectory { directory in
            let store = FileEventQueueStore(directory: directory.appendingPathComponent("new", isDirectory: true))
            let payload = try Samples.builder().event(
                name: "purchase",
                data: ["plan": "pro", "first": true, "price": 0.5],
                at: Samples.date,
                installationID: Samples.installationID
            )
            let events = [QueuedEvent(payload: payload, attempts: 2)]

            try store.save(events)

            #expect(try store.load() == events)
        }
    }

    @Test("nothing saved is an empty queue")
    func missing() async throws {
        try await withTemporaryDirectory { directory in
            let events = try FileEventQueueStore(directory: directory).load()

            #expect(events.isEmpty)
        }
    }

    @Test("saving an empty queue, or erasing it, leaves no file behind")
    func erase() async throws {
        try await withTemporaryDirectory { directory in
            let store = FileEventQueueStore(directory: directory)

            try store.save([QueuedEvent(payload: Samples.payload())])
            try store.save([])

            #expect(!FileManager.default.fileExists(atPath: store.file.path))

            try store.save([QueuedEvent(payload: Samples.payload())])
            store.removeAll()

            #expect(!FileManager.default.fileExists(atPath: store.file.path))
        }
    }

    // MARK: - Recovery

    @Test("a damaged file is an empty queue that can be written again")
    func damaged() async throws {
        try await withTemporaryDirectory { directory in
            let store = FileEventQueueStore(directory: directory)

            try Data("{not json".utf8).write(to: store.file)

            #expect(try store.load().isEmpty)

            try store.save([QueuedEvent(payload: Samples.payload())])

            #expect(try store.load().count == 1)
        }
    }

    @Test("a file that is there but cannot be read is an error, not an empty queue")
    func unreadable() async throws {
        try await withTemporaryDirectory { directory in
            let store = FileEventQueueStore(directory: directory)

            try store.save([QueuedEvent(payload: Samples.payload())])
            try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: store.file.path)

            #expect(throws: CocoaError.self) {
                try store.load()
            }
        }
    }

    // MARK: - Place

    @Test("stays out of the backup")
    func backup() async throws {
        try await withTemporaryDirectory { directory in
            let folder = directory.appendingPathComponent("queue", isDirectory: true)

            try FileEventQueueStore(directory: folder).save([QueuedEvent(payload: Samples.payload())])

            let values = try URL(fileURLWithPath: folder.path).resourceValues(forKeys: [.isExcludedFromBackupKey])

            #expect(values.isExcludedFromBackup == true)
        }
    }

    @Test("on the Mac each app has its own folder")
    func defaultDirectory() {
        let path = FileEventQueueStore.defaultDirectory(bundleIdentifier: "com.example.shop").path

        #if os(macOS)
            #expect(path.hasSuffix("Application Support/com.example.shop/UmamiKit"))
        #else
            #expect(path.hasSuffix("Application Support/UmamiKit"))
        #endif
    }
}
