import Foundation
import Testing
@testable import Trenics

/// Runs the real client against `StubURLProtocol`. Serialized because the
/// stub's handler is shared.
@Suite(.serialized) struct AppStoreConnectClientTests {
    private typealias Response = StubURLProtocol.Response

    /// Records the waits between retries instead of sleeping through them.
    private final class Sleeps {
        var values: [TimeInterval] = []
    }

    private let sleeps = Sleeps()
    private let connection: AccountConnection

    init() throws {
        connection = AccountConnection(issuerId: "issuer-123", keyId: "KEY123", privateKeyPEM: try Fixture.testKeyPEM())
    }

    private func client() throws -> AppStoreConnectClient {
        let sleeps = self.sleeps
        return AppStoreConnectClient(
            issuerId: "issuer-123",
            keyId: "KEY123",
            privateKeyPEM: try Fixture.testKeyPEM(),
            session: StubURLProtocol.makeSession(),
            connection: connection,
            sleep: { sleeps.values.append($0) }
        )
    }

    private var requests: [StubURLProtocol.Recorded] { StubURLProtocol.requests }

    // MARK: Headers

    @Test func everyAPIRequestCarriesABearerJWT() async throws {
        let apps = try Response.json("apps_page2.json")
        StubURLProtocol.reset { _ in apps }
        _ = try await client().fetchAllApps()

        let auth = try #require(requests.first?.header("Authorization"))
        #expect(auth.hasPrefix("Bearer "))
        #expect(auth.dropFirst("Bearer ".count).split(separator: ".").count == 3)
    }

    @Test func segmentDownloadsSendNoAuthorization() async throws {
        StubURLProtocol.reset { _ in Response(body: Data("gz".utf8)) }
        let data = try await client().downloadSegment(url: "https://example.com/segment.gz?sig=abc")

        #expect(data == Data("gz".utf8))
        #expect(requests.first?.header("Authorization") == nil)
    }

    @Test func requestsTimeOutAfterThirtySeconds() async throws {
        let apps = try Response.json("apps_page2.json")
        StubURLProtocol.reset { _ in apps }
        _ = try await client().fetchAllApps()

        #expect(requests.first?.request.timeoutInterval == 30)
        #expect(AppStoreConnectClient.defaultSession.configuration.timeoutIntervalForRequest == 30)
    }

    // MARK: Pagination

    @Test func paginationFollowsNextLinks() async throws {
        let first = try Response.json("apps.json")
        let second = try Response.json("apps_page2.json")
        StubURLProtocol.reset { $0.url?.query?.contains("cursor=") == true ? second : first }

        let apps = try await client().fetchAllApps(maxPages: 10)

        #expect(requests.count == 2)
        #expect(requests[1].url.contains("cursor=Mg"))
        #expect(apps.count > 2)
    }

    @Test func paginationStopsAtMaxPages() async throws {
        let first = try Response.json("apps.json")
        StubURLProtocol.reset { _ in first }

        _ = try await client().fetchAllApps(maxPages: 1)

        #expect(requests.count == 1)
    }

    // MARK: Errors

    @Test(arguments: [401, 403, 404])
    func clientErrorsAreThrownWithStatusAndBodyAndNotRetried(status: Int) async throws {
        StubURLProtocol.reset { _ in Response(status: status, body: Data(#"{"errors":["nope"]}"#.utf8)) }

        do {
            _ = try await client().fetchAllApps()
            Issue.record("Expected an error")
        } catch APIError.httpError(let code, let body) {
            #expect(code == status)
            #expect(body.contains("nope"))
        }
        #expect(requests.count == 1)
        #expect(sleeps.values.isEmpty)
    }

    @Test func serverErrorIsRetriedThreeTimesThenThrown() async throws {
        StubURLProtocol.reset { _ in Response(status: 503, body: Data("busy".utf8)) }

        await #expect(throws: APIError.self) { try await client().fetchAllApps() }

        #expect(requests.count == 4)
        #expect(sleeps.values == [1, 2, 4])
    }

    @Test func rateLimitIsRetriedAndThenSucceeds() async throws {
        let apps = try Response.json("apps_page2.json")
        StubURLProtocol.reset { _ in
            StubURLProtocol.requests.count < 3 ? Response(status: 429) : apps
        }

        let result = try await client().fetchAllApps()

        #expect(!result.isEmpty)
        #expect(requests.count == 3)
        #expect(sleeps.values == [1, 2])
    }

    @Test func retryAfterOverridesTheBackoff() async throws {
        let apps = try Response.json("apps_page2.json")
        StubURLProtocol.reset { _ in
            StubURLProtocol.requests.count == 1 ? Response(status: 429, headers: ["Retry-After": "7"]) : apps
        }

        _ = try await client().fetchAllApps()

        #expect(sleeps.values == [7])
    }

    @Test func rateLimitThatNeverClearsThrows429() async throws {
        StubURLProtocol.reset { _ in Response(status: 429) }

        do {
            _ = try await client().fetchAllApps()
            Issue.record("Expected an error")
        } catch APIError.httpError(let code, _) {
            #expect(code == 429)
        }
        #expect(requests.count == 4)
    }

    @Test func postIsNotRetriedOnServerError() async throws {
        let empty = try Response.json("analyticsReportRequests_empty.json")
        StubURLProtocol.reset { $0.httpMethod == "POST" ? Response(status: 500) : empty }

        await #expect(throws: APIError.self) { try await client().findOrCreateOngoingRequest(appId: "1") }

        #expect(requests.filter { $0.method == "POST" }.count == 1)
    }

    @Test func undecodableBodyIsADecodingError() async throws {
        StubURLProtocol.reset { _ in Response(body: Data("not json".utf8)) }

        do {
            _ = try await client().fetchAllApps()
            Issue.record("Expected an error")
        } catch APIError.decodingError {
            // Expected.
        }
    }

    @Test func offlineSurfacesAsAURLError() async throws {
        StubURLProtocol.reset { _ in throw URLError(.notConnectedToInternet) }

        do {
            _ = try await client().fetchAllApps()
            Issue.record("Expected an error")
        } catch {
            #expect(UserFacingError(error).message == UserFacingError.offline)
        }
    }

    @Test func missingReviewResponseIsNil() async throws {
        let notFound = try Response.json("reviewResponse_404.json", status: 404)
        StubURLProtocol.reset { _ in notFound }

        #expect(try await client().fetchReviewResponse(reviewId: "r1") == nil)
    }

    // MARK: Analytics handshake

    @Test func existingOngoingRequestIsReused() async throws {
        let ongoing = try Response.json("analyticsReportRequests_ongoing.json")
        StubURLProtocol.reset { _ in ongoing }

        let id = try await client().findOrCreateOngoingRequest(appId: "1")

        #expect(id == "req-ongoing")
        #expect(requests.allSatisfy { $0.method == "GET" })
    }

    @Test func missingOngoingRequestIsCreatedWithAJSONAPIBody() async throws {
        let empty = try Response.json("analyticsReportRequests_empty.json")
        let created = Response(status: 201, body: Data("""
        {"data":{"type":"analyticsReportRequests","id":"req-new","attributes":{"accessType":"ONGOING"}}}
        """.utf8))
        StubURLProtocol.reset { $0.httpMethod == "POST" ? created : empty }

        let id = try await client().findOrCreateOngoingRequest(appId: "42")

        #expect(id == "req-new")
        let post = try #require(requests.first { $0.method == "POST" })
        #expect(post.header("Content-Type") == "application/json")
        let body = try #require(post.body)
        let json = try #require(JSONSerialization.jsonObject(with: body) as? [String: Any])
        let data = try #require(json["data"] as? [String: Any])
        #expect(data["type"] as? String == "analyticsReportRequests")
        #expect((data["attributes"] as? [String: Any])?["accessType"] as? String == "ONGOING")
        let app = (data["relationships"] as? [String: Any])?["app"] as? [String: Any]
        let appData = app?["data"] as? [String: Any]
        #expect(appData?["type"] as? String == "apps")
        #expect(appData?["id"] as? String == "42")
    }

    // MARK: Shared connection

    @Test func oneTokenIsSignedForManyRequests() async throws {
        let apps = try Response.json("apps_page2.json")
        StubURLProtocol.reset { _ in apps }
        let client = try client()

        for _ in 0..<5 { _ = try await client.fetchAllApps() }

        #expect(connection.tokens.signCount == 1)
        #expect(Set(requests.compactMap { $0.header("Authorization") }).count == 1)
    }

    @Test func rejectedTokenIsNotReused() async throws {
        let apps = try Response.json("apps_page2.json")
        StubURLProtocol.reset { _ in StubURLProtocol.requests.count == 1 ? Response(status: 401) : apps }
        let client = try client()

        _ = try? await client.fetchAllApps()
        _ = try await client.fetchAllApps()

        #expect(connection.tokens.signCount == 2)
    }

    @Test func atMostFourRequestsAreInFlight() async throws {
        let body = try Fixture.data("apps_page2.json")
        StubURLProtocol.reset { _ in Response(body: body, delay: 0.05) }
        let client = try client()

        try await withThrowingTaskGroup(of: Void.self) { group in
            for _ in 0..<10 {
                group.addTask { _ = try await client.fetchAllApps() }
            }
            try await group.waitForAll()
        }

        #expect(requests.count == 10)
        #expect(connection.limiter.peakInFlight == AccountConnection.maxConcurrentRequests)
        #expect(connection.limiter.inFlight == 0)
    }

    @Test func clientsForTheSameKeyShareAConnection() throws {
        let pem = try Fixture.testKeyPEM()
        let a = AccountConnection.shared(issuerId: "i", keyId: "k", privateKeyPEM: pem)
        let b = AccountConnection.shared(issuerId: "i", keyId: "k", privateKeyPEM: pem)
        let other = AccountConnection.shared(issuerId: "i", keyId: "k", privateKeyPEM: pem + "\n")
        #expect(a === b)
        #expect(a !== other)
    }
}
