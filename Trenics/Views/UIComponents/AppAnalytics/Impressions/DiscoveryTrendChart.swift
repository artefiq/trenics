import SwiftUI
import Charts

struct DiscoveryTrendChart: View {
    let impressions: [TrendPoint]
    let downloads: [TrendPoint]

    /// Dashed as well as orange, so the two lines don't rely on colour alone.
    private static let downloadDash: [CGFloat] = [6, 4]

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
                .lineStyle(StrokeStyle(lineWidth: 2, dash: Self.downloadDash))
                .interpolationMethod(.monotone)
            }
        }
        .chartForegroundStyleScale([
            "Impressions": Color("primaryPurple"),
            "Downloads": Color.orange
        ])
        .chartLegend(position: .bottom, alignment: .leading) {
            ChartLegend(entries: [
                .init(name: "Impressions", color: Color("primaryPurple")),
                .init(name: "Downloads", color: .orange, dash: Self.downloadDash)
            ])
        }
        .chartYAxis {
            AxisMarks { value in
                AxisGridLine()
                AxisValueLabel {
                    if let number = value.as(Double.self) {
                        Text(number.compactFormatted)
                            .foregroundStyle(.textSecondary)
                    }
                }
            }
        }
        .chartXAxis {
            AxisMarks {
                AxisGridLine()
                AxisTick()
                AxisValueLabel()
                    .foregroundStyle(Color.textSecondary)
            }
        }
        .frame(height: 200)
        // Axis labels collide past this size; the data itself reaches VoiceOver
        // through the spoken summary and the Audio Graph below.
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .chartAccessibility(DateSeriesChartDescriptor(
            title: String(localized: "Impressions and downloads over time"),
            valueTitle: String(localized: "Count"),
            series: [
                .init(name: String(localized: "Impressions"), points: impressions),
                .init(name: String(localized: "Downloads"), points: downloads)
            ]
        ))
    }
}
