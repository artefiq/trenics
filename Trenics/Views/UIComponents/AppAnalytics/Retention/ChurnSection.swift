import SwiftUI

struct ChurnSection: View {
    let metrics: RetentionMetrics

    var body: some View {
        AnalyticsSection(
            title: "Engagement vs churn",
            subtitle: "Deletions plotted against sessions over the same window"
        ) {
            ChurnChart(
                sessions: metrics.sessionSeries,
                deletions: metrics.deletionSeries
            )
            ExplainerRow(
                facts: """
                Sessions per day: \(ExplainerFacts.series(metrics.sessionSeries))
                Deletions per day: \(ExplainerFacts.series(metrics.deletionSeries))
                """,
                fallback: """
                The line is how much your app is being used; the bars are people removing it. \
                Seen together they tell a fuller story than either alone — deletions climbing \
                while sessions fall is churn, whereas both climbing usually just means growth.
                """
            )
        }
    }
}
