import SwiftUI

struct DiscoveryTrendSection: View {
    let metrics: DiscoveryMetrics

    var body: some View {
        AnalyticsSection(title: "Impressions vs downloads", subtitle: "Spikes and dips lined up on one timeline") {
            DiscoveryTrendChart(
                impressions: metrics.impressionSeries,
                downloads: metrics.downloadSeries
            )
            ExplainerRow(
                facts: """
                Impressions per day: \(ExplainerFacts.series(metrics.impressionSeries))
                Downloads per day: \(ExplainerFacts.series(metrics.downloadSeries))
                """,
                fallback: """
                Both lines share one timeline so you can see whether downloads follow \
                impressions. When impressions rise and downloads stay flat, more people are \
                seeing your app without being convinced by it.
                """
            )
        }
    }
}
