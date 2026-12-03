import SwiftUI

/// The one app most worth opening right now, ranked across every app's
/// impressions, retention and reviews.
struct NeedsAttentionCard: View {
    let metrics: AppDashboardMetrics
    let account: APIAccount?
    var iconName: String = "circle.hexagongrid.fill"

    /// The card is always shown, so the label has to say which case this is —
    /// calling a healthy app "needs your attention" would be a lie.
    private var eyebrow: LocalizedStringResource {
        metrics.isDeclining ? "Needs your attention" : "Holding steady"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(eyebrow)
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.85))
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.subheadline.bold())
                    .foregroundStyle(.white.opacity(0.85))
                    .accessibilityHidden(true)
            }

            HStack(spacing: 12) {
                AppIconView(
                    appId: metrics.id,
                    account: account,
                    fallbackSystemName: iconName,
                    size: 44,
                    tint: .white
                )
                .accessibilityHidden(true)
                Text(metrics.appName)
                    .font(.title3.bold())
                    .foregroundStyle(.white)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }

            Text(metrics.attentionSummary)
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.9))
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
        .background(
            LinearGradient(
                colors: [Color(hex: 0x6155F5), Color(hex: 0x39328F)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .clipShape(RoundedRectangle(cornerRadius: 20))
        .shadow(color: Color(hex: 0x39328F).opacity(0.35), radius: 12, y: 6)
        .accessibilityElement(children: .combine)
    }
}

/// Placeholder shown while the ranking is still being worked out, so the card
/// doesn't pop in and shove the list down once metrics land.
struct NeedsAttentionPlaceholder: View {
    let message: LocalizedStringResource
    var isLoading: Bool = false

    var body: some View {
        HStack(spacing: 12) {
            if isLoading {
                ProgressView()
                    .tint(.white)
            } else {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(.white)
                    .accessibilityHidden(true)
            }
            Text(message)
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.9))
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
        .background(
            LinearGradient(
                colors: [Color(hex: 0x6155F5), Color(hex: 0x39328F)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .clipShape(RoundedRectangle(cornerRadius: 20))
        .shadow(color: Color(hex: 0x39328F).opacity(0.35), radius: 12, y: 6)
    }
}

extension Color {
    /// Matches the gradient stops from the design file.
    init(hex: UInt32) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}
