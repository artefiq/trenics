import Foundation

/// When to try a failed App Store Connect request again, and how long to wait
/// first.
///
/// Only 429 (rate limited) and 5xx (Apple's side) are retried. Anything else
/// in the 4xx range means the request itself is wrong, and sending it again
/// would get the same answer.
nonisolated struct RetryPolicy: Sendable, Equatable {
    /// Retries after the first attempt, so a request is sent at most
    /// `maxRetries + 1` times.
    var maxRetries = 3
    /// The wait before the first retry. Each later retry waits twice as long.
    var baseDelay: TimeInterval = 1
    /// No wait is ever longer than this, including one asked for by
    /// `Retry-After`, so a bad header can't stall a screen for an hour.
    var maxDelay: TimeInterval = 60

    static let standard = RetryPolicy()
    static let none = RetryPolicy(maxRetries: 0)

    func shouldRetry(status: Int, method: String) -> Bool {
        if status == 429 { return true }
        // A POST that failed on Apple's side may still have been applied, and
        // the only POST we send creates an analytics request: sending it twice
        // makes Apple answer 409 rather than doing anything useful.
        return (500..<600).contains(status) && method.uppercased() != "POST"
    }

    /// How long to wait before retry number `retry` (1-based), or nil when
    /// the retries are used up.
    ///
    /// - Parameter retryAfter: the response's `Retry-After` header, if any.
    ///   When it can be read, it wins over the backoff.
    func delay(beforeRetry retry: Int, retryAfter: String?, now: Date = Date()) -> TimeInterval? {
        guard retry >= 1, retry <= maxRetries else { return nil }
        if let retryAfter, let asked = Self.parseRetryAfter(retryAfter, now: now) {
            return min(asked, maxDelay)
        }
        return min(baseDelay * pow(2, Double(retry - 1)), maxDelay)
    }

    /// Reads a `Retry-After` value, which is either a number of seconds or an
    /// HTTP date. A date in the past means "now".
    static func parseRetryAfter(_ value: String, now: Date = Date()) -> TimeInterval? {
        let trimmed = value.trimmingCharacters(in: .whitespaces)
        if let seconds = TimeInterval(trimmed), seconds >= 0 {
            return seconds
        }
        if let date = httpDateFormatter.date(from: trimmed) {
            return max(0, date.timeIntervalSince(now))
        }
        return nil
    }

    private static let httpDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "EEE, dd MMM yyyy HH:mm:ss 'GMT'"
        return formatter
    }()
}
