import SwiftUI
import Charts

struct RetentionCurveChart: View {
    let points: [RetentionPoint]

    var body: some View {
        Chart(points) { point in
            LineMark(
                x: .value("Day", point.day),
                y: .value("Retained", point.rate)
            )
            .foregroundStyle(Color("primaryPurple"))
            .interpolationMethod(.monotone)

            AreaMark(
                x: .value("Day", point.day),
                y: .value("Retained", point.rate)
            )
            .foregroundStyle(
                LinearGradient(
                    colors: [Color("primaryPurple").opacity(0.3), .clear],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .interpolationMethod(.monotone)

            PointMark(
                x: .value("Day", point.day),
                y: .value("Retained", point.rate)
            )
            .foregroundStyle(Color("primaryPurple"))
            .annotation(position: .top) {
                Text(point.rate.percentFormatted)
                    .font(.caption2.bold())
                    .foregroundStyle(.secondary)
            }
        }
        .chartXAxis {
            AxisMarks(values: points.map(\.day)) { value in
                AxisGridLine()
                AxisValueLabel {
                    if let day = value.as(Int.self) {
                        Text("D\(day)")
                    }
                }
            }
        }
        .chartYAxis {
            AxisMarks { value in
                AxisGridLine()
                AxisValueLabel {
                    if let rate = value.as(Double.self) {
                        Text(rate.percentFormatted)
                    }
                }
            }
        }
        .chartYScale(domain: 0...1)
        .frame(height: 200)
    }
}
