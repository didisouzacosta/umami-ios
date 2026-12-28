import os

/// Package diagnostics in the system log. Never logs what an event carries.
enum Log {
    static let sdk = Logger(subsystem: "UmamiKit", category: "SDK")
}
