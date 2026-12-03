import Foundation
internal import Combine

@MainActor
final class ReviewsPageModel: ObservableObject {
    @Published private(set) var metrics = ReviewMetrics()
    @Published private(set) var reviews: [CustomerReview] = []
    @Published private(set) var themes: [ReviewThemeInsight] = []
    /// Review id → developer reply body. A stored `nil` means "checked, no reply".
    @Published private(set) var responses: [String: String?] = [:]
    @Published private(set) var loadingResponses: Set<String> = []
    @Published private(set) var lastUpdated: Date?
    @Published private(set) var isLoading = false
    @Published private(set) var isGeneratingInsights = false
    @Published private(set) var loadError: UserFacingError?
    @Published private(set) var findings: [InsightFinding] = []
    @Published private(set) var actions: [InsightAction] = []
    @Published private(set) var insightUnavailableMessage: String?
    @Published var range: AnalyticsTimeRange = .month
    @Published var filter = ReviewFilter()

    private let session: AnalyticsSession
    private let fetcher: AnalyticsReportFetcher
    private var hasLoaded = false

    init(session: AnalyticsSession) {
        self.session = session
        self.fetcher = AnalyticsReportFetcher(session: session)
    }

    var filteredReviews: [CustomerReview] {
        let scoped = ReviewStatistics.within(reviews, range: range)
        guard filter.isActive else { return scoped }
        return scoped.filter(filter.matches)
    }

    var trend: [(date: Date, average: Double, count: Int)] {
        ReviewStatistics.dailyTrend(ReviewStatistics.within(reviews, range: range))
    }

    func loadIfNeeded() async {
        guard !hasLoaded else { return }
        await load(forceRefresh: false)
    }

    func refresh() async {
        await load(forceRefresh: true)
    }

    func rangeChanged() {
        metrics = ReviewMetrics.make(reviews, range: range)
        Task { await generateInsights() }
    }

    private func load(forceRefresh: Bool) async {
        isLoading = true
        loadError = nil
        defer { isLoading = false }
        do {
            let result = try await fetcher.reviews(forceRefresh: forceRefresh)
            reviews = result.reviews
            lastUpdated = result.fetchedAt
            hasLoaded = true
            metrics = ReviewMetrics.make(reviews, range: range)
            // Theme extraction only needs review bodies, so it starts as soon
            // as the list lands — it never waits on developer responses.
            await generateInsights()
        } catch {
            loadError = UserFacingError(error)
        }
    }

    /// Fetched per review as its card scrolls into view. Eagerly calling
    /// `/response` for every review would be an N+1 — 100 reviews means 100
    /// extra requests before anything renders.
    func loadResponseIfNeeded(for review: CustomerReview) async {
        let id = review.id
        guard responses[id] == nil, !loadingResponses.contains(id) else { return }
        loadingResponses.insert(id)
        defer { loadingResponses.remove(id) }
        do {
            let response = try await session.makeClient().fetchReviewResponse(reviewId: id)
            responses[id] = .some(response?.attributes.responseBody)
        } catch {
            // A failed lookup just leaves the card showing "Not answered".
            responses[id] = .some(nil)
        }
    }

    func isLoadingResponse(_ review: CustomerReview) -> Bool {
        loadingResponses.contains(review.id)
    }

    func response(for review: CustomerReview) -> String? {
        responses[review.id] ?? nil
    }

    private func generateInsights() async {
        let scoped = ReviewStatistics.within(reviews, range: range)
        guard !scoped.isEmpty else {
            themes = []
            findings = []
            actions = []
            return
        }
        let availability = await InsightGenerator.shared.availability
        guard availability.isAvailable else {
            insightUnavailableMessage = availability.message
            themes = []
            findings = []
            actions = []
            return
        }
        insightUnavailableMessage = nil
        isGeneratingInsights = true
        defer { isGeneratingInsights = false }

        // Themes first — the summary and suggestion are meaningfully better
        // when they can reference the extracted themes.
        let extracted = await InsightGenerator.shared.reviewThemes(from: scoped)
        themes = extracted

        let facts = metrics.factSheet(
            appName: session.app.attributes.name,
            range: range,
            themes: extracted
        )
        async let generatedFindings = InsightGenerator.shared.findings(
            instructions: InsightInstructions.reviewsSummary, facts: facts
        )
        async let generatedActions = InsightGenerator.shared.actions(
            instructions: InsightInstructions.reviewsSuggestion, facts: facts
        )
        let (newFindings, newActions) = await (generatedFindings, generatedActions)
        findings = newFindings
        actions = newActions
    }
}
