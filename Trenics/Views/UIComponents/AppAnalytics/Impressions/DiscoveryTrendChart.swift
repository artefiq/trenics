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
                .accessibilityLabel(point.date.chartAccessibilityLabel)
                .accessibilityValue(String(localized: "\(point.value.compactFormatted) impressions"))
            }
            ForEach(downloads) { point in
                LineMark(
                    x: .value("Date", point.date),
                    y: .value("Count", point.value),
                    series: .value("Metric", "Downloads")
                )
                .foregroundStyle(by: .value("Metric", "Downloads"))
                .interpolationMethod(.monotone)
                .accessibilityLabel(point.date.chartAccessibilityLabel)
                .accessibilityValue(String(localized: "\(point.value.compactFormatted) downloads"))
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
        // Axis labels collide past this size; the data itself reaches VoiceOver
        // through the per-point labels and the Audio Graph below.
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .accessibilityChartDescriptor(DateSeriesChartDescriptor(
            title: String(localized: "Impressions and downloads over time"),
            valueTitle: String(localized: "Count"),
            series: [
                .init(name: String(localized: "Impressions"), points: impressions),
                .init(name: String(localized: "Downloads"), points: downloads)
            ]
        ))
    }
}
