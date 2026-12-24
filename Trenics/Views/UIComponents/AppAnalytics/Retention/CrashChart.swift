import SwiftUI
import Charts

struct CrashChart: View {
    let points: [TrendPoint]

    var body: some View {
        Chart(points) { point in
            BarMark(
                x: .value("Date", point.date),
                y: .value("Crashes", point.value)
            )
            .foregroundStyle(.red.opacity(0.75))
        }
        .chartYAxis {
            AxisMarks {
                AxisGridLine()
                AxisValueLabel()
                    .foregroundStyle(Color.textSecondary)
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
        .frame(height: 160)
        // Axis labels collide past this size; the data itself reaches VoiceOver
        // through the spoken summary and the Audio Graph below.
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .chartAccessibility(DateSeriesChartDescriptor(
            title: String(localized: "Crashes over time"),
            valueTitle: String(localized: "Crashes"),
            series: [.init(name: String(localized: "Crashes"), points: points)]
        ))
    }
}
