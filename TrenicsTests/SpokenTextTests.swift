import Foundation
import Testing
@testable import Trenics

/// What VoiceOver says, where the wording is built in code.
@MainActor
struct SpokenTextTests {
    @Test func countsReadCorrectlyForOneAndMany() {
        #expect(CountText.reviews(1) == "1 review")
        #expect(CountText.reviews(0) == "0 reviews")
        #expect(CountText.reviews(12) == "12 reviews")
        #expect(CountText.stars(1) == "1 star")
        #expect(CountText.stars(5) == "5 stars")
    }

    @Test func aChangeThatRoundsToZeroIsNoChange() {
        #expect(DeltaLabel.points(0.2).spoken == "no change")
        #expect(DeltaLabel.percent(-0.001).spoken == "no change")
        #expect(DeltaLabel.stars(0.01).spoken == "no change")
        #expect(MetricDelta(change: 0.0001, lowerIsBetter: false).spokenDescription == "no change")
    }

    @Test func realChangesSayTheirDirection() {
        #expect(DeltaLabel.points(-2).spoken == "down 2 points")
        #expect(MetricDelta(change: 0.123, lowerIsBetter: false).spokenDescription == "up 12.3 percent")
    }

    @Test func funnelStageIsReadWithItsConversion() {
        let funnel = FunnelView(stages: [
            FunnelStage(label: "Impressions", value: 1000),
            FunnelStage(label: "Product Page Views", value: 224),
            FunnelStage(label: "Downloads", value: 0)
        ])
        #expect(funnel.spokenValue(at: 0) == "\(1000.0.compactFormatted), 22.4% convert to Product Page Views")
        #expect(funnel.spokenValue(at: 1) == "224, 0.0% convert to Downloads")
        #expect(funnel.spokenValue(at: 2) == "0")
    }

    @Test func chartSummaryKeepsSeriesApart() throws {
        let start = try #require(ASCDate.parse("2026-12-01"))
        func point(_ day: Int, _ value: Double) -> TrendPoint {
            TrendPoint(date: start.addingTimeInterval(Double(day) * 86_400), value: value)
        }
        let descriptor = DateSeriesChartDescriptor(
            title: "Chart",
            valueTitle: "Count",
            series: [
                .init(name: "Impressions", points: [point(0, 100), point(1, 300), point(2, 200)]),
                .init(name: "Downloads", points: [point(0, 5)]),
                .init(name: "Empty", points: [])
            ],
            formatValue: { "\(Int($0))" }
        )
        let summary = descriptor.spokenSummary
        #expect(summary.contains("Impressions: from 100 on"))
        #expect(summary.contains("to 200 on"))
        #expect(summary.contains("highest 300 on"))
        #expect(summary.contains("Downloads: 5 on"))
        #expect(!summary.contains("Empty"))
    }
}
