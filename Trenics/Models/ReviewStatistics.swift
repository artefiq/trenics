import Foundation

// MARK: - Reviews

nonisolated enum ReviewSentiment: String, CaseIterable, Sendable, Codable {
    case positive, neutral, negative

    /// English, for the facts handed to the on-device model.
    var label: String { rawValue.capitalized }

    /// What the UI shows.
    var displayName: LocalizedStringResource {
        switch self {
        case .positive: "Positive"
        case .neutral: "Neutral"
        case .negative: "Negative"
        }
    }

    /// Star-based fallback for when on-device classification is unavailable.
    static func fromRating(_ rating: Int) -> ReviewSentiment {
        switch rating {
        case 4...5: return .positive
        case 3: return .neutral
        default: return .negative
        }
    }
}

nonisolated struct RatingBucket: Identifiable, Sendable, Equatable {
    var id: Int { stars }
    let stars: Int
    let count: Int
}

nonisolated enum ReviewStatistics {
    static func average(_ reviews: [CustomerReview]) -> Double {
        guard !reviews.isEmpty else { return 0 }
        let sum = reviews.reduce(0) { $0 + $1.attributes.rating }
        return Double(sum) / Double(reviews.count)
    }

    static func histogram(_ reviews: [CustomerReview]) -> [RatingBucket] {
        (1...5).reversed().map { stars in
            RatingBucket(stars: stars, count: reviews.filter { $0.attributes.rating == stars }.count)
        }
    }

    static func sentimentCounts(_ reviews: [CustomerReview]) -> [ReviewSentiment: Int] {
        var counts: [ReviewSentiment: Int] = [:]
        for review in reviews {
            counts[.fromRating(review.attributes.rating), default: 0] += 1
        }
        return counts
    }

    /// Average rating and review volume per day, for the dual-axis trend chart.
    static func dailyTrend(_ reviews: [CustomerReview]) -> [(date: Date, average: Double, count: Int)] {
        var buckets: [Date: [Int]] = [:]
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .gmt
        for review in reviews {
            guard let parsed = ASCDate.parseTimestamp(review.attributes.createdDate) else { continue }
            let day = calendar.startOfDay(for: parsed)
            buckets[day, default: []].append(review.attributes.rating)
        }
        return buckets
            .map { (date: $0.key,
                    average: Double($0.value.reduce(0, +)) / Double($0.value.count),
                    count: $0.value.count) }
            .sorted { $0.date < $1.date }
    }

    static func within(_ reviews: [CustomerReview], range: AnalyticsTimeRange, now: Date = Date()) -> [CustomerReview] {
        let cutoff = range.bounds(relativeTo: now).current
        let filtered = reviews.filter {
            guard let date = ASCDate.parseTimestamp($0.attributes.createdDate) else { return false }
            return date >= cutoff
        }
        return filtered.isEmpty ? reviews : filtered
    }
}
