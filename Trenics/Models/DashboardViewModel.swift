import Foundation
internal import Combine

@MainActor
class DashboardViewModel: ObservableObject {
    @Published var apps: [AppItemModel] = []
    @Published var isLoadingApps = false
    @Published var appsError: UserFacingError?
    @Published var searchText: String = ""

    /// Keyed by app id. Fills in progressively as each app's figures land.
    @Published private(set) var metricsByApp: [String: AppDashboardMetrics] = [:]
    @Published private(set) var isLoadingMetrics = false
    /// When the oldest figure on screen was fetched from Apple. Cached figures
    /// keep their original time, so this can be hours old after a relaunch.
    @Published private(set) var oldestMetricsFetchedAt: Date?

    /// Two at a time: each app costs a full analytics pipeline walk, and a
    /// large account would otherwise open a dozen simultaneous downloads.
    private let concurrentMetricLoads = 2
    private var metricsTask: Task<Void, Never>?

    // Account overview
    @Published private(set) var summary = AccountSummary()
    @Published private(set) var isLoadingSummary = false
    @Published private(set) var summaryInsight: InsightSummary?
    @Published private(set) var isGeneratingSummaryInsight = false
    @Published private(set) var insightUnavailableMessage: String?
    private var summaryTask: Task<Void, Never>?

    var filteredApps: [AppItemModel] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return apps }
        return apps.filter {
            $0.name.localizedCaseInsensitiveContains(query)
                || $0.description.localizedCaseInsensitiveContains(query)
        }
    }

    /// Ranked across whatever has loaded so far, so the card can appear before
    /// every app has finished.
    var appNeedingAttention: AppDashboardMetrics? {
        Array(metricsByApp.values).needingMostAttention
    }

    var loadedMetricsCount: Int { metricsByApp.count }

    func metrics(for app: AppItemModel) -> AppDashboardMetrics? {
        metricsByApp[app.id]
    }

    func loadApps(using store: AccountsStore, forceRefresh: Bool = false) async {
        metricsTask?.cancel()
        summaryTask?.cancel()
        guard let account = store.selectedAccount else {
            apps = []
            metricsByApp = [:]
            summary = AccountSummary()
            summaryInsight = nil
            isLoadingSummary = false
            oldestMetricsFetchedAt = nil
            appsError = nil
            return
        }
        isLoadingApps = true
        appsError = nil
        defer { isLoadingApps = false }
        do {
            let fetched = try await store.makeClient(for: account).fetchAllApps()
            apps = fetched.map(AppItemModel.init(app:))
            store.appCounts[account.id] = fetched.count
            metricsByApp = [:]
            oldestMetricsFetchedAt = nil
            startLoadingMetrics(for: fetched, account: account, forceRefresh: forceRefresh)
            startLoadingSummary(for: fetched, account: account, forceRefresh: forceRefresh)
        } catch {
            appsError = UserFacingError(error)
            apps = []
            metricsByApp = [:]
            summary = AccountSummary()
            summaryInsight = nil
            oldestMetricsFetchedAt = nil
        }
    }

    /// Pull-to-refresh and "Try Again": skips today's cache so the figures
    /// really are new.
    func refresh(using store: AccountsStore) async {
        await loadApps(using: store, forceRefresh: true)
    }

    /// Reviews only, so it lands well before the metric cards. A refresh keeps
    /// the old figures on screen until the new ones arrive; switching account
    /// clears them so one account's totals never sit under another's name.
    private func startLoadingSummary(for apps: [AppResource], account: APIAccount, forceRefresh: Bool) {
        if !forceRefresh {
            summary = AccountSummary()
            summaryInsight = nil
        }
        isLoadingSummary = true
        summaryTask = Task {
            let loaded = await AccountSummaryLoader.load(account: account, apps: apps, forceRefresh: forceRefresh)
            guard !Task.isCancelled else { return }
            summary = loaded
            isLoadingSummary = false
            await generateSummaryInsight(accountLabel: account.label)
        }
    }

    private func generateSummaryInsight(accountLabel: String) async {
        guard summary.hasData else {
            summaryInsight = nil
            return
        }
        let availability = await InsightGenerator.shared.availability
        guard availability.isAvailable else {
            insightUnavailableMessage = availability.message
            summaryInsight = nil
            return
        }
        insightUnavailableMessage = nil
        isGeneratingSummaryInsight = true
        defer { isGeneratingSummaryInsight = false }
        let insight = await InsightGenerator.shared.summary(
            instructions: InsightInstructions.accountOverview,
            facts: summary.factSheet(accountLabel: accountLabel, periodDays: AccountSummaryLoader.periodDays)
        )
        guard !Task.isCancelled else { return }
        summaryInsight = insight
    }

    /// Runs in the background so the app list renders immediately; each card
    /// fills in as its own figures arrive.
    private func startLoadingMetrics(for apps: [AppResource], account: APIAccount, forceRefresh: Bool) {
        guard !apps.isEmpty else { return }
        isLoadingMetrics = true
        metricsTask = Task { [concurrentMetricLoads] in
            for chunk in apps.chunked(into: concurrentMetricLoads) {
                if Task.isCancelled { break }
                await withTaskGroup(of: DashboardMetricsLoader.Loaded.self) { group in
                    for app in chunk {
                        group.addTask {
                            await DashboardMetricsLoader.load(app: app, account: account, forceRefresh: forceRefresh)
                        }
                    }
                    for await result in group {
                        if Task.isCancelled { break }
                        metricsByApp[result.metrics.id] = result.metrics
                        oldestMetricsFetchedAt = min(oldestMetricsFetchedAt ?? result.fetchedAt, result.fetchedAt)
                    }
                }
            }
            isLoadingMetrics = false
        }
    }
}
