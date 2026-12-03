import SwiftUI
import Charts

struct ChurnChart: View {
    let sessions: [TrendPoint]
    let deletions: [TrendPoint]

    var body: some View {
        Chart {
            ForEach(sessions) { point in
                LineMark(
                    x: .value("Date", point.date),
                    y: .value("Count", point.value),
                    series: .value("Metric", "Sessions")
                )
                .foregroundStyle(by: .value("Metric", "Sessions"))
                .interpolationMethod(.monotone)
                .accessibilityLabel(point.date.chartAccessibilityLabel)
                .accessibilityValue(String(localized: "\(point.value.compactFormatted) sessions"))
            }
            ForEach(deletions) { point in
                BarMark(
                    x: .value("Date", point.date),
                    y: .value("Count", point.value)
                )
                .foregroundStyle(by: .value("Metric", "Deletions"))
                .opacity(0.6)
                .accessibilityLabel(point.date.chartAccessibilityLabel)
                .accessibilityValue(String(localized: "\(point.value.compactFormatted) deletions"))
            }
        }
        .chartForegroundStyleScale([
            "Sessions": Color("primaryPurple"),
            "Deletions": Color.red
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
            title: String(localized: "Sessions and deletions over time"),
            valueTitle: String(localized: "Count"),
            series: [
                .init(name: String(localized: "Sessions"), points: sessions),
                .init(name: String(localized: "Deletions"), points: deletions)
            ]
        ))
    }
}
