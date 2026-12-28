/// What the package tells the server about the app and the device, read once at the start. Nothing here identifies the
/// person or the device.
struct DeviceContext: Hashable, Sendable {

    // MARK: - App

    let appName: String?

    let appVersion: String?

    let bundleIdentifier: String?

    // MARK: - Device

    /// For example `iOS 26.1`.
    let operatingSystem: String

    /// `mobile`, `tablet` or `desktop`, the words Umami uses.
    let device: String

    /// Size in points, for example `402x874`.
    let screen: String?

    /// For example `pt-BR`.
    let language: String?
}
