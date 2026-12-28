import Foundation

/// Stops at a redirect instead of following it: the events only go to the address the app gave.
final class RedirectRefusal: NSObject, URLSessionTaskDelegate {

    // MARK: - URLSessionTaskDelegate

    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest
    ) async -> URLRequest? {
        nil
    }
}
