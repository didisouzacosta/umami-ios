/// The `User-Agent` of every request.
///
/// It is the same for every app and version, on purpose. The server mixes it into the session, so a version here would
/// split a person in two after each update. The server also drops, with a 200, the events of anything that looks like a
/// bot to `isbot`: this exact shape passes and shorter ones do not.
enum UserAgent {

    // MARK: - Properties

    static var current: String {
        #if os(macOS)
            "UmamiKit (Apple; macOS)"
        #else
            "UmamiKit (Apple; iOS)"
        #endif
    }
}
