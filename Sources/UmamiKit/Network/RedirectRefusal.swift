import Foundation

/// Stops at a redirect instead of following it: the events only go to the address the app gave.
final class RedirectRefusal: NSObject, URLSessionTaskDelegate {

    // MARK: - URLSessionTaskDelegate

    /// `async` is what makes this the delegate's method: without it `URLSession` never calls it and follows the
    /// redirect.
    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest
    ) async -> URLRequest? { // swiftlint:disable:this async_without_await
        nil
    }
}
