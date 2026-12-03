import Foundation
import Testing
@testable import Trenics

@Suite struct AccountSummaryTests {
    private func snapshot(_ name: String, average: Double, reviews: Int) -> AppRatingSnapshot {
        AppRatingSnapshot(
            id: name, appName: name, average: average, reviewCount: reviews,
            previousAverage: nil, recentReviewCount: 0
        )
    }

    @Test func averageIsWeightedByReviewCount() {
        let summary = AccountSummary(snapshots: [
            snapshot("Big", average: 4.0, reviews: 300),
            snapshot("Small", average: 1.0, reviews: 100)
        ])
        #expect(summary.averageRating == 3.25)
        #expect(summary.totalReviews == 400)
    }

    @Test func standoutsIgnoreAppsWithFewerThanThreeReviews() {
        let summary = AccountSummary(snapshots: [
            snapshot("Lucky", average: 5.0, reviews: 1),
            snapshot("Good", average: 4.5, reviews: 10),
            snapshot("Unlucky", average: 1.0, reviews: 2),
            snapshot("Fair", average: 3.0, reviews: 10)
        ])
        #expect(summary.bestApp?.appName == "Good")
        #expect(summary.worstApp?.appName == "Fair")
    }

    @Test func noReviewsMeansNoData() {
        #expect(!AccountSummary().hasData)
        #expect(!AccountSummary(snapshots: [snapshot("Quiet", average: 0, reviews: 0)]).hasData)
    }
}

/// The overview through the real loader and the demo client, which is how the
/// dashboard now builds it.
@MainActor
@Suite struct DemoAccountOverviewTests {
    private func load() async throws -> AccountSummary {
        let cache = AnalyticsCacheStore(
            directory: FileManager.default.temporaryDirectory.appendingPathComponent("overview-\(UUID().uuidString)")
        )
        let apps = try await DemoClient().fetchAllApps()
        return await AccountSummaryLoader.load(account: .demo, apps: apps, forceRefresh: true, cache: cache)
    }

    @Test func loadsEveryDemoApp() async throws {
        let summary = try await load()
        #expect(summary.appCount == 3)
        #expect(summary.failedAppNames.isEmpty)
        #expect(summary.hasData)
        #expect(summary.fetchedAt != nil)
    }

    @Test func standoutsMatchTheDemoStory() async throws {
        let summary = try await load()
        #expect(summary.bestApp?.appName == "Habit Garden")
        #expect(summary.worstApp?.appName == "Pocket Ledger")
    }

    @Test func pocketLedgerIsFallingAgainstThePreviousPeriod() async throws {
        let summary = try await load()
        let ledger = try #require(summary.snapshots.first { $0.appName == "Pocket Ledger" })
        let previous = try #require(ledger.previousAverage)
        #expect(previous > ledger.average)
    }
}
