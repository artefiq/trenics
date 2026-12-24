import SwiftUI

/// One row in "Your Apps": the app, then its three headline figures.
///
/// Figures arrive per app rather than with the list, so the card renders in
/// three states — loading, loaded (whole or partial), and failed — without
/// changing height enough to make the list jump.
struct AppMetricCard: View {
    let app: AppItemModel
    let metrics: AppDashboardMetrics?
    let isLoading: Bool
    var account: APIAccount?

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(spacing: 14) {
            HStack(spacing: 14) {
                AppIconView(
                    appId: app.id,
                    account: account,
                    fallbackSystemName: app.iconName
                )
                Text(app.name)
                    .font(.headline)
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? 3 : 1)
                Spacer(minLength: 8)
                Image(systemName: "chevron.right")
                    .font(.subheadline)
                    .foregroundStyle(.textSecondary)
                    .accessibilityHidden(true)
            }

            Divider()

            if let message = metrics?.errorMessage {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.caption)
                        .foregroundStyle(.orange)
                    Text(message)
                        .font(.caption)
                        .foregroundStyle(.textSecondary)
                        .lineLimit(2)
                    Spacer(minLength: 0)
                }
            } else {
                // Three columns can't fit side by side at the accessibility
                // text sizes, so they stack instead of truncating.
                let layout = dynamicTypeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
                    : AnyLayout(HStackLayout(alignment: .top, spacing: 12))
                layout {
                    MetricColumn(
                        value: metrics?.impressions.map { $0.compactFormatted },
                        delta: metrics?.impressionsDelta.map { DeltaLabel.percent($0) },
                        label: "Impressions",
                        isLoading: isLoading
                    )
                    MetricColumn(
                        value: metrics?.retention.map { String(format: "%.0f%%", $0 * 100) },
                        delta: metrics?.retentionDeltaPoints.map { DeltaLabel.points($0) },
                        label: "Retention",
                        isLoading: isLoading
                    )
                    MetricColumn(
                        value: metrics?.reviewAverage.map { String(format: "%.1f", $0) },
                        delta: metrics?.reviewDelta.map { DeltaLabel.stars($0) },
                        label: "Reviews",
                        isLoading: isLoading
                    )
                }
            }
        }
        .padding(16)
        .background(Color.cardBG)
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .shadow(color: .black.opacity(0.06), radius: 6, y: 3)
        // One stop per app for VoiceOver: the name, then its three figures.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(app.name)
        .accessibilityValue(spokenFigures)
    }

    private var spokenFigures: String {
        if let message = metrics?.errorMessage { return message }
        if isLoading && metrics == nil { return String(localized: "Loading figures") }
        func part(_ name: String, _ value: String?, _ delta: DeltaLabel?) -> String {
            guard let value else { return String(localized: "\(name) not available") }
            guard let delta else { return "\(name) \(value)" }
            return "\(name) \(value), \(delta.spoken)"
        }
        return [
            part(String(localized: "Impressions"), metrics?.impressions.map { $0.compactFormatted },
                 metrics?.impressionsDelta.map { DeltaLabel.percent($0) }),
            part(String(localized: "Retention"), metrics?.retention.map { String(format: "%.0f%%", $0 * 100) },
                 metrics?.retentionDeltaPoints.map { DeltaLabel.points($0) }),
            part(String(localized: "Reviews"), metrics?.reviewAverage.map { String(format: "%.1f", $0) },
                 metrics?.reviewDelta.map { DeltaLabel.stars($0) })
        ].joined(separator: "; ")
    }
}

/// A formatted change plus whether it is good news, so the column doesn't have
/// to know that falling deletions are good and falling reviews are not.
struct DeltaLabel: Equatable {
    let text: String
    /// The same change in words, for VoiceOver.
    let spoken: String
    let isPositive: Bool

    static func percent(_ change: Double) -> DeltaLabel {
        let amount = String(format: "%.0f", abs(change) * 100)
        return DeltaLabel(
            text: String(format: "%@%.0f%%", change >= 0 ? "+" : "−", abs(change) * 100),
            spoken: Double(amount) == 0
                ? String(localized: "no change")
                : change >= 0 ? String(localized: "up \(amount) percent") : String(localized: "down \(amount) percent"),
            isPositive: change >= 0
        )
    }

    static func points(_ change: Double) -> DeltaLabel {
        let amount = String(format: "%.0f", abs(change))
        return DeltaLabel(
            text: String(format: "%@%.0fpt", change >= 0 ? "+" : "−", abs(change)),
            spoken: Double(amount) == 0
                ? String(localized: "no change")
                : change >= 0 ? String(localized: "up \(amount) points") : String(localized: "down \(amount) points"),
            isPositive: change >= 0
        )
    }

    static func stars(_ change: Double) -> DeltaLabel {
        let amount = String(format: "%.1f", abs(change))
        return DeltaLabel(
            text: String(format: "%@%.1f", change >= 0 ? "+" : "−", abs(change)),
            spoken: Double(amount) == 0
                ? String(localized: "no change")
                : change >= 0 ? String(localized: "up \(amount) stars") : String(localized: "down \(amount) stars"),
            isPositive: change >= 0
        )
    }
}

private struct MetricColumn: View {
    let value: String?
    let delta: DeltaLabel?
    let label: LocalizedStringResource
    let isLoading: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                if let value {
                    Text(value)
                        .scaledSystemFont(size: 19, relativeTo: .title3, weight: .bold, design: .rounded)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                } else if isLoading {
                    RoundedRectangle(cornerRadius: 4)
                        .fill(Color.secondary.opacity(0.15))
                        .frame(width: 44, height: 17)
                } else {
                    // A dash, not a zero — zero is a real value for these.
                    Text("—")
                        .scaledSystemFont(size: 19, relativeTo: .title3, weight: .bold, design: .rounded)
                        .foregroundStyle(.textSecondary)
                }

                if let delta {
                    Text(delta.text)
                        .font(.caption.bold())
                        .foregroundStyle(delta.isPositive ? Color.positiveText : Color.negativeText)
                        .lineLimit(1)
                }
            }
            Text(label)
                .font(.caption)
                .foregroundStyle(.textSecondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
