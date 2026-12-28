import Foundation
#if canImport(UIKit) && os(iOS)
    import UIKit
#elseif os(macOS)
    import AppKit
#endif

/// Reads what the package tells the server about the app and the device. Never the device's name or its identifiers.
@MainActor
enum DeviceContextProvider {

    // MARK: - Type Methods

    static func current(bundle: Bundle) -> DeviceContext {
        DeviceContext(
            appName: string("CFBundleDisplayName", in: bundle) ?? string("CFBundleName", in: bundle),
            appVersion: string("CFBundleShortVersionString", in: bundle),
            bundleIdentifier: bundle.bundleIdentifier,
            operatingSystem: operatingSystem(),
            device: device(),
            screen: screen(),
            language: Locale.preferredLanguages.first
        )
    }

    // MARK: - Private Methods

    private static func string(_ key: String, in bundle: Bundle) -> String? {
        bundle.object(forInfoDictionaryKey: key) as? String
    }

    private static func operatingSystem() -> String {
        let version = ProcessInfo.processInfo.operatingSystemVersion

        #if os(macOS)
            let name = "macOS"
        #else
            let name = "iOS"
        #endif

        return "\(name) \(version.majorVersion).\(version.minorVersion)"
    }

    private static func device() -> String {
        #if canImport(UIKit) && os(iOS)
            switch UIDevice.current.userInterfaceIdiom {
            case .pad: "tablet"
            case .mac: "desktop"
            default: "mobile"
            }
        #else
            "desktop"
        #endif
    }

    /// In points. On iOS it is the size with the device upright, so turning it does not look like another screen.
    private static func screen() -> String? {
        #if canImport(UIKit) && os(iOS)
            let size = UIScreen.main.fixedCoordinateSpace.bounds.size
        #elseif os(macOS)
            guard let size = NSScreen.main?.frame.size else {
                return nil
            }

        #endif

        return "\(Int(size.width))x\(Int(size.height))"
    }
}
