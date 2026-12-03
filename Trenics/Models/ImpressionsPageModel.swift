import Foundation
internal import Combine

@MainActor
final class ImpressionsPageModel: ObservableObject {
    @Published private(set) var metrics = DiscoveryMetrics()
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
    private var discoveryTable: ReportTable?
    private var downloadsTable: ReportTable?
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

    private func load(forceRefresh: Bool) async {
        isLoading = true
        loadError = nil
        warnings = []
        defer { isLoading = false }

        let range = self.range

        async let discovery = fetch(.discovery, range: range, forceRefresh: forceRefresh)
        async let downloads = fetch(.downloads, range: range, forceRefresh: forceRefresh)
        let (discoveryResult, downloadsResult) = await (discovery, downloads)

        var stamps: [Date] = []
        var failures: [UserFacingError] = []

        switch discoveryResult {
        case .success(let dated):
            discoveryTable = dated.table
            stamps.append(dated.fetchedAt)
        case .failure(let error):
            failures.append(UserFacingError(error))
        }

        switch downloadsResult {
        case .success(let dated):
            downloadsTable = dated.table
            stamps.append(dated.fetchedAt)
        case .failure(let error):
            failures.append(UserFacingError(error))
        }

        if stamps.isEmpty {
            loadError = failures.first
            loadedRange = nil
            return
        }
        warnings = failures.removingDuplicates()
        lastUpdated = stamps.max()
        loadedRange = range

        metrics = DiscoveryMetrics.make(discovery: discoveryTable, downloads: downloadsTable, range: range)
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
            instructions: InsightInstructions.discoverySummary, facts: facts
        )
        async let generatedActions = InsightGenerator.shared.actions(
            instructions: InsightInstructions.discoverySuggestion, facts: facts
        )
        let (newFindings, newActions) = await (generatedFindings, generatedActions)
        findings = newFindings
        actions = newActions
    }

    func rangeChanged() async {
        loadedRange = nil
        await loadIfNeeded()
    }
}
