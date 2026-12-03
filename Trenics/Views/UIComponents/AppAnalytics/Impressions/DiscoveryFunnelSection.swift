import SwiftUI

struct DiscoveryFunnelSection: View {
    let metrics: DiscoveryMetrics

    var body: some View {
        AnalyticsSection(title: "Discovery funnel", subtitle: "Where people drop off between seeing and installing") {
            FunnelView(stages: metrics.funnel)
            ExplainerRow(
                facts: """
                Impressions: \(Int(metrics.impressions))
                Product page views: \(Int(metrics.pageViews))
                Downloads: \(Int(metrics.downloads))
                Impression to download conversion: \(metrics.conversionRate.percentFormatted)
                Product page view to download conversion: \(metrics.pageConversionRate.percentFormatted)
                """,
                fallback: """
                The funnel follows one journey: your app is seen, someone opens the product page, \
                and then installs. The percentage between each bar is how many people carried on to \
                the next step. A steep drop tells you which step is losing people.
                """
            )
        }
    }
}
