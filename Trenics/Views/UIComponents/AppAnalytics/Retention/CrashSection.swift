import SwiftUI

struct CrashSection: View {
    let series: [TrendPoint]

    var body: some View {
        AnalyticsSection(title: "Crashes over time") {
            CrashChart(points: series)
            ExplainerRow(
                facts: "Crashes per day: \(ExplainerFacts.series(series))",
                fallback: """
                How often your app crashed on each day. A sudden spike almost always lines up \
                with a release, so compare the date of a jump against when you last shipped.
                """
            )
        }
    }
}
