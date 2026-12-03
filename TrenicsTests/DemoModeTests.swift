import Foundation
import Testing
@testable import Trenics

@Suite struct GzipCompressTests {
    @Test func roundTrips() throws {
        let text = Data(String(repeating: "Date\tCounts\n2026-11-30\t1,200\n", count: 200).utf8)
        #expect(try Gzip.decompress(Gzip.compress(text)) == text)
    }

    /// Report TSVs compress far better than 4:1. Decompression used to stop
    /// at 4x the compressed size and return the truncated start as success.
    @Test func highlyCompressibleDataIsNotTruncated() throws {
        let rows = (0..<40_000).map { "2026-11-\($0 % 28 + 1)\tImpression\tApp Store Search\tUS\t\($0 % 50)" }
        let text = Data(rows.joined(separator: "\n").utf8)
        let compressed = Gzip.compress(text)
        #expect(text.count > compressed.count * 4)
        #expect(try Gzip.decompress(compressed) == text)
    }

    @Test func crcMatchesTheStandardCheckValue() {
        #expect(Gzip.crc32(Data("123456789".utf8)) == 0xCBF4_3926)
    }
}

@Suite struct DemoStoryTests {
    let story = DemoStory(now: Fixture.now)

    private func table(_ metric: ReportMetric, _ appId: String) throws -> ReportTable {
        let app = try #require(DemoStory.app(id: appId))
        return ReportParser.parseTSV(Data(story.report(metric, for: app).utf8))
    }

    @Test func reportsCoverNinetyDaysEndingYesterday() throws {
        let discovery = try table(.discovery, "6400000001")
        let series = MetricExtractor.dailySeries(
            discovery.rows,
            dateColumn: MetricExtractor.dateColumn(discovery),
            valueColumn: MetricExtractor.valueColumn(discovery)
        )
        #expect(series.count == 90)
        #expect(series.last?.date == Fixture.utc(2026, 11, 29))
    }

    @Test func sameDayGivesTheSameNumbers() throws {
        let app = try #require(DemoStory.app(id: "6400000002"))
        #expect(story.report(.discovery, for: app) == DemoStory(now: Fixture.now).report(.discovery, for: app))
    }

    @Test func habitGardenGrows() throws {
        let metrics = DiscoveryMetrics.make(
            discovery: try table(.discovery, "6400000001"),
            downloads: try table(.downloads, "6400000001"),
            range: .week, now: Fixture.now
        )
        #expect(try #require(metrics.impressionsDelta).change > 0)
        #expect(try #require(metrics.downloadsDelta).change > 0)
    }

    @Test func lumenPhotoImpressionsDropAboutAThird() throws {
        let metrics = DiscoveryMetrics.make(
            discovery: try table(.discovery, "6400000002"), downloads: nil, range: .week, now: Fixture.now
        )
        let change = try #require(metrics.impressionsDelta).change
        #expect(change < -0.3 && change > -0.4)
    }

    @Test func pocketLedgerCrashesAfterItsRelease() throws {
        let metrics = RetentionMetrics.make(
            retention: nil, sessions: nil, installsAndDeletions: nil,
            crashes: try table(.crashes, "6400000003"), range: .month, now: Fixture.now
        )
        #expect(metrics.crashesByVersion.first?.label == "3.2")
    }

    @Test func pocketLedgerReviewsSpanSeveralLanguages() throws {
        let recent = try #require(DemoStory.reviews["6400000003"]).filter { $0.daysAgo <= 7 }
        #expect(recent.filter { $0.rating <= 2 }.count >= 6)
        #expect(Set(recent.map(\.territory)).isSuperset(of: ["ESP", "DEU", "IDN", "JPN"]))
    }

    @Test func retentionHasEveryTrackedDay() throws {
        let curve = RetentionExtractor.curve(from: try table(.retention, "6400000001"))
        #expect(curve.map(\.day) == [1, 7, 14, 28])
    }
}

/// The whole demo, through the real loader, client protocol, gzip and parser.
@MainActor
@Suite struct DemoDashboardTests {
    private func loadAll() async throws -> [AppDashboardMetrics] {
        let cache = AnalyticsCacheStore(
            directory: FileManager.default.temporaryDirectory.appendingPathComponent("demo-\(UUID().uuidString)")
        )
        let apps = try await DemoClient().fetchAllApps()
        var loaded: [AppDashboardMetrics] = []
        for app in apps {
            loaded.append(await DashboardMetricsLoader.load(app: app, account: .demo, forceRefresh: true, cache: cache).metrics)
        }
        return loaded
    }

    @Test func needsAttentionPicksLumenPhoto() async throws {
        let metrics = try await loadAll()
        #expect(metrics.count == 3)
        #expect(metrics.needingMostAttention?.appName == "Lumen Photo")
    }

    @Test func lumenPhotoImpressionsAreDownAboutAThird() async throws {
        let lumen = try #require(try await loadAll().first { $0.appName == "Lumen Photo" })
        let delta = try #require(lumen.impressionsDelta)
        #expect(delta < -0.3 && delta > -0.4, "impressionsDelta \(delta)")
    }

    @Test func habitGardenIsNotDeclining() async throws {
        let habit = try #require(try await loadAll().first { $0.appName == "Habit Garden" })
        #expect(habit.decliningMetrics.isEmpty)
        #expect(habit.comparableCount == 3)
    }

    @Test func pocketLedgerReviewsAreDown() async throws {
        let ledger = try #require(try await loadAll().first { $0.appName == "Pocket Ledger" })
        #expect(try #require(ledger.reviewDelta) < -1)
    }

    @Test func reviewResponsesComeBackForRepliedReviews() async throws {
        let client = DemoClient()
        let reviews = try await client.fetchAllReviews(appId: "6400000003")
        let first = try #require(reviews.first)
        #expect(try await client.fetchReviewResponse(reviewId: first.id)?.attributes.responseBody.contains("3.2.1") == true)
        #expect(try await client.fetchReviewResponse(reviewId: reviews[1].id) == nil)
    }
}

@Suite struct DemoAccountTests {
    let defaults = UserDefaults(suiteName: "DemoAccountTests-\(UUID().uuidString)")!
    let secrets = InMemorySecretStore()

    private func makeStore() -> AccountsStore {
        AccountsStore(defaults: defaults, secrets: secrets, cache: nil)
    }

    private let real = APIAccount(label: "Mine", issuerId: "issuer", keyId: "KEY", privateKeyPEM: "PEM")

    @Test func startingTheDemoAddsAndSelectsIt() {
        let store = makeStore()
        store.startDemo()
        #expect(store.isDemoActive)
        #expect(store.selectedAccount?.isDemo == true)
        #expect(store.makeClient(for: .demo) is DemoClient)
    }

    @Test func demoSurvivesARelaunchButNeverReachesTheKeychain() throws {
        makeStore().startDemo()
        let relaunched = makeStore()
        #expect(relaunched.isDemoActive)
        #expect(relaunched.selectedAccount?.isDemo == true)
        #expect(secrets.values.isEmpty)
        if let data = defaults.data(forKey: AccountsStore.Keys.accountList) {
            #expect(try JSONDecoder().decode([StoredAccount].self, from: data).isEmpty)
        }
    }

    @Test func leavingTheDemoEmptiesTheListWhenItWasTheOnlyAccount() {
        let store = makeStore()
        store.startDemo()
        store.leaveDemo()
        #expect(store.accounts.isEmpty)
        #expect(store.selectedAccountId == nil)
        #expect(!makeStore().isDemoActive)
    }

    @Test func deletingTheDemoLeavesIt() throws {
        let store = makeStore()
        try store.addAccount(real)
        store.startDemo()
        try store.deleteAccount(.demo)
        #expect(!store.isDemoActive)
        #expect(store.selectedAccountId == real.id)
    }

    @Test func theDemoCannotBeEdited() throws {
        let store = makeStore()
        store.startDemo()
        var edited = APIAccount.demo
        edited.label = "Renamed"
        try store.updateAccount(edited)
        #expect(store.selectedAccount?.label == "Demo")
    }

    @Test func addingARealAccountDuringTheDemoSwitchesToIt() throws {
        let store = makeStore()
        store.startDemo()
        try store.addAccount(real)
        #expect(store.selectedAccountId == real.id)
        #expect(store.isDemoActive)
    }

    @Test func realAccountsUseTheRealClient() {
        #expect(real.makeClient() is AppStoreConnectClient)
    }
}

@Suite struct RangeScopedTotalsTests {
    let story = DemoStory(now: Fixture.now)

    private func discovery(_ range: AnalyticsTimeRange) throws -> DiscoveryMetrics {
        let app = try #require(DemoStory.app(id: "6400000001"))
        let table = ReportParser.parseTSV(Data(story.report(.discovery, for: app).utf8))
        return DiscoveryMetrics.make(discovery: table, downloads: nil, range: range, now: Fixture.now)
    }

    @Test func longerRangesCountMoreImpressions() throws {
        let week = try discovery(.week).impressions
        let month = try discovery(.month).impressions
        let quarter = try discovery(.quarter).impressions
        #expect(week < month && month < quarter)
        // A week is roughly a quarter of a month, not the same total.
        #expect(week / month > 0.2 && week / month < 0.3)
    }

    @Test func undatedRowsAreAllCounted() {
        let table = tsvTable("Event\tCounts", "Impression\t10", "Impression\t5")
        #expect(MetricExtractor.rows(table.rows, dateColumn: nil, within: .week).count == 2)
    }
}

/// The demo account's icons come from the demo client, not Apple. Before
/// this, the store built a real client, whose signing failed with no key: the
/// error left nothing cached, so this checks for the cached "no artwork".
@MainActor
@Suite struct DemoIconTests {
    @Test func demoIconsResolveWithoutTheRealClient() async throws {
        let cache = AnalyticsCacheStore(
            directory: FileManager.default.temporaryDirectory.appendingPathComponent("icons-\(UUID().uuidString)")
        )
        let store = AppIconStore(cache: cache)
        let appId = try #require(try await DemoClient().fetchAllApps().first?.id)

        await store.loadIfNeeded(appId: appId, account: .demo)

        #expect(store.isResolved(appId))
        #expect(store.url(for: appId) == nil)
        let cached = await cache.load(String.self, key: CacheKey.iconURL(account: APIAccount.demo.id, appId: appId))
        #expect(cached?.value == "")
    }
}
