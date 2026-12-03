import SwiftUI

struct SentimentSection: View {
    let counts: [ReviewSentiment: Int]

    var body: some View {
        AnalyticsSection(title: "Sentiment", subtitle: "Tap a filter below to narrow the list") {
            SentimentDonutView(counts: counts)
            ExplainerRow(
                facts: ReviewSentiment.allCases
                    .map { "\($0.label): \(counts[$0] ?? 0) reviews" }
                    .joined(separator: ", "),
                fallback: """
                Reviews grouped by tone: four and five stars count as positive, three as neutral, \
                and one or two as negative. The split matters more than the average — a mix of \
                fives and ones averages the same as a pile of threes but means something very \
                different.
                """
            )
        }
    }
}
