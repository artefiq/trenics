import Foundation
import Testing
@testable import Trenics

@Suite struct RetryPolicyTests {
    private let policy = RetryPolicy.standard

    @Test func retriesRateLimitsAndServerErrors() {
        #expect(policy.shouldRetry(status: 429, method: "GET"))
        #expect(policy.shouldRetry(status: 500, method: "GET"))
        #expect(policy.shouldRetry(status: 503, method: "GET"))
    }

    @Test func doesNotRetryClientErrors() {
        for status in [400, 401, 403, 404, 409] {
            #expect(!policy.shouldRetry(status: status, method: "GET"))
        }
    }

    @Test func retriesAPostOnlyWhenRateLimited() {
        #expect(policy.shouldRetry(status: 429, method: "POST"))
        #expect(!policy.shouldRetry(status: 500, method: "POST"))
    }

    @Test func backoffDoublesAndStopsAfterThreeRetries() {
        #expect(policy.delay(beforeRetry: 1, retryAfter: nil) == 1)
        #expect(policy.delay(beforeRetry: 2, retryAfter: nil) == 2)
        #expect(policy.delay(beforeRetry: 3, retryAfter: nil) == 4)
        #expect(policy.delay(beforeRetry: 4, retryAfter: nil) == nil)
    }

    @Test func retryAfterInSecondsWins() {
        #expect(policy.delay(beforeRetry: 1, retryAfter: "12") == 12)
    }

    @Test func retryAfterAsADateWins() {
        let now = Fixture.now // 2026-11-30 12:00:00 UTC
        #expect(policy.delay(beforeRetry: 1, retryAfter: "Mon, 30 Nov 2026 12:00:30 GMT", now: now) == 30)
    }

    @Test func retryAfterInThePastMeansNow() {
        #expect(RetryPolicy.parseRetryAfter("Mon, 30 Nov 2026 11:00:00 GMT", now: Fixture.now) == 0)
    }

    @Test func unreadableRetryAfterFallsBackToBackoff() {
        #expect(policy.delay(beforeRetry: 2, retryAfter: "soon") == 2)
    }

    @Test func noWaitIsLongerThanTheCap() {
        #expect(policy.delay(beforeRetry: 1, retryAfter: "3600") == policy.maxDelay)
    }
}

@Suite struct TokenCacheTests {
    private func cache() throws -> TokenCache {
        TokenCache(issuerId: "i", keyId: "k", privateKeyPEM: try Fixture.testKeyPEM())
    }

    @Test func reusesATokenUntilShortlyBeforeItExpires() throws {
        let cache = try cache()
        let first = try cache.token(now: Fixture.now)
        let laterSame = try cache.token(now: Fixture.now.addingTimeInterval(17 * 60))
        #expect(first == laterSame)
        #expect(cache.signCount == 1)
    }

    @Test func signsANewTokenInTheLastMinute() throws {
        let cache = try cache()
        let first = try cache.token(now: Fixture.now)
        let renewed = try cache.token(now: Fixture.now.addingTimeInterval(18 * 60 + 1))
        #expect(first != renewed)
        #expect(cache.signCount == 2)
    }

    @Test func invalidateForcesANewToken() throws {
        let cache = try cache()
        _ = try cache.token(now: Fixture.now)
        cache.invalidate()
        _ = try cache.token(now: Fixture.now)
        #expect(cache.signCount == 2)
    }

    @Test func badKeyThrowsAndCachesNothing() {
        let cache = TokenCache(issuerId: "i", keyId: "k", privateKeyPEM: "nope")
        #expect(throws: JWTError.invalidKey) { try cache.token() }
        #expect(cache.signCount == 0)
    }
}

@Suite struct RequestLimiterTests {
    @Test func waitersRunInOrderAsSlotsFree() async {
        let limiter = RequestLimiter(limit: 1)
        await limiter.acquire()
        var order: [Int] = []

        let first = Task { await limiter.acquire(); order.append(1); limiter.release() }
        let second = Task { await limiter.acquire(); order.append(2); limiter.release() }
        await Task.yield()
        #expect(order.isEmpty)

        limiter.release()
        await first.value
        await second.value
        #expect(order == [1, 2])
        #expect(limiter.inFlight == 0)
    }

    @Test func throwingBodyStillFreesItsSlot() async {
        struct Boom: Error {}
        let limiter = RequestLimiter(limit: 1)
        _ = try? await limiter.run { throw Boom() }
        #expect(limiter.inFlight == 0)
    }
}

@Suite struct UserFacingErrorTests {
    @Test(arguments: [401, 403])
    func rejectedKey(status: Int) {
        let error = UserFacingError(APIError.httpError(status, #"{"errors":[]}"#))
        #expect(error.message == UserFacingError.keyRejected)
        #expect(error.details?.contains("HTTP \(status)") == true)
    }

    @Test func rateLimited() {
        #expect(UserFacingError(APIError.httpError(429, "")).message == UserFacingError.rateLimited)
    }

    @Test func offline() {
        let error = UserFacingError(URLError(.notConnectedToInternet))
        #expect(error.message == UserFacingError.offline)
        #expect(error.details != nil)
    }

    @Test func timedOut() {
        #expect(UserFacingError(URLError(.timedOut)).message == UserFacingError.timedOut)
    }

    @Test func badKey() {
        #expect(UserFacingError(JWTError.invalidKey).message == UserFacingError.badKey)
    }

    @Test func serverError() {
        #expect(UserFacingError(APIError.httpError(502, "")).message == UserFacingError.serverError)
    }

    @Test func appErrorsKeepTheirOwnWordingWithoutDetails() {
        let error = UserFacingError(AnalyticsError.credentialsIncomplete)
        #expect(error.message == AnalyticsError.credentialsIncomplete.errorDescription)
        #expect(error.details == nil)
    }

    @Test func connectionProblemsAreTold() {
        #expect(UserFacingError.isConnectionProblem(URLError(.notConnectedToInternet)))
        #expect(UserFacingError.isConnectionProblem(APIError.httpError(429, "")))
        #expect(UserFacingError.isConnectionProblem(APIError.httpError(401, "")))
        #expect(!UserFacingError.isConnectionProblem(APIError.httpError(404, "")))
        #expect(!UserFacingError.isConnectionProblem(AnalyticsError.credentialsIncomplete))
    }

    @Test func duplicatesAreDroppedInOrder() {
        let a = UserFacingError(message: "a"), b = UserFacingError(message: "b")
        #expect([a, b, a].removingDuplicates() == [a, b])
    }
}
