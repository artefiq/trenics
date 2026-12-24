import SwiftUI
import Charts
import Accessibility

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
            .accessibilityHidden(true)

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
            .accessibilityHidden(true)

            PointMark(
                x: .value("Day", point.day),
                y: .value("Retained", point.rate)
            )
            .foregroundStyle(Color("primaryPurple"))
            .accessibilityLabel(String(localized: "Day \(point.day)"))
            .accessibilityValue(String(localized: "\(point.rate.percentFormatted) still using the app"))
            .annotation(position: .top) {
                Text(point.rate.percentFormatted)
                    .font(.caption2.bold())
                    .foregroundStyle(.textSecondary)
            }
        }
        .chartXAxis {
            AxisMarks(values: points.map(\.day)) { value in
                AxisGridLine()
                // Centred under the tick: leading-aligned, the last day's label
                // runs into the y-axis and gets clipped.
                AxisValueLabel(anchor: .top) {
                    if let day = value.as(Int.self) {
                        Text("D\(day)")
                            .foregroundStyle(.textSecondary)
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
                            .foregroundStyle(.textSecondary)
                    }
                }
            }
        }
        .chartYScale(domain: 0...1)
        .frame(height: 200)
        // Axis labels collide past this size; the data itself reaches VoiceOver
        // through the per-point labels and the Audio Graph below.
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .accessibilityChartDescriptor(RetentionCurveDescriptor(points: points))
    }
}

/// Audio Graph for the curve: days since install against the share retained.
private struct RetentionCurveDescriptor: AXChartDescriptorRepresentable {
    let points: [RetentionPoint]

    func makeChartDescriptor() -> AXChartDescriptor {
        let days = points.map { Double($0.day) }
        let first = days.min() ?? 0
        let xAxis = AXNumericDataAxisDescriptor(
            title: String(localized: "Days since install"),
            range: first...max(days.max() ?? 0, first + 1),
            gridlinePositions: []
        ) { String(localized: "Day \(Int($0))") }
        let yAxis = AXNumericDataAxisDescriptor(
            title: String(localized: "Still using the app"),
            range: 0...1,
            gridlinePositions: []
        ) { $0.percentFormatted }
        return AXChartDescriptor(
            title: String(localized: "Retention curve"),
            summary: nil,
            xAxis: xAxis,
            yAxis: yAxis,
            additionalAxes: [],
            series: [AXDataSeriesDescriptor(
                name: String(localized: "Retention"),
                isContinuous: true,
                dataPoints: points.map { AXDataPoint(x: Double($0.day), y: $0.rate) }
            )]
        )
    }
}
