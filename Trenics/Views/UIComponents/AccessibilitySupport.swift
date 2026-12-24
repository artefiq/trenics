import SwiftUI
import Accessibility

// MARK: - Spoken figures

extension MetricDelta {
    /// "up 12.3 percent" rather than "plus 12.3 percent sign", for VoiceOver.
    var spokenDescription: String {
        let amount = String(format: "%.1f", abs(change) * 100)
        if amount == "0.0" { return String(localized: "no change") }
        return change >= 0
            ? String(localized: "up \(amount) percent")
            : String(localized: "down \(amount) percent")
    }
}

/// Counted nouns that read correctly for one as well as many.
enum CountText {
    static func reviews(_ count: Int) -> String {
        count == 1 ? String(localized: "1 review") : String(localized: "\(count) reviews")
    }

    static func stars(_ count: Int) -> String {
        count == 1 ? String(localized: "1 star") : String(localized: "\(count) stars")
    }
}

// MARK: - Announcements

/// Tells VoiceOver about a change that happens away from its cursor.
enum Announce {
    static func post(_ message: String) {
        // Spoken after whatever the triggering tap makes VoiceOver say, so it
        // isn't cut off.
        var text = AttributedString(message)
        text.accessibilitySpeechAnnouncementPriority = .high
        AccessibilityNotification.Announcement(text).post()
    }
}

extension View {
    /// Announces the end of a load: `finished`, or the error when there is one.
    func announcesLoading(
        _ isLoading: Bool,
        finished: LocalizedStringResource,
        error: String? = nil
    ) -> some View {
        onChange(of: isLoading) { wasLoading, isLoading in
            guard wasLoading, !isLoading else { return }
            Announce.post(error ?? String(localized: finished))
        }
    }

    /// Gives a small control the 44-point touch area Apple recommends without
    /// changing how it looks.
    func minimumHitArea() -> some View {
        frame(minWidth: 44, minHeight: 44)
            .contentShape(Rectangle())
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

// MARK: - Charts

/// Colour and stroke for one series, shared by its line and its legend entry.
struct ChartLegend: View {
    struct Entry: Identifiable {
        let name: LocalizedStringResource
        let color: Color
        var dash: [CGFloat] = []
        var isBar = false
        var id: String { name.key }
    }

    let entries: [Entry]

    var body: some View {
        HStack(spacing: 16) {
            ForEach(entries) { entry in
                HStack(spacing: 6) {
                    swatch(entry)
                    Text(entry.name)
                        .font(.caption)
                        .foregroundStyle(.textSecondary)
                }
            }
        }
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private func swatch(_ entry: Entry) -> some View {
        if entry.isBar {
            RoundedRectangle(cornerRadius: 2)
                .fill(entry.color)
                .frame(width: 8, height: 12)
        } else {
            Path { path in
                path.move(to: CGPoint(x: 0, y: 1.5))
                path.addLine(to: CGPoint(x: 22, y: 1.5))
            }
            .stroke(entry.color, style: StrokeStyle(lineWidth: 2.5, dash: entry.dash))
            .frame(width: 22, height: 3)
        }
    }
}

extension View {
    /// Makes a date chart one VoiceOver stop that says where each series
    /// started, ended and peaked, with the Audio Graph for the detail.
    ///
    /// Left alone, Swift Charts merges the marks of a busy chart into ranges
    /// such as "varies between 2,825 and 132, 2 Metrics", which drops the
    /// labels on the points and mixes the series together.
    func chartAccessibility(_ descriptor: DateSeriesChartDescriptor) -> some View {
        accessibilityElement(children: .ignore)
            .accessibilityLabel(descriptor.title)
            .accessibilityValue(descriptor.spokenSummary)
            .accessibilityChartDescriptor(descriptor)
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

    /// "Impressions: from 2.8K on 24 Nov to 1.8K on 22 Dec, highest 3.1K on 12 Dec."
    var spokenSummary: String {
        series.compactMap { item in
            guard let first = item.points.min(by: { $0.date < $1.date }),
                  let last = item.points.max(by: { $0.date < $1.date }),
                  let peak = item.points.max(by: { $0.value < $1.value }) else { return nil }
            func day(_ point: TrendPoint) -> String {
                point.date.formatted(.dateTime.day().month(.wide))
            }
            if item.points.count == 1 {
                return String(localized: "\(item.name): \(formatValue(first.value)) on \(day(first)).")
            }
            return String(localized: "\(item.name): from \(formatValue(first.value)) on \(day(first)) to \(formatValue(last.value)) on \(day(last)), highest \(formatValue(peak.value)) on \(day(peak)).")
        }
        .joined(separator: " ")
    }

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
            summary: spokenSummary,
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
