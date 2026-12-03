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
        guard let account = store.selectedAccount else {
            apps = []
            metricsByApp = [:]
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
        } catch {
            appsError = UserFacingError(error)
            apps = []
            metricsByApp = [:]
            oldestMetricsFetchedAt = nil
        }
    }

    /// Pull-to-refresh and "Try Again": skips today's cache so the figures
    /// really are new.
    func refresh(using store: AccountsStore) async {
        await loadApps(using: store, forceRefresh: true)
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
