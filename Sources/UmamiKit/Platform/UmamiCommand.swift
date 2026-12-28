import Foundation

/// One call to the public API, or one event of the system, waiting for its turn.
enum UmamiCommand: Sendable {

    // MARK: - App

    case start(host: URL, websiteID: String, options: Options)
    case track(String, data: EventData, date: Date)
    case trackScreen(String, title: String?, date: Date)
    case setEnabled(Bool)
    case reset
    case flush(CheckedContinuation<Void, Never>)

    // MARK: - System

    case triggerFlush
    case connectivityRestored

    // MARK: - Tests

    /// Answers when every earlier command was handled.
    case barrier(CheckedContinuation<Void, Never>)
}
