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
            }
            ForEach(deletions) { point in
                BarMark(
                    x: .value("Date", point.date),
                    y: .value("Count", point.value)
                )
                .foregroundStyle(by: .value("Metric", "Deletions"))
                .opacity(0.75)
            }
        }
        .chartForegroundStyleScale([
            "Sessions": Color("primaryPurple"),
            "Deletions": Color.red
        ])
        .chartLegend(position: .bottom, alignment: .leading) {
            ChartLegend(entries: [
                .init(name: "Sessions", color: Color("primaryPurple")),
                .init(name: "Deletions", color: .red.opacity(0.75), isBar: true)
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
            title: String(localized: "Sessions and deletions over time"),
            valueTitle: String(localized: "Count"),
            series: [
                .init(name: String(localized: "Sessions"), points: sessions),
                .init(name: String(localized: "Deletions"), points: deletions)
            ]
        ))
    }
}
