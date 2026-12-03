import Foundation

/// Lets at most `limit` requests run at once; the rest wait their turn in the
/// order they asked.
///
/// One limiter is shared by every client for the same account (see
/// `AccountConnection`), so the dashboard, the app pages and the icon loader
/// together never have more than `limit` requests open against Apple.
final class RequestLimiter {
    let limit: Int
    private(set) var inFlight = 0
    private var waiters: [CheckedContinuation<Void, Never>] = []

    init(limit: Int) {
        precondition(limit > 0)
        self.limit = limit
    }

    /// The most requests that have been in flight at the same time. Tests use
    /// it to check the limit holds.
    private(set) var peakInFlight = 0

    func acquire() async {
        if inFlight < limit {
            take()
            return
        }
        // `release()` hands the slot straight to the first waiter, so the
        // count is already taken when this resumes.
        await withCheckedContinuation { waiters.append($0) }
    }

    func release() {
        if waiters.isEmpty {
            inFlight -= 1
        } else {
            waiters.removeFirst().resume()
        }
    }

    /// Runs `body` once a slot is free, and frees the slot afterwards.
    func run<T>(_ body: () async throws -> T) async throws -> T {
        await acquire()
        defer { release() }
        return try await body()
    }

    private func take() {
        inFlight += 1
        peakInFlight = max(peakInFlight, inFlight)
    }
}
