import Foundation

/// One event or screen in the format of Umami's `/api/send` and `/api/batch`.
///
/// It is built when the event happens and stored as is, so an event sent later still says which version of the app and
/// which installation it came from.
struct CollectionPayload: Codable, Hashable, Sendable {

    // MARK: - Site

    let website: String

    let hostname: String?

    // MARK: - Event

    /// `nil` for a screen: the server stores a payload without a name as a view.
    let name: String?

    let url: String?

    let title: String?

    let data: EventData?

    let tag: String?

    /// Seconds since 1970, from the device's clock.
    let timestamp: Int

    // MARK: - Session

    /// Random id of the installation. Always sent: with the neutral address and the fixed User-Agent, it is the only
    /// thing that tells two people apart.
    let id: String

    /// Neutral address that makes the server skip the location, or `nil` to let it use the real one.
    let address: String?

    // MARK: - Device

    let browser: String?

    let operatingSystem: String?

    let device: String

    let screen: String?

    let language: String?

    // MARK: - Types

    private enum CodingKeys: String, CodingKey {
        case website, hostname, name, url, title, data, tag, timestamp, id
        case address = "ip"
        case browser
        case operatingSystem = "os"
        case device, screen, language
    }
}
