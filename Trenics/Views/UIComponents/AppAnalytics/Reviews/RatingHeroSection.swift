import SwiftUI

struct RatingHeroSection: View {
    let metrics: ReviewMetrics

    var body: some View {
        AnalyticsSection(title: "Ratings", showsDivider: false) {
            HStack(alignment: .top, spacing: 20) {
                VStack(spacing: 4) {
                    Text(String(format: "%.2f", metrics.average))
                        .font(.system(size: 44, weight: .bold, design: .rounded))
                    StarRatingView(rating: Int(metrics.average.rounded()), size: 14)
                    Text("\(metrics.total) reviews")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    if let delta = metrics.averageDelta {
                        HStack(spacing: 3) {
                            Image(systemName: delta.change >= 0 ? "arrow.up.right" : "arrow.down.right")
                            Text(delta.formatted)
                        }
                        .font(.caption2.bold())
                        .foregroundStyle(delta.isPositive ? .green : .red)
                    }
                }
                .frame(width: 110)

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
}
