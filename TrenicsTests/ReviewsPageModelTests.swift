import Foundation
import Testing
@testable import Trenics

@Suite struct ReviewsPageModelTests {
    /// Five reviews, one per star, from 14 to 20 November.
    private func fixtureReviews() throws -> [CustomerReview] {
        try JSONDecoder().decode(
            JSONAPIResponse<CustomerReview>.self,
            from: Fixture.data("customerReviews.json")
        ).data
    }

    private func review(_ id: String, rating: Int, createdDate: String) throws -> CustomerReview {
        let json = """
        {"type": "customerReviews", "id": "\(id)", "attributes": {"rating": \(rating), "createdDate": "\(createdDate)"}}
        """
        return try JSONDecoder().decode(CustomerReview.self, from: Data(json.utf8))
    }

    // MARK: Metrics

    @Test func ratingDistribution() throws {
        let metrics = ReviewMetrics.make(try fixtureReviews(), range: .month, now: Fixture.now)
        #expect(metrics.total == 5)
        #expect(metrics.average == 3)
        #expect(metrics.histogram.map(\.stars) == [5, 4, 3, 2, 1])
        #expect(metrics.histogram.map(\.count) == [1, 1, 1, 1, 1])
        #expect(metrics.sentimentCounts == [.positive: 2, .neutral: 1, .negative: 2])
        #expect(metrics.hasData)
    }

    @Test func averageDeltaComparesWithTheWindowBefore() throws {
        let reviews = try fixtureReviews() + [review("new", rating: 4, createdDate: "2026-11-29T10:00:00Z")]
        let metrics = ReviewMetrics.make(reviews, range: .week, now: Fixture.now)
        // This week: one 4★. The week before: 5, 1, 2 and 3 stars.
        #expect(metrics.total == 1)
        let delta = try #require(metrics.averageDelta)
        #expect(abs(delta.change - (4 - 2.75) / 2.75) < 0.0001)
    }

    /// Like the report series, an empty window shows the older reviews rather than nothing.
    @Test func noReviewsInRangeFallsBackToAllReviews() throws {
        let metrics = ReviewMetrics.make(try fixtureReviews(), range: .week, now: Fixture.now)
        #expect(metrics.total == 5)
        #expect(metrics.average == 3)
    }

    @Test func emptyListShowsTheEmptyState() {
        let metrics = ReviewMetrics.make([], range: .month, now: Fixture.now)
        #expect(!metrics.hasData)
        #expect(metrics.histogram.allSatisfy { $0.count == 0 })
    }

    @Test func factSheetListsThemes() throws {
        let metrics = ReviewMetrics.make(try fixtureReviews(), range: .month, now: Fixture.now)
        let theme = ReviewThemeInsight(theme: "Sync crashes", sentiment: .negative, reviewCount: 2, representativeQuote: "")
        let sheet = metrics.factSheet(appName: "Habit Garden", range: .month, themes: [theme])
        #expect(sheet.contains("Average rating: 3.00"))
        #expect(sheet.contains("1-star reviews: 1"))
        #expect(sheet.contains("Recurring themes: Sync crashes (2 reviews, negative)"))
    }

    // MARK: Filters

    private func ids(_ filter: ReviewFilter) throws -> [String] {
        try fixtureReviews().filter(filter.matches).map(\.id)
    }

    @Test func noFilterMatchesEverything() throws {
        #expect(!ReviewFilter().isActive)
        #expect(try ids(ReviewFilter()) == ["r1", "r2", "r3", "r4", "r5"])
    }

    @Test func starFilter() throws {
        #expect(try ids(ReviewFilter(stars: 2)) == ["r3"])
    }

    @Test func sentimentFilter() throws {
        #expect(try ids(ReviewFilter(sentiment: .negative)) == ["r2", "r3"])
        #expect(try ids(ReviewFilter(sentiment: .positive)) == ["r1", "r5"])
    }

    @Test func themeFilterMatchesAnySignificantWord() throws {
        // "Sync" and "crashes" are both long enough to match on their own.
        #expect(try ids(ReviewFilter(theme: "Sync crashes")) == ["r2"])
        #expect(try ids(ReviewFilter(theme: "battery crashes")) == ["r2"])
    }

    @Test func shortThemeMatchesAsAWhole() throws {
        #expect(try ids(ReviewFilter(theme: "app")) == ["r3"])
    }

    @Test func filtersCombine() throws {
        #expect(try ids(ReviewFilter(stars: 1, sentiment: .negative)) == ["r2"])
        #expect(try ids(ReviewFilter(stars: 5, sentiment: .negative)).isEmpty)
    }

    // MARK: Translation

    @Test func translatableItemsSkipEmptyText() throws {
        let theme = ReviewThemeInsight(theme: "Sync", sentiment: .negative, reviewCount: 2, representativeQuote: "")
        let items = ReviewTranslationIDs.items(themes: [theme], reviews: try fixtureReviews())
        let ids = items.map(\.id)
        #expect(ids.first == "theme-Sync")
        #expect(!ids.contains("quote-Sync"))
        #expect(ids.contains("r4-title"))
        #expect(!ids.contains("r4-body"))
        #expect(!ids.contains("r5-title"))
        #expect(ids.contains("r5-body"))
    }
}
