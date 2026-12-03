import Foundation
import Testing
@testable import Trenics

@Suite struct MetricExtractorTests {
    private func table(_ name: String) throws -> ReportTable {
        ReportParser.parseTSV(try Fixture.data(name))
    }

    // MARK: Column lookup

    @Test func columnIndexIsCaseInsensitive() throws {
        let discovery = try table("discovery_segment.tsv")
        #expect(MetricExtractor.columnIndex(discovery, matching: ["SOURCE TYPE"]) == 5)
    }

    @Test func columnIndexPrefersEarlierKeywordsAndExactMatches() throws {
        let discovery = try table("discovery_segment.tsv")
        #expect(MetricExtractor.columnIndex(discovery, matching: ["page type", "event"]) == 4)
        // "counts" is an exact match for "Counts", even though "Unique Counts" also contains it.
        #expect(MetricExtractor.columnIndex(discovery, matching: ["counts"]) == 8)
    }

    @Test func columnIndexFallsBackToSubstring() throws {
        let discovery = try table("discovery_segment.tsv")
        #expect(MetricExtractor.columnIndex(discovery, matching: ["apple identifier"]) == 2)
    }

    @Test func valueAndDateColumnsInEachFixture() throws {
        let discovery = try table("discovery_segment.tsv")
        #expect(MetricExtractor.valueColumn(discovery) == 8)
        #expect(MetricExtractor.dateColumn(discovery) == 0)

        let crashes = try table("crashes_segment.tsv")
        #expect(MetricExtractor.valueColumn(crashes) == 5)
        #expect(MetricExtractor.dateColumn(crashes) == 0)

        let retention = try table("retention_segment.tsv")
        #expect(MetricExtractor.dateColumn(retention) == 0)
    }

    @Test func missingColumnReturnsNil() throws {
        let retention = try table("retention_segment.tsv")
        #expect(MetricExtractor.valueColumn(retention) == nil)
        #expect(MetricExtractor.columnIndex(retention, matching: ["territory"]) == nil)
        #expect(MetricExtractor.dateColumn(.empty) == nil)
    }

    // MARK: Row access

    @Test func numberStripsSeparatorsAndPercent() {
        #expect(MetricExtractor.number(["1,200"], 0) == 1200)
        #expect(MetricExtractor.number(["12.5%"], 0) == 12.5)
        #expect(MetricExtractor.number(["n/a"], 0) == nil)
        #expect(MetricExtractor.number(["1"], 3) == nil)
        #expect(MetricExtractor.number(["1"], nil) == nil)
    }

    // MARK: Aggregation

    @Test func totalsImpressionsOnly() throws {
        let discovery = try table("discovery_segment.tsv")
        let event = MetricExtractor.columnIndex(discovery, matching: ["event"])
        let impressions = MetricExtractor.rows(discovery, where: event, matchesAny: ["impression"])
        #expect(impressions.count == 4)
        #expect(MetricExtractor.total(impressions, valueColumn: MetricExtractor.valueColumn(discovery)) == 4050)

        let others = MetricExtractor.rows(discovery, notMatching: event, values: ["impression"])
        #expect(others.count == 2)
    }

    @Test func dailySeriesSumsPerDaySorted() throws {
        let discovery = try table("discovery_segment.tsv")
        let series = MetricExtractor.dailySeries(
            discovery.rows,
            dateColumn: MetricExtractor.dateColumn(discovery),
            valueColumn: MetricExtractor.valueColumn(discovery)
        )
        #expect(series.map(\.date) == [Fixture.utc(2026, 11, 28), Fixture.utc(2026, 11, 29), Fixture.utc(2026, 11, 30)])
        #expect(series.map(\.value) == [2300, 1140, 950])
    }

    @Test func breakdownGroupsAndRanks() throws {
        let discovery = try table("discovery_segment.tsv")
        let event = MetricExtractor.columnIndex(discovery, matching: ["event"])
        let impressions = MetricExtractor.rows(discovery, where: event, matchesAny: ["impression"])
        let items = MetricExtractor.breakdown(
            impressions,
            dimensionColumn: MetricExtractor.columnIndex(discovery, matching: ["source type"]),
            valueColumn: MetricExtractor.valueColumn(discovery),
            limit: 2
        )
        #expect(items.map(\.label) == ["App Store Search", "App Referrer"])
        #expect(items.map(\.value) == [2300, 950])
    }

    @Test func periodTotalsSplitTheWindows() {
        let series = [
            TrendPoint(date: Fixture.utc(2026, 11, 29), value: 10),  // current
            TrendPoint(date: Fixture.utc(2026, 11, 26), value: 5),   // previous
            TrendPoint(date: Fixture.utc(2026, 11, 20), value: 100), // too old
        ]
        let totals = MetricExtractor.periodTotals(series, days: 3, now: Fixture.now)
        #expect(totals.current == 10)
        #expect(totals.previous == 5)
    }

    /// Apple's data stops at yesterday. A flat series must compare as flat,
    /// not as a day short this week.
    @Test func periodTotalsEndAtTheLatestDayWithData() {
        let series = (1...14).map { daysAgo in
            TrendPoint(date: Fixture.utc(2026, 11, 30 - daysAgo), value: 1)
        }
        let totals = MetricExtractor.periodTotals(series, days: 7, now: Fixture.now)
        #expect(totals.current == 7)
        #expect(totals.previous == 7)
    }

    @Test func withinFallsBackToEverythingWhenTheWindowIsEmpty() {
        let old = [TrendPoint(date: Fixture.utc(2026, 1, 1), value: 1)]
        #expect(MetricExtractor.within(old, range: .week, now: Fixture.now) == old)

        let mixed = old + [TrendPoint(date: Fixture.utc(2026, 11, 29), value: 2)]
        #expect(MetricExtractor.within(mixed, range: .week, now: Fixture.now).map(\.value) == [2])
    }

    // MARK: Retention

    @Test func retentionCurveAveragesAndNormalises() throws {
        let curve = RetentionExtractor.curve(from: try table("retention_segment.tsv"))
        #expect(curve.map(\.day) == [1, 7, 14, 28])
        let rates = curve.map(\.rate)
        let expected = [0.40, 0.19, 0.13, 0.09] // zeros are skipped, percentages become fractions
        for (rate, want) in zip(rates, expected) {
            #expect(abs(rate - want) < 0.0001)
        }
    }

    @Test func retentionCurveOfEmptyTableIsEmpty() {
        #expect(RetentionExtractor.curve(from: .empty).isEmpty)
    }
}
