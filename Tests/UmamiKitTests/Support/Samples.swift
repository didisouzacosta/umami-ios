import Foundation
@testable import UmamiKit

/// Values shared by the tests. Nothing here belongs to a real site or person.
enum Samples {

    // MARK: - Constants

    static let websiteID = "8f0c2c1e-3f0a-4c55-9b7e-0a4f2f6d1c11"

    static let installationID = "5a3b1f3e-7d0c-4a57-8a6b-2f3f6c1d9e10"

    static let host = URL(string: "https://umami.example.com")

    /// 2026-12-28 12:00:00 UTC.
    static let date = Date(timeIntervalSince1970: 1_798_459_200)

    static let context = DeviceContext(
        appName: "Shop",
        appVersion: "1.2",
        bundleIdentifier: "com.example.shop",
        operatingSystem: "iOS 26.1",
        device: "mobile",
        screen: "402x874",
        language: "pt-BR"
    )

    // MARK: - Type Methods

    static func builder(_ options: Options = Options(), context: DeviceContext = context) -> PayloadBuilder {
        PayloadBuilder(websiteID: websiteID, options: options, context: context)
    }

    static func payload(name: String = "purchase", at date: Date = date) throws -> CollectionPayload {
        try builder().event(name: name, data: [:], at: date, installationID: installationID)
    }
}
