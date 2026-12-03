import SwiftUI

struct ImpressionsHeadlineSection: View {
    let metrics: DiscoveryMetrics

    var body: some View {
        AnalyticsSection(title: "Headline numbers", subtitle: "The period at a glance", showsDivider: false) {
            StatCardRow {
                StatCard(
                    title: "Impressions",
                    value: metrics.impressions.compactFormatted,
                    delta: metrics.impressionsDelta
                )
                StatCard(
                    title: "Downloads",
                    value: metrics.downloads.compactFormatted,
                    delta: metrics.downloadsDelta
                )
                StatCard(
                    title: "Conversion",
                    value: metrics.conversionRate.percentFormatted,
                    caption: "Impression → download"
                )
            }
        }
    }
}
