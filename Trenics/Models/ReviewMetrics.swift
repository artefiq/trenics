import Foundation

struct ReviewMetrics: Sendable, Equatable {
    var total: Int = 0
    var average: Double = 0
    var histogram: [RatingBucket] = []
    var sentimentCounts: [ReviewSentiment: Int] = [:]
    var averageDelta: MetricDelta?
    var unansweredCount: Int = 0

    var hasData: Bool { total > 0 }

    static func make(_ reviews: [CustomerReview], range: AnalyticsTimeRange, now: Date = Date()) -> ReviewMetrics {
        let scoped = ReviewStatistics.within(reviews, range: range, now: now)
        var metrics = ReviewMetrics()
        metrics.total = scoped.count
        metrics.average = ReviewStatistics.average(scoped)
        metrics.histogram = ReviewStatistics.histogram(scoped)
        metrics.sentimentCounts = ReviewStatistics.sentimentCounts(scoped)

        // Compare this window's average against the equal window before it.
        let bounds = range.bounds(relativeTo: now)
        let previous = reviews.filter {
            guard let date = ASCDate.parseTimestamp($0.attributes.createdDate) else { return false }
            return date >= bounds.previous && date < bounds.current
        }
        if !previous.isEmpty {
            metrics.averageDelta = .between(
                current: metrics.average,
                previous: ReviewStatistics.average(previous)
            )
        }
        return metrics
    }

    func factSheet(appName: String, range: AnalyticsTimeRange, themes: [ReviewThemeInsight]) -> String {
        var lines = [
            "App: \(appName)",
            "Period: \(range.longLabel)",
            "Reviews: \(total)",
            String(format: "Average rating: %.2f", average)
        ]
        for bucket in histogram where bucket.count > 0 {
            lines.append("\(bucket.stars)-star reviews: \(bucket.count)")
        }
        for sentiment in ReviewSentiment.allCases {
            lines.append("\(sentiment.label) reviews: \(sentimentCounts[sentiment] ?? 0)")
        }
        if let averageDelta {
            lines.append("Average rating change vs previous period: \(averageDelta.formatted)")
        }
        if !themes.isEmpty {
            let described = themes
                .map { "\($0.theme) (\($0.reviewCount) reviews, \($0.sentiment.rawValue))" }
                .joined(separator: "; ")
            lines.append("Recurring themes: \(described)")
        }
        return lines.joined(separator: "\n")
    }
}

// MARK: - Filtering

struct ReviewFilter: Equatable {
    var stars: Int?
    var sentiment: ReviewSentiment?
    var theme: String?

    var isActive: Bool { stars != nil || sentiment != nil || theme != nil }

    func matches(_ review: CustomerReview) -> Bool {
        if let stars, review.attributes.rating != stars { return false }
        if let sentiment, ReviewSentiment.fromRating(review.attributes.rating) != sentiment { return false }
        if let theme {
            let haystack = [review.attributes.title, review.attributes.body]
                .compactMap { $0 }
                .joined(separator: " ")
            // Match on any significant word in the theme so "subscription
            // pricing" still catches a review that only says "pricing".
            let words = theme.split(separator: " ").map(String.init).filter { $0.count > 3 }
            let needles: [String] = words.isEmpty ? [theme] : words
            guard needles.contains(where: { haystack.localizedCaseInsensitiveContains($0) }) else {
                return false
            }
        }
        return true
    }
}
