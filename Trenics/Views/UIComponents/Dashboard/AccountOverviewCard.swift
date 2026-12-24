import SwiftUI

/// Account-wide overview at the top of the dashboard. It starts as one row of
/// totals so *Needs attention* stays on the first screen, and opens on tap to
/// the summary and the best- and lowest-rated apps.
struct AccountOverviewCard: View {
    let summary: AccountSummary
    let insight: InsightSummary?
    let isLoading: Bool
    let isGeneratingInsight: Bool
    let insightUnavailableMessage: String?

    @State private var isExpanded = false
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(alignment: .leading, spacing: isExpanded ? 16 : 12) {
            if isLoading && !summary.hasData {
                header
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    message("Gathering your numbers…")
                }
            } else if !summary.hasData {
                header
                message("No reviews yet across your apps, so there's nothing to summarise.")
            } else {
                // The part that's always visible is one button that reads the
                // totals and opens or closes the rest. Its touch area reaches
                // the card's edges.
                Button(action: toggle) {
                    VStack(alignment: .leading, spacing: isExpanded ? 16 : 12) {
                        header
                        statRow
                    }
                    .padding(16)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .ignore)
                .accessibilityAddTraits(.isButton)
                .accessibilityLabel(spokenTotals)
                .accessibilityValue(isExpanded ? "Expanded" : "Collapsed")
                .accessibilityHint(isExpanded ? "Hides the summary" : "Shows the summary and standout apps")
                .accessibilityAction { toggle() }
                .accessibilitySortPriority(1)
                .padding(-16)
                if isExpanded {
                    Divider()
                    narrative
                    if summary.bestApp != nil || summary.worstApp != nil {
                        standouts
                    }
                    footnote
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .accessibilityElement(children: .contain)
        .background(Color.cardBG)
        .clipShape(RoundedRectangle(cornerRadius: 24))
        .shadow(color: Color.black.opacity(0.1), radius: 10, x: 0, y: 3)
    }

    private func toggle() {
        guard summary.hasData else { return }
        withAnimation(.snappy) { isExpanded.toggle() }
    }

    private var spokenTotals: String {
        let apps = summary.appCount == 1
            ? String(localized: "1 app") : String(localized: "\(summary.appCount) apps")
        let average = String(format: "%.2f", summary.averageRating)
        let reviews = CountText.reviews(summary.totalReviews)
        return String(localized: "Overview: \(apps), average score \(average), \(reviews)")
    }

    // MARK: Pieces

    private var header: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text("Overview")
                .font(.headline)
                .fontWeight(.bold)
            Spacer()
            if isLoading && summary.hasData {
                ProgressView().controlSize(.small)
            } else if let fetchedAt = summary.fetchedAt, isExpanded {
                LastUpdatedLabel(date: fetchedAt)
            }
            if summary.hasData {
                Image(systemName: "chevron.down")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.textSecondary)
                    .rotationEffect(.degrees(isExpanded ? 180 : 0))
                    .accessibilityHidden(true)
            }
        }
    }

    @ViewBuilder
    private var statRow: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 6) { stats(dividers: false) }
        } else {
            HStack(alignment: .top, spacing: 0) { stats(dividers: true) }
        }
    }

    @ViewBuilder
    private func stats(dividers: Bool) -> some View {
        stat(
            value: "\(summary.appCount)",
            label: summary.appCount == 1 ? "App" : "Apps"
        )
        if dividers { divider }
        stat(
            value: String(format: "%.2f", summary.averageRating),
            label: "Avg. score",
            accent: Color("primaryPurple")
        )
        if dividers { divider }
        stat(
            value: "\(summary.totalReviews)",
            label: "Reviews"
        )
    }

    private func stat(value: String, label: LocalizedStringResource, accent: Color? = nil) -> some View {
        // Value and label share a line at the accessibility sizes, so the
        // three totals don't fill a whole screen.
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 8))
            : AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
        return layout {
            Text(value)
                .scaledSystemFont(size: 22, relativeTo: .title2, weight: .bold, design: .rounded)
                .foregroundColor(accent ?? .primary)
                .minimumScaleFactor(0.6)
                .lineLimit(1)
            Text(label)
                .font(.caption)
                .foregroundColor(.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var divider: some View {
        Rectangle()
            .fill(Color.secondary.opacity(0.15))
            .frame(width: 1, height: 36)
            .padding(.horizontal, 8)
    }

    @ViewBuilder
    private var narrative: some View {
        if isGeneratingInsight {
            AIThinkingRow(style: .insight, text: "Looking across your apps…")
        } else if let insight {
            VStack(alignment: .leading, spacing: 6) {
                Text(insight.headline)
                    .font(.headline)
                    .fixedSize(horizontal: false, vertical: true)
                Text(insight.detail)
                    .font(.subheadline)
                    .foregroundColor(.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        } else {
            // Falls back to a plain factual sentence when Apple Intelligence
            // isn't available, so the card is never just numbers.
            Text(fallbackNarrative)
                .font(.subheadline)
                .foregroundColor(.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var fallbackNarrative: String {
        let average = String(format: "%.2f", summary.averageRating)
        var sentence = summary.appCount == 1
            ? String(localized: "Across 1 app you have \(summary.totalReviews) reviews averaging \(average) out of 5.")
            : String(localized: "Across \(summary.appCount) apps you have \(summary.totalReviews) reviews averaging \(average) out of 5.")
        if summary.recentReviews > 0 {
            sentence += " " + String(
                localized: "\(summary.recentReviews) arrived in the last \(AccountSummaryLoader.periodDays) days."
            )
        }
        if let message = insightUnavailableMessage {
            sentence += " \(message)"
        }
        return sentence
    }

    @ViewBuilder
    private var standouts: some View {
        VStack(spacing: 8) {
            if let best = summary.bestApp {
                standoutRow(
                    icon: "arrow.up.right",
                    tint: .green,
                    label: "Best rated",
                    snapshot: best
                )
            }
            // Only worth showing when it's a different app from the best.
            if let worst = summary.worstApp, worst.id != summary.bestApp?.id {
                standoutRow(
                    icon: "arrow.down.right",
                    tint: .orange,
                    // Not "Needs attention": that card ranks on all three
                    // metrics and can name a different app.
                    label: "Lowest rated",
                    snapshot: worst
                )
            }
        }
    }

    private func standoutRow(
        icon: String,
        tint: Color,
        label: LocalizedStringResource,
        snapshot: AppRatingSnapshot
    ) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.caption.bold())
                .foregroundColor(tint)
                .frame(width: 20, height: 20)
                .background(Circle().fill(tint.opacity(0.12)))

            VStack(alignment: .leading, spacing: 1) {
                Text(label)
                    .font(.caption2)
                    .foregroundColor(.textSecondary)
                Text(snapshot.appName)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
            }

            Spacer(minLength: 8)

            Text(String(format: "%.2f", snapshot.average))
                .font(.subheadline.bold().monospacedDigit())
            Text("(\(snapshot.reviewCount))")
                .font(.caption2)
                .foregroundColor(.textSecondary)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(String(localized: label)): \(snapshot.appName)"))
        .accessibilityValue(
            "\(String(format: "%.2f", snapshot.average)) out of 5, \(CountText.reviews(snapshot.reviewCount))"
        )
    }

    @ViewBuilder
    private var footnote: some View {
        VStack(alignment: .leading, spacing: 4) {
            // The API exposes written reviews, not the App Store's lifetime
            // star distribution, so the number is labelled for what it is.
            Text("Scores are averaged from written reviews, not the App Store's overall rating.")
                .font(.caption2)
                .foregroundColor(.textSecondary)
            if !summary.failedAppNames.isEmpty {
                Text("Couldn't load reviews for \(summary.failedAppNames.joined(separator: ", ")).")
                    .font(.caption2)
                    .foregroundColor(.warningText)
            }
            if insight != nil {
                OnDeviceBadge()
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func message(_ text: String) -> some View {
        Text(text)
            .font(.subheadline)
            .foregroundColor(.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}
