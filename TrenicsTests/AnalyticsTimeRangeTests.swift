import Foundation
import Testing
@testable import Trenics

@Suite struct AnalyticsTimeRangeTests {
    @Test(arguments: [
        (AnalyticsTimeRange.week, ReportGranularity.daily, 7),
        (.month, .weekly, 5),
        (.quarter, .monthly, 4),
    ])
    func granularityAndInstanceCount(_ range: AnalyticsTimeRange, _ granularity: ReportGranularity, _ count: Int) {
        #expect(range.granularity == granularity)
        #expect(range.instanceCount == count)
    }

    @Test func labels() {
        #expect(AnalyticsTimeRange.week.label == "7D")
        #expect(AnalyticsTimeRange.quarter.longLabel == "Last 90 days")
    }

    @Test func boundsAreWholeDaysBackFromNow() {
        let bounds = AnalyticsTimeRange.week.bounds(relativeTo: Fixture.now)
        #expect(bounds.current == Fixture.utc(2026, 11, 23, 12))
        #expect(bounds.previous == Fixture.utc(2026, 11, 16, 12))
    }

    @Test func boundsCrossAMonthBoundary() {
        let now = Fixture.utc(2026, 3, 15, 12)
        let bounds = AnalyticsTimeRange.month.bounds(relativeTo: now)
        #expect(bounds.current == Fixture.utc(2026, 2, 13, 12))
        #expect(bounds.previous == Fixture.utc(2026, 1, 14, 12))
    }

    /// Bounds are fixed 24-hour steps, so a DST change in the user's time zone
    /// (US clocks moved on 2026-03-08) doesn't make a window an hour short.
    @Test func boundsIgnoreDaylightSavingChanges() {
        let now = Fixture.utc(2026, 3, 10, 12)
        let bounds = AnalyticsTimeRange.week.bounds(relativeTo: now)
        #expect(now.timeIntervalSince(bounds.current) == 7 * 86_400)
        #expect(bounds.current.timeIntervalSince(bounds.previous) == 7 * 86_400)
    }
}

@Suite struct ReportMetricTests {
    /// Report names as App Store Connect returns them for an app, with the
    /// category Apple documents for each report family.
    private func reports() throws -> [AnalyticsReportResource] {
        try JSONDecoder().decode(JSONAPIResponse<AnalyticsReportResource>.self, from: Fixture.data("reports.json")).data
    }

    @Test(arguments: ReportMetric.allCases)
    func everyMetricHasCandidates(_ metric: ReportMetric) {
        #expect(!metric.reportNameCandidates.isEmpty)
        #expect(!metric.displayName.isEmpty)
    }

    /// Apple's categories are APP_STORE_ENGAGEMENT, COMMERCE, APP_USAGE,
    /// FRAMEWORK_USAGE and PERFORMANCE.
    @Test(arguments: ReportMetric.allCases)
    func categoryIsOneOfApples(_ metric: ReportMetric) {
        let known = ["APP_STORE_ENGAGEMENT", "COMMERCE", "APP_USAGE", "FRAMEWORK_USAGE", "PERFORMANCE"]
        #expect(metric.category.map(known.contains) ?? true)
    }

    @Test(arguments: [ReportMetric.discovery, .installsAndDeletions, .sessions, .crashes])
    func bestCandidateIsInTheMetricsCategory(_ metric: ReportMetric) throws {
        let match = try #require(firstMatch(for: metric, in: try reports()))
        #expect(match.attributes.category == metric.category)
    }

    /// Apple files the downloads reports under COMMERCE. The app looks for
    /// them under APP_STORE_ENGAGEMENT, so when the session narrows reports to
    /// that category the downloads report is never found.
    @Test func downloadsAreInTheCommerceCategory() throws {
        let match = try #require(firstMatch(for: .downloads, in: try reports()))
        #expect(match.attributes.category == "COMMERCE")
        withKnownIssue("ReportMetric.downloads.category is APP_STORE_ENGAGEMENT, Apple says COMMERCE") {
            #expect(ReportMetric.downloads.category == "COMMERCE")
        }
    }

    /// Detailed variants carry the dimension columns the breakdowns need, so
    /// they should win over Standard ones.
    @Test func discoveryPrefersTheDetailedReport() throws {
        let match = try #require(firstMatch(for: .discovery, in: try reports()))
        #expect(match.attributes.name == "App Store Discovery and Engagement Detailed")
    }

    /// Name matching only, ignoring categories: the first candidate that
    /// equals or is contained in a report name.
    private func firstMatch(for metric: ReportMetric, in reports: [AnalyticsReportResource]) -> AnalyticsReportResource? {
        for candidate in metric.reportNameCandidates {
            if let exact = reports.first(where: { $0.attributes.name.lowercased() == candidate }) { return exact }
            if let partial = reports.first(where: { $0.attributes.name.lowercased().contains(candidate) }) { return partial }
        }
        return nil
    }
}
