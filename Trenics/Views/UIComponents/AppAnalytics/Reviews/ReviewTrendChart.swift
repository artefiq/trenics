import SwiftUI
import Charts

struct ReviewTrendChart: View {
    let points: [(date: Date, average: Double, count: Int)]

    var body: some View {
        Chart {
            ForEach(points, id: \.date) { point in
                BarMark(
                    x: .value("Date", point.date),
                    y: .value("Reviews", point.count)
                )
                .foregroundStyle(Color.secondary.opacity(0.25))
            }
            ForEach(points, id: \.date) { point in
                LineMark(
                    x: .value("Date", point.date),
                    y: .value("Rating", point.average)
                )
                .foregroundStyle(Color("primaryPurple"))
                .interpolationMethod(.monotone)
                .symbol(.circle)
            }
        }
        .chartYScale(domain: 0...5)
        .chartYAxis {
            AxisMarks(values: [0, 1, 2, 3, 4, 5]) { value in
                AxisGridLine()
                AxisValueLabel {
                    if let rating = value.as(Int.self) {
                        Text("\(rating)★")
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
        .frame(height: 180)
        // Axis labels collide past this size; the data itself reaches VoiceOver
        // through the spoken summary and the Audio Graph below.
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .chartAccessibility(DateSeriesChartDescriptor(
            title: String(localized: "Average rating over time"),
            valueTitle: String(localized: "Average rating"),
            series: [.init(
                name: String(localized: "Average rating"),
                points: points.map { TrendPoint(date: $0.date, value: $0.average) }
            )],
            valueRange: 0...5,
            formatValue: { String(localized: "\(String(format: "%.1f", $0)) stars") }
        ))
    }
}
