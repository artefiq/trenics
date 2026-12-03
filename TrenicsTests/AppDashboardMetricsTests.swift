import Foundation
import Testing
@testable import Trenics

@Suite struct AppDashboardMetricsTests {
    private func app(
        _ id: String,
        impressions: Double? = 1000, impressionsDelta: Double? = nil,
        retention: Double? = 0.2, retentionDeltaPoints: Double? = nil,
        reviewAverage: Double? = 4.5, reviewDelta: Double? = nil
    ) -> AppDashboardMetrics {
        AppDashboardMetrics(
            id: id, appName: "App \(id)",
            impressions: impressions, impressionsDelta: impressionsDelta,
            retention: retention, retentionDeltaPoints: retentionDeltaPoints,
            reviewAverage: reviewAverage, reviewDelta: reviewDelta
        )
    }

    private let empty = AppDashboardMetrics(id: "none", appName: "Empty")

    // MARK: Declining metrics

    @Test func decliningMetricsListsOnlyDrops() {
        let metrics = app("a", impressionsDelta: -0.1, retentionDeltaPoints: 2, reviewDelta: -0.3)
        #expect(metrics.decliningMetrics == ["impressions", "reviews"])
        #expect(metrics.isDeclining)
    }

    @Test func flatIsNotDeclining() {
        let metrics = app("a", impressionsDelta: 0, retentionDeltaPoints: 0, reviewDelta: 0)
        #expect(metrics.decliningMetrics.isEmpty)
        #expect(!metrics.isDeclining)
    }

    @Test func allNilMetrics() {
        #expect(empty.comparableCount == 0)
        #expect(!empty.hasAnyValue)
        #expect(empty.decliningMetrics.isEmpty)
        #expect(empty.attentionScore == 0)
        #expect(empty.standingScore == 0)
    }

    @Test func comparableCountCountsDeltasOnly() {
        #expect(app("a", impressionsDelta: 0.1).comparableCount == 1)
        #expect(app("a", impressionsDelta: 0.1, retentionDeltaPoints: -1, reviewDelta: 0).comparableCount == 3)
    }

    // MARK: Attention score

    @Test func bigDropOutranksSmallDrop() {
        let big = app("big", impressionsDelta: -0.6)
        let small = app("small", impressionsDelta: -0.05)
        #expect(big.attentionScore > small.attentionScore)
    }

    @Test func moreDecliningMetricsOutranksSeverity() {
        let twoSmall = app("two", impressionsDelta: -0.01, reviewDelta: -0.01)
        let oneHuge = app("one", impressionsDelta: -1)
        #expect(twoSmall.attentionScore > oneHuge.attentionScore)
    }

    @Test func severityIsCappedPerMetric() {
        let capped = app("a", impressionsDelta: -5)
        let atCap = app("b", impressionsDelta: -1)
        #expect(capped.attentionScore == atCap.attentionScore)
    }

    // MARK: Picking an app

    @Test func needingMostAttentionPicksTheHighestScore() {
        let apps = [
            app("mild", impressionsDelta: -0.05),
            app("worst", impressionsDelta: -0.4, reviewDelta: -0.5),
            app("fine", impressionsDelta: 0.2),
        ]
        #expect(apps.needingMostAttention?.id == "worst")
    }

    @Test func tiesPickTheFirstAppEveryTime() {
        let apps = [app("first", impressionsDelta: -0.2), app("second", impressionsDelta: -0.2)]
        for _ in 0..<5 {
            #expect(apps.needingMostAttention?.id == "first")
        }
    }

    /// With nothing declining, the section still names the weakest app
    /// instead of disappearing.
    @Test func withNothingDecliningPicksTheWeakestApp() {
        let apps = [
            app("strong", impressionsDelta: 0.1, retention: 0.4, reviewAverage: 4.8),
            app("weak", impressionsDelta: 0.1, retention: 0.1, reviewAverage: 3.0),
        ]
        #expect(apps.needingMostAttention?.id == "weak")
    }

    @Test func noAppWithDataGivesNil() {
        #expect([empty].needingMostAttention == nil)
        #expect([AppDashboardMetrics]().needingMostAttention == nil)
    }

    @Test func appsWithoutDataAreIgnored() {
        let apps = [empty, app("real", impressionsDelta: 0.1)]
        #expect(apps.needingMostAttention?.id == "real")
    }

    // MARK: Summary wording

    @Test func summaryWithNoComparison() {
        #expect(empty.attentionSummary == "No week-on-week comparison yet, so there is nothing to flag.")
    }

    @Test func summaryWhenSteady() {
        #expect(app("a", impressionsDelta: 0.1, retentionDeltaPoints: 1, reviewDelta: 0).attentionSummary
                == "All 3 metrics are steady or improving this week.")
        // Pinned as-is; "All 1 metric" could read better.
        #expect(app("a", impressionsDelta: 0.1).attentionSummary
                == "All 1 metric is steady or improving this week.")
    }

    @Test func summaryWithOneDecline() {
        #expect(app("a", impressionsDelta: -0.1, reviewDelta: 0.1).attentionSummary
                == "1 of 2 metrics need attention this week. Impressions is down.")
    }

    @Test func summaryWithTwoDeclines() {
        #expect(app("a", impressionsDelta: -0.1, retentionDeltaPoints: -2, reviewDelta: 0.1).attentionSummary
                == "2 of 3 metrics need attention this week. Impressions and retention are down.")
    }

    @Test func summaryWithThreeDeclines() {
        #expect(app("a", impressionsDelta: -0.1, retentionDeltaPoints: -2, reviewDelta: -0.1).attentionSummary
                == "3 of 3 metrics need attention this week. Impressions, retention, and reviews are down.")
    }
}
