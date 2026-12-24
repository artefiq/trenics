import SwiftUI

struct FunnelView: View {
    let stages: [FunnelStage]

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(stages.enumerated()), id: \.element.id) { index, stage in
                VStack(spacing: 0) {
                    FunnelBar(
                        stage: stage,
                        widthFraction: fraction(for: stage),
                        tint: tint(for: index)
                    )
                    if index < stages.count - 1 {
                        ConversionConnector(rate: conversionRate(from: index))
                    }
                }
                // One stop per stage, so the conversion rate is never heard
                // apart from the stage it belongs to.
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(stage.label)
                .accessibilityValue(spokenValue(at: index))
            }
        }
    }

    /// "67.3K, 22.4% convert to Product Page Views", for VoiceOver.
    func spokenValue(at index: Int) -> String {
        let figure = stages[index].value.compactFormatted
        guard let rate = conversionRate(from: index) else { return figure }
        return String(localized: "\(figure), \(rate.percentFormatted) convert to \(stages[index + 1].label)")
    }

    private var peak: Double { stages.map(\.value).max() ?? 0 }

    private func fraction(for stage: FunnelStage) -> Double {
        guard peak > 0 else { return 0 }
        // Floor the width so a tiny final stage is still readable.
        return max(0.18, stage.value / peak)
    }

    private func conversionRate(from index: Int) -> Double? {
        guard index + 1 < stages.count, stages[index].value > 0 else { return nil }
        return stages[index + 1].value / stages[index].value
    }

    private func tint(for index: Int) -> Color {
        let shades = [
            Color("primaryPurple"),
            Color("primaryPurple").opacity(0.75),
            Color("primaryPurple").opacity(0.55)
        ]
        return shades[min(index, shades.count - 1)]
    }
}

private struct FunnelBar: View {
    let stage: FunnelStage
    let widthFraction: Double
    let tint: Color
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        // The text sits above the bar, not on it: the fill can end anywhere
        // under a label, and no single text colour reads on both halves.
        VStack(alignment: .leading, spacing: 6) {
            // Label and figure share a line normally, and stack at the
            // accessibility sizes so neither is cut short.
            let layout = dynamicTypeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
                : AnyLayout(HStackLayout(alignment: .firstTextBaseline))
            layout {
                Text(stage.label)
                    .font(.caption.bold())
                if !dynamicTypeSize.isAccessibilitySize { Spacer() }
                Text(stage.value.compactFormatted)
                    .font(.subheadline.bold())
            }
            .fixedSize(horizontal: false, vertical: true)

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 8)
                        .fill(tint.opacity(0.18))
                    RoundedRectangle(cornerRadius: 8)
                        .fill(tint)
                        .frame(width: geo.size.width * widthFraction)
                }
            }
            .frame(height: 28)
        }
    }
}

private struct ConversionConnector: View {
    let rate: Double?

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "arrow.down")
                .font(.caption2)
            Text(rate.map { "\($0.percentFormatted) convert" } ?? "—")
                .font(.caption2.bold())
        }
        .foregroundStyle(.textSecondary)
        .padding(.vertical, 8)
    }
}
