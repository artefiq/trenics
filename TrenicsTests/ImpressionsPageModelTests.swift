import Foundation
import Testing
@testable import Trenics

@Suite struct ImpressionsPageModelTests {
    /// Three downloads in the last week, plus one in the week before it.
    private let downloads = tsvTable(
        "Date\tDownload Type\tTerritory\tCounts",
        "2026-11-20\tFirst-time download\tUS\t50",
        "2026-11-28\tFirst-time download\tUS\t100",
        "2026-11-29\tRedownload\tUS\t20",
        "2026-11-29\tFirst-time download\tGB\t30"
    )

    private func metrics(range: AnalyticsTimeRange = .week) throws -> DiscoveryMetrics {
        DiscoveryMetrics.make(
            discovery: try fixtureTable("discovery_segment.tsv"),
            downloads: downloads,
            range: range,
            now: Fixture.now
        )
    }

    @Test func totals() throws {
        let metrics = try metrics()
        #expect(metrics.impressions == 4050)
        #expect(metrics.pageViews == 340)
        // The download on the 20th is a week before the range, so it only
        // counts towards the delta.
        #expect(metrics.downloads == 150)
        #expect(metrics.hasData)
    }

    @Test func trendSeriesAreSortedAndOnePointPerDay() throws {
        let metrics = try metrics()
        #expect(metrics.impressionSeries.map(\.date) == [november(28), november(29), november(30)])
        #expect(metrics.impressionSeries.map(\.value) == [2000, 1100, 950])
        // The download from the 20th is outside the last 7 days.
        #expect(metrics.downloadSeries.map(\.date) == [november(28), november(29)])
        #expect(metrics.downloadSeries.map(\.value) == [100, 50])
    }

    @Test func deltasCompareWithThePreviousWindow() throws {
        let metrics = try metrics()
        // 150 downloads this week against 50 the week before.
        let downloadsDelta = try #require(metrics.downloadsDelta)
        #expect(abs(downloadsDelta.change - 2.0) < 0.0001)
        // Every impression is in this week, so there is nothing to compare against.
        #expect(metrics.impressionsDelta == nil)
    }

    @Test func breakdownSharesAddUpToOne() throws {
        let metrics = try metrics()
        for items in [metrics.sourceBreakdown, metrics.territoryBreakdown, metrics.deviceBreakdown, metrics.downloadTypeBreakdown] {
            #expect(!items.isEmpty)
            let total = items.reduce(0) { $0 + $1.value }
            let shares = items.reduce(0) { $0 + $1.share(of: total) }
            #expect(abs(shares - 1) < 0.0001)
        }
        #expect(metrics.sourceBreakdown.first?.label == "App Store Search")
        #expect(metrics.territoryBreakdown.map(\.label) == ["US", "GB"])
        #expect(metrics.downloadTypeBreakdown.map(\.label) == ["First-time download", "Redownload"])
    }

    @Test func funnelAndConversion() throws {
        let metrics = try metrics()
        #expect(metrics.funnel.map(\.label) == ["Impressions", "Product Page Views", "Downloads"])
        #expect(metrics.funnel.map(\.value) == [4050, 340, 150])
        #expect(abs(metrics.conversionRate - 150.0 / 4050) < 0.0001)
        #expect(abs(metrics.pageConversionRate - 150.0 / 340) < 0.0001)
    }

    @Test func funnelSkipsPageViewsWhenThereAreNone() {
        let metrics = DiscoveryMetrics.make(discovery: nil, downloads: downloads, range: .week, now: Fixture.now)
        #expect(metrics.funnel.map(\.label) == ["Impressions", "Downloads"])
        #expect(metrics.conversionRate == 0)
    }

    @Test func territoriesFallBackToDownloads() {
        let metrics = DiscoveryMetrics.make(discovery: nil, downloads: downloads, range: .week, now: Fixture.now)
        #expect(metrics.territoryBreakdown.map(\.label) == ["US", "GB"])
    }

    @Test(arguments: [nil, ReportTable.empty])
    func emptyTablesShowTheEmptyState(table: ReportTable?) {
        let metrics = DiscoveryMetrics.make(discovery: table, downloads: table, range: .month, now: Fixture.now)
        #expect(!metrics.hasData)
        #expect(metrics.impressionSeries.isEmpty)
        #expect(metrics.sourceBreakdown.isEmpty)
        #expect(metrics.conversionRate == 0)
    }

    @Test func factSheetMentionsTheHeadlineNumbers() throws {
        let sheet = try metrics().factSheet(appName: "Habit Garden", range: .week)
        #expect(sheet.contains("App: Habit Garden"))
        #expect(sheet.contains("Impressions: 4050"))
        #expect(sheet.contains("Downloads change vs previous period:"))
        #expect(sheet.contains("Top territories: US 3250, GB 800"))
    }
}
