import SwiftUI
import Charts

struct DiscoveryTrendChart: View {
    let impressions: [TrendPoint]
    let downloads: [TrendPoint]

    var body: some View {
        Chart {
            ForEach(impressions) { point in
                LineMark(
                    x: .value("Date", point.date),
                    y: .value("Count", point.value),
                    series: .value("Metric", "Impressions")
                )
                .foregroundStyle(by: .value("Metric", "Impressions"))
                .interpolationMethod(.monotone)
            }
            ForEach(downloads) { point in
                LineMark(
                    x: .value("Date", point.date),
                    y: .value("Count", point.value),
                    series: .value("Metric", "Downloads")
                )
                .foregroundStyle(by: .value("Metric", "Downloads"))
                .interpolationMethod(.monotone)
            }
        }
        .chartForegroundStyleScale([
            "Impressions": Color("primaryPurple"),
            "Downloads": Color.orange
        ])
        .chartLegend(position: .bottom)
        .chartYAxis {
            AxisMarks { value in
                AxisGridLine()
                AxisValueLabel {
                    if let number = value.as(Double.self) {
                        Text(number.compactFormatted)
                    }
                }
            }
        }
        .frame(height: 200)
    }
}
