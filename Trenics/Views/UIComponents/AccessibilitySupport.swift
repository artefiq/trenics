import SwiftUI
import Accessibility

// MARK: - Spoken figures

extension MetricDelta {
    /// "up 12.3 percent" rather than "plus 12.3 percent sign", for VoiceOver.
    var spokenDescription: String {
        let amount = String(format: "%.1f", abs(change) * 100)
        return change >= 0
            ? String(localized: "up \(amount) percent")
            : String(localized: "down \(amount) percent")
    }
}

// MARK: - Dynamic Type

/// A system font at a fixed design size that still follows Dynamic Type,
/// scaling the way `relativeTo` does. For the few big rounded figures that
/// don't match any text style.
private struct ScaledSystemFont: ViewModifier {
    @ScaledMetric private var size: CGFloat
    private let weight: Font.Weight
    private let design: Font.Design

    init(size: CGFloat, relativeTo style: Font.TextStyle, weight: Font.Weight, design: Font.Design) {
        _size = ScaledMetric(wrappedValue: size, relativeTo: style)
        self.weight = weight
        self.design = design
    }

    func body(content: Content) -> some View {
        content.font(.system(size: size, weight: weight, design: design))
    }
}

extension View {
    func scaledSystemFont(
        size: CGFloat,
        relativeTo style: Font.TextStyle,
        weight: Font.Weight = .regular,
        design: Font.Design = .default
    ) -> some View {
        modifier(ScaledSystemFont(size: size, relativeTo: style, weight: weight, design: design))
    }
}

// MARK: - Audio Graphs

/// Lets VoiceOver users hear a chart's shape (Audio Graphs) and step through
/// its series, for the charts plotted against dates.
struct DateSeriesChartDescriptor: AXChartDescriptorRepresentable {
    struct Series {
        let name: String
        let points: [TrendPoint]
    }

    let title: String
    let valueTitle: String
    let series: [Series]
    var valueRange: ClosedRange<Double>?
    var formatValue: (Double) -> String = { $0.compactFormatted }

    func makeChartDescriptor() -> AXChartDescriptor {
        let points = series.flatMap(\.points)
        let times = points.map { $0.date.timeIntervalSince1970 }
        let first = times.min() ?? 0
        let last = max(times.max() ?? 0, first + 1)
        let peak = max(points.map(\.value).max() ?? 1, 1)

        let xAxis = AXNumericDataAxisDescriptor(
            title: String(localized: "Date"),
            range: first...last,
            gridlinePositions: []
        ) { Date(timeIntervalSince1970: $0).formatted(date: .abbreviated, time: .omitted) }

        let yAxis = AXNumericDataAxisDescriptor(
            title: valueTitle,
            range: valueRange ?? 0...peak,
            gridlinePositions: [],
            valueDescriptionProvider: formatValue
        )

        return AXChartDescriptor(
            title: title,
            summary: nil,
            xAxis: xAxis,
            yAxis: yAxis,
            additionalAxes: [],
            series: series.map { item in
                AXDataSeriesDescriptor(
                    name: item.name,
                    isContinuous: true,
                    dataPoints: item.points.map {
                        AXDataPoint(x: $0.date.timeIntervalSince1970, y: $0.value)
                    }
                )
            }
        )
    }
}

extension Date {
    /// How chart points name their day to VoiceOver.
    var chartAccessibilityLabel: String {
        formatted(date: .abbreviated, time: .omitted)
    }
}
