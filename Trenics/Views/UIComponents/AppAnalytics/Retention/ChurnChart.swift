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
                .opacity(0.6)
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
    }
}
