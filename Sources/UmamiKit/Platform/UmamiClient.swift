import Foundation

/// Owns the queue, the installation id and the sending. Exists only after a valid `Umami.start`.
///
/// The actor is reentrant while a request is in flight, so new events are stored right away. Only one send runs at a
/// time, and it goes on until the queue is empty or something says to wait.
actor UmamiClient {

    // MARK: - Types

    typealias Sleep = @Sendable (TimeInterval) async throws -> Void

    // MARK: - Constants

    static let batchSize = 50

    /// This many events do not wait for `flushInterval`.
    static let flushThreshold = 20

    // MARK: - Dependencies

    private let configuration: Configuration

    private let payloads: PayloadBuilder

    private let transport: Transport

    private let queueStore: any EventQueueStore

    private let installationIDs: any InstallationIDStore

    private let now: @Sendable () -> Date

    private let sleep: Sleep

    // MARK: - State

    private var isEnabled: Bool

    private var queue: EventQueue

    /// Whether there is a saved queue that could not be read yet. Until it is, nothing is saved, to not erase it.
    private var needsRestore: Bool

    /// Read, or created, with the first event. Not at the start: the system can open the app before the first unlock,
    /// when the saved id cannot be read yet, and a new one would replace it.
    private var installationID: String?

    private var delivery = DeliveryState()

    private var sending: Work?

    private var timer: Work?

    // MARK: - Initializer

    init(
        configuration: Configuration,
        context: DeviceContext,
        httpClient: any HTTPClient,
        queueStore: any EventQueueStore,
        installationIDs: any InstallationIDStore,
        now: @escaping @Sendable () -> Date = Date.init,
        sleep: @escaping Sleep = { try await Task.sleep(nanoseconds: UInt64(max(0, $0) * 1_000_000_000)) }
    ) {
        let options = configuration.options

        self.configuration = configuration
        self.queueStore = queueStore
        self.installationIDs = installationIDs
        self.now = now
        self.sleep = sleep
        payloads = PayloadBuilder(websiteID: configuration.websiteID, options: options, context: context)
        transport = Transport(endpoint: configuration.endpoint, client: httpClient, now: now)
        isEnabled = options.isEnabled

        queue = EventQueue(capacity: configuration.queueCapacity)
        needsRestore = options.isEnabled && options.persistsQueue

        if needsRestore {
            do {
                try queue.restore(queueStore.load())
                needsRestore = false
            } catch {
                Log.sdk.notice("The saved queue cannot be read yet: \(error.localizedDescription, privacy: .public)")
            }
        } else {
            queueStore.removeAll()
        }

        if !options.isEnabled {
            installationIDs.remove()
        }
    }

    // MARK: - Collecting

    func track(_ name: String, data: EventData, at date: Date) {
        collect { try payloads.event(name: name, data: data, at: date, installationID: $0) }
    }

    func trackScreen(_ path: String, title: String?, at date: Date) {
        collect { try payloads.screen(path: path, title: title, at: date, installationID: $0) }
    }

    // MARK: - Privacy

    /// Turning off cancels the send in course, erases the queue and forgets the installation id.
    func setEnabled(_ isEnabled: Bool) {
        guard !isEnabled else {
            self.isEnabled = true
            return
        }

        self.isEnabled = false
        sending?.task.cancel()
        sending = nil
        stopTimer()
        queue = EventQueue(capacity: configuration.queueCapacity)
        needsRestore = false
        queueStore.removeAll()
        reset()
    }

    /// The next event starts a new installation id. What is waiting keeps the old one.
    func reset() {
        installationID = nil
        installationIDs.remove()
    }

    // MARK: - Sending

    /// Returns when the queue is empty or when the package has to wait to send the rest.
    func flush() async {
        triggerFlush()
        await sending?.task.value
    }

    /// Starts sending, unless a send is already running or the package has to wait.
    func triggerFlush() {
        guard isEnabled, sending == nil else {
            return
        }

        restoreIfNeeded()

        guard !queue.events.isEmpty, delivery.canSend(at: now()) else {
            scheduleFlush()
            return
        }

        stopTimer()

        let id = UUID()
        let task = Task {
            await sendQueue()
            finishSending(id)
        }

        sending = Work(id: id, task: task)
    }

    func connectivityRestored() {
        delivery.connectivityRestored()
        stopTimer()
        triggerFlush()
    }

    // MARK: - Private Methods

    private func collect(_ makePayload: (_ installationID: String) throws -> CollectionPayload) {
        guard isEnabled else {
            return
        }

        let savedID = installationID ?? installationIDs.load()
        let id = savedID ?? UUID().uuidString.lowercased()

        do {
            try queue.append(makePayload(id))
        } catch {
            Log.sdk.warning("Event dropped: \(String(describing: error), privacy: .public)")
            return
        }

        installationID = id

        if savedID == nil {
            installationIDs.save(id)
        }

        save()

        if queue.events.count >= min(Self.flushThreshold, queue.capacity) {
            triggerFlush()
        } else {
            scheduleFlush()
        }
    }

    private func sendQueue() async {
        while !Task.isCancelled, delivery.canSend(at: now()) {
            if queue.removeExpired(at: now()) {
                save()
            }

            let batch = queue.first(Self.batchSize)

            guard !batch.isEmpty else {
                return
            }

            do {
                let result = try await transport.send(batch.map(\.payload))

                // Turned off while waiting: the queue in memory is no longer the one this batch came from.
                guard !Task.isCancelled else {
                    return
                }

                apply(result, to: batch)
            } catch is CancellationError {
                return
            } catch {
                Log.sdk.error("A batch could not be encoded and was dropped.")
                queue.remove(batch)
                save()
            }
        }
    }

    private func apply(_ result: TransportResult, to batch: [QueuedEvent]) {
        delivery.record(result, at: now())

        switch result {
        case let .answered(outcome):
            let failed = outcome.failed.map { batch[$0] }
            let failedIDs = Set(failed.map(\.id))

            queue.remove(batch.filter { !failedIDs.contains($0.id) })

            if outcome.storedSome(of: batch.count) {
                queue.recordFailure(of: failed)
            }

            save()
            report(outcome)

        case let .rejected(statusCode):
            Log.sdk.error("The server refused the events with status \(statusCode); they were dropped.")
            queue.remove(batch)
            save()

        case .rateLimited, .retryLater:
            let wait = Int(delivery.nextAttempt?.timeIntervalSince(now()) ?? 0)

            Log.sdk.notice("\(batch.count) event(s) were not sent; the next attempt is in \(wait) s.")
        }
    }

    private func report(_ outcome: BatchOutcome) {
        if outcome.wasIgnored {
            Log.sdk.warning("The server answered but stored nothing. Its bot filter may have dropped the events.")
        }

        if !outcome.failed.isEmpty {
            Log.sdk.notice("The server failed to store \(outcome.failed.count) event(s).")
        }

        if !outcome.refused.isEmpty {
            Log.sdk.warning("The server refused \(outcome.refused.count) event(s). Check the website ID.")
        }
    }

    private func finishSending(_ id: UUID) {
        guard sending?.id == id else {
            return
        }

        sending = nil
        scheduleFlush()
    }

    /// Wakes up when sending may resume or, with nothing in the way, after `flushInterval`.
    private func scheduleFlush() {
        guard isEnabled, !queue.events.isEmpty, sending == nil, timer == nil else {
            return
        }

        let wait = delivery.nextAttempt?.timeIntervalSince(now()) ?? 0
        let delay = wait > 0 ? wait : configuration.flushInterval
        let id = UUID()
        let task = Task { [weak self, sleep] in
            do {
                try await sleep(delay)
            } catch {
                return
            }

            await self?.timerFired(id)
        }

        timer = Work(id: id, task: task)
    }

    private func timerFired(_ id: UUID) {
        guard timer?.id == id else {
            return
        }

        timer = nil
        triggerFlush()
    }

    private func stopTimer() {
        timer?.task.cancel()
        timer = nil
    }

    /// Reads the saved queue if it could not be read before. While it still cannot, the new events wait in memory.
    private func restoreIfNeeded() {
        guard needsRestore, let saved = try? queueStore.load() else {
            return
        }

        queue.restore(saved)
        needsRestore = false
    }

    private func save() {
        restoreIfNeeded()

        guard configuration.options.persistsQueue, !needsRestore else {
            return
        }

        do {
            try queueStore.save(queue.events)
        } catch {
            Log.sdk.error("The queue could not be saved: \(error.localizedDescription, privacy: .public)")
        }
    }

    // MARK: - Work

    /// A task that only its current owner may clear.
    private struct Work: Sendable {
        let id: UUID
        let task: Task<Void, Never>
    }

    // MARK: - Deinitializer

    deinit {
        timer?.task.cancel()
    }
}
