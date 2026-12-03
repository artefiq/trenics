import Foundation
@testable import Trenics

/// Answers every request from a handler instead of the network, and records
/// what was sent.
///
/// The handler is global, so suites that use it must be `.serialized` and
/// call `StubURLProtocol.reset` first.
nonisolated final class StubURLProtocol: URLProtocol, @unchecked Sendable {
    struct Response {
        var status = 200
        var headers: [String: String] = [:]
        var body = Data()
        /// Answer after this long, so concurrent requests overlap.
        var delay: TimeInterval = 0

        @MainActor static func json(_ fixture: String, status: Int = 200) throws -> Response {
            Response(status: status, body: try Fixture.data(fixture))
        }
    }

    /// A recorded request, with its body read out of the stream URLSession
    /// turns it into.
    struct Recorded {
        let request: URLRequest
        let body: Data?

        var url: String { request.url?.absoluteString ?? "" }
        var method: String { request.httpMethod ?? "GET" }
        func header(_ name: String) -> String? { request.value(forHTTPHeaderField: name) }
    }

    nonisolated(unsafe) private static var handler: (URLRequest) throws -> Response = { _ in Response() }
    nonisolated(unsafe) private static var recorded: [Recorded] = []
    private static let lock = NSLock()

    /// Clears the recorded requests and sets how to answer.
    static func reset(_ handler: @escaping (URLRequest) throws -> Response) {
        lock.withLock {
            self.handler = handler
            recorded = []
        }
    }

    static var requests: [Recorded] {
        lock.withLock { recorded }
    }

    static func makeSession() -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [StubURLProtocol.self]
        return URLSession(configuration: configuration)
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        let request = self.request
        let body = request.httpBody ?? request.httpBodyStream.map(Self.read)
        let handler = Self.lock.withLock {
            Self.recorded.append(Recorded(request: request, body: body))
            return Self.handler
        }
        do {
            let response = try handler(request)
            let finish: @Sendable () -> Void = { [weak self] in
                guard let self else { return }
                let http = HTTPURLResponse(
                    url: request.url!, statusCode: response.status,
                    httpVersion: "HTTP/1.1", headerFields: response.headers
                )!
                self.client?.urlProtocol(self, didReceive: http, cacheStoragePolicy: .notAllowed)
                self.client?.urlProtocol(self, didLoad: response.body)
                self.client?.urlProtocolDidFinishLoading(self)
            }
            if response.delay > 0 {
                DispatchQueue.global().asyncAfter(deadline: .now() + response.delay, execute: finish)
            } else {
                finish()
            }
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}

    private static func read(_ stream: InputStream) -> Data {
        stream.open()
        defer { stream.close() }
        var data = Data()
        var buffer = [UInt8](repeating: 0, count: 4096)
        while stream.hasBytesAvailable {
            let count = stream.read(&buffer, maxLength: buffer.count)
            guard count > 0 else { break }
            data.append(buffer, count: count)
        }
        return data
    }
}
