import Foundation
internal import Combine

@MainActor
final class RetentionPageModel: ObservableObject {
    @Published private(set) var metrics = RetentionMetrics()
    @Published private(set) var lastUpdated: Date?
    @Published private(set) var isLoading = false
    @Published private(set) var isGeneratingInsights = false
    @Published private(set) var loadError: UserFacingError?
    @Published private(set) var warnings: [UserFacingError] = []
    @Published private(set) var findings: [InsightFinding] = []
    @Published private(set) var actions: [InsightAction] = []
    @Published private(set) var insightUnavailableMessage: String?
    @Published var range: AnalyticsTimeRange = .month

    private let session: AnalyticsSession
    private let fetcher: AnalyticsReportFetcher
    private var loadedRange: AnalyticsTimeRange?

    init(session: AnalyticsSession) {
        self.session = session
        self.fetcher = AnalyticsReportFetcher(session: session)
    }

    func loadIfNeeded() async {
        guard loadedRange != range else { return }
        await load(forceRefresh: false)
    }

    func refresh() async {
        await load(forceRefresh: true)
    }

    func rangeChanged() async {
        loadedRange = nil
        await loadIfNeeded()
    }

    private func load(forceRefresh: Bool) async {
        isLoading = true
        loadError = nil
        warnings = []
        defer { isLoading = false }

        let range = self.range

        // Four independent reports, all requested at once when the tab opens.
        async let retention = fetch(.retention, range: range, forceRefresh: forceRefresh)
        async let sessions = fetch(.sessions, range: range, forceRefresh: forceRefresh)
        async let lifecycle = fetch(.installsAndDeletions, range: range, forceRefresh: forceRefresh)
        async let crashes = fetch(.crashes, range: range, forceRefresh: forceRefresh)
        let (retentionResult, sessionsResult, lifecycleResult, crashesResult) =
            await (retention, sessions, lifecycle, crashes)

        var stamps: [Date] = []
        var failures: [UserFacingError] = []

        func unwrap(_ result: Result<DatedTable, Error>) -> ReportTable? {
            switch result {
            case .success(let dated):
                stamps.append(dated.fetchedAt)
                return dated.table
            case .failure(let error):
                failures.append(UserFacingError(error))
                return nil
            }
        }

        let retentionTable = unwrap(retentionResult)
        let sessionsTable = unwrap(sessionsResult)
        let lifecycleTable = unwrap(lifecycleResult)
        let crashesTable = unwrap(crashesResult)

        if stamps.isEmpty {
            loadError = failures.first
            loadedRange = nil
            return
        }
        // Retention reports in particular aren't enabled for every account, so
        // a partial page is the expected outcome rather than an error.
        warnings = failures.removingDuplicates()
        lastUpdated = stamps.max()
        loadedRange = range

        metrics = RetentionMetrics.make(
            retention: retentionTable,
            sessions: sessionsTable,
            installsAndDeletions: lifecycleTable,
            crashes: crashesTable,
            range: range
        )
        await generateInsights()
    }

    private func fetch(
        _ metric: ReportMetric,
        range: AnalyticsTimeRange,
        forceRefresh: Bool
    ) async -> Result<DatedTable, Error> {
        do {
            let dated = forceRefresh
                ? try await fetcher.refresh(metric: metric, range: range)
                : try await fetcher.table(for: metric, range: range)
            return .success(dated)
        } catch {
            return .failure(error)
        }
    }

    private func generateInsights() async {
        guard metrics.hasData else {
            findings = []
            actions = []
            return
        }
        let availability = await InsightGenerator.shared.availability
        guard availability.isAvailable else {
            insightUnavailableMessage = availability.message
            findings = []
            actions = []
            return
        }
        insightUnavailableMessage = nil
        isGeneratingInsights = true
        defer { isGeneratingInsights = false }

        let facts = metrics.factSheet(appName: session.app.attributes.name, range: range)
        async let generatedFindings = InsightGenerator.shared.findings(
            instructions: InsightInstructions.retentionSummary, facts: facts
        )
        async let generatedActions = InsightGenerator.shared.actions(
            instructions: InsightInstructions.retentionSuggestion, facts: facts
        )
        let (newFindings, newActions) = await (generatedFindings, generatedActions)
        findings = newFindings
        actions = newActions
    }
}
