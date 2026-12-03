import SwiftUI

struct ReviewTrendSection: View {
    let trend: [(date: Date, average: Double, count: Int)]

    var body: some View {
        AnalyticsSection(
            title: "Rating over time",
            subtitle: "A rating dip alongside a volume spike usually means a release regression"
        ) {
            ReviewTrendChart(points: trend)
            ExplainerRow(
                facts: facts,
                fallback: """
                The line is your average rating per day and the bars are how many reviews \
                arrived. A dip in the line at the same time as a jump in the bars usually means \
                a release upset people, because unhappy users write reviews in bursts.
                """
            )
        }
    }

    private var facts: String {
        let averages = trend.map(\.average)
        let counts = trend.map(\.count)
        let mean = averages.reduce(0, +) / Double(averages.count)
        return """
        Days covered: \(trend.count)
        Average rating across those days: \(String(format: "%.2f", mean))
        First day average: \(String(format: "%.2f", averages.first ?? 0))
        Last day average: \(String(format: "%.2f", averages.last ?? 0))
        Lowest day average: \(String(format: "%.2f", averages.min() ?? 0))
        Total reviews: \(counts.reduce(0, +)), busiest day \(counts.max() ?? 0)
        """
    }
}
