import SwiftUI

struct RatingHeroSection: View {
    let metrics: ReviewMetrics
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        AnalyticsSection(title: "Ratings", showsDivider: false) {
            // Side by side normally; stacked at the accessibility sizes, where
            // the histogram would otherwise be squeezed to nothing.
            let layout = dynamicTypeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 16))
                : AnyLayout(HStackLayout(alignment: .top, spacing: 20))
            layout {
                VStack(spacing: 4) {
                    Text(String(format: "%.2f", metrics.average))
                        .scaledSystemFont(size: 44, relativeTo: .largeTitle, weight: .bold, design: .rounded)
                        .minimumScaleFactor(0.6)
                        .lineLimit(1)
                    StarRatingView(rating: Int(metrics.average.rounded()), size: 14)
                    Text(CountText.reviews(metrics.total))
                        .font(.caption2)
                        .foregroundStyle(.textSecondary)
                    if let delta = metrics.averageDelta {
                        HStack(spacing: 3) {
                            Image(systemName: delta.change >= 0 ? "arrow.up.right" : "arrow.down.right")
                            Text(delta.formatted)
                        }
                        .font(.caption2.bold())
                        .foregroundStyle(delta.isPositive ? Color.positiveText : Color.negativeText)
                    }
                }
                .frame(width: dynamicTypeSize.isAccessibilitySize ? nil : 110)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Average rating")
                .accessibilityValue(spokenAverage)

                RatingHistogramView(buckets: metrics.histogram)
            }
            ExplainerRow(
                facts: """
                Average review score: \(String(format: "%.2f", metrics.average)) out of 5
                Total reviews in this period: \(metrics.total)
                Star breakdown: \(metrics.histogram.map { "\($0.stars) star: \($0.count)" }.joined(separator: ", "))
                Change vs the previous period: \(metrics.averageDelta?.formatted ?? "not available")
                """,
                fallback: """
                The big number is the average of the written reviews in this period, and the bars \
                show how many landed on each star. A healthy app is usually top-heavy; a bulge at \
                one star means a specific complaint rather than general dissatisfaction.
                """
            )
        }
        .padding(16)
        .background(Color.cardBG)
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .shadow(color: .black.opacity(0.05), radius: 4, y: 2)
    }

    private var spokenAverage: String {
        let average = String(format: "%.2f", metrics.average)
        var text = String(localized: "\(average) out of 5, from \(CountText.reviews(metrics.total))")
        if let delta = metrics.averageDelta { text += ", " + delta.spokenDescription }
        return text
    }
}
