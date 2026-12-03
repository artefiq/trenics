import SwiftUI

struct RetentionCurveSection: View {
    let curve: [RetentionPoint]

    var body: some View {
        AnalyticsSection(title: "Retention curve", subtitle: "Share of installs still active on each day") {
            RetentionCurveChart(points: curve)
            ExplainerRow(
                facts: curve
                    .map { "Day \($0.day) retention: \($0.rate.percentFormatted)" }
                    .joined(separator: "\n"),
                fallback: """
                Each point is the share of people who installed your app and were still using \
                it that many days later. The curve always falls; what matters is how fast. A \
                sharp drop in the first day usually points at onboarding, while a slide later \
                on points at whether the app stays useful.
                """
            )
        }
    }
}
