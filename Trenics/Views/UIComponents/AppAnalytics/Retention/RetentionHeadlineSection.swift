import SwiftUI

struct RetentionHeadlineSection: View {
    let metrics: RetentionMetrics

    var body: some View {
        AnalyticsSection(title: "Headline numbers", subtitle: "The period at a glance") {
            StatCardRow {
                StatCard(
                    title: "Day 1",
                    value: metrics.day1.map(\.percentFormatted) ?? "—",
                    caption: "Retained"
                )
                StatCard(
                    title: "Day 7",
                    value: metrics.day7.map(\.percentFormatted) ?? "—",
                    caption: "Retained"
                )
                StatCard(
                    title: "Day 28",
                    value: metrics.day28.map(\.percentFormatted) ?? "—",
                    caption: "Retained"
                )
                StatCard(
                    title: "Sessions",
                    value: metrics.sessions.compactFormatted,
                    delta: metrics.sessionsDelta
                )
                StatCard(
                    title: "Deletions",
                    value: metrics.deletions.compactFormatted,
                    delta: metrics.deletionsDelta
                )
                StatCard(
                    title: "Crash rate",
                    value: metrics.crashes > 0 ? metrics.crashRate.percentFormatted : "—",
                    caption: "Per session"
                )
            }
            ExplainerRow(
                facts: """
                Day 1 retention: \(metrics.day1?.percentFormatted ?? "not available")
                Day 7 retention: \(metrics.day7?.percentFormatted ?? "not available")
                Day 28 retention: \(metrics.day28?.percentFormatted ?? "not available")
                Sessions: \(Int(metrics.sessions))
                Deletions: \(Int(metrics.deletions)) out of \(Int(metrics.installs)) installs (\(metrics.deletionRate.percentFormatted))
                Crashes: \(Int(metrics.crashes)), which is \(metrics.crashRate.percentFormatted) per session
                Sessions change vs the previous period: \(metrics.sessionsDelta?.formatted ?? "not available")
                Deletions change vs the previous period: \(metrics.deletionsDelta?.formatted ?? "not available")
                """,
                fallback: """
                Day 1, 7 and 28 are the share of new users still active after that many days. \
                Sessions count how often the app was opened. Deletions are uninstalls — the \
                opposite of retention. Crash rate is crashes per session, and a rise here usually \
                shows up as a retention drop shortly afterwards.
                """
            )
        }
    }
}
