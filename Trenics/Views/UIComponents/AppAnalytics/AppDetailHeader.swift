import SwiftUI

/// Icon, name and when the figures were last pulled, above the metric cards.
struct AppDetailHeader: View {
    let app: AppResource
    let account: APIAccount?
    let lastUpdated: Date?
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        // Icon beside the name normally; above it at the accessibility sizes,
        // where the name would otherwise wrap a word per line.
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
            : AnyLayout(HStackLayout(spacing: 14))
        layout {
            AppIconView(appId: app.id, account: account, size: 56)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(app.attributes.name)
                    .font(.title2.bold())
                    .accessibilityAddTraits(.isHeader)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                if account?.isDemo == true {
                    DemoBadge()
                }
                // Real freshness rather than a fixed "just now" — the figures
                // behind these cards are cached for the day, so claiming they
                // were updated this second would be untrue most of the time.
                Text(Self.freshness(lastUpdated))
                    .font(.subheadline)
                    .foregroundStyle(.textSecondary)
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private static func freshness(_ date: Date?) -> String {
        guard let date else { return String(localized: "Not loaded yet") }
        if Date().timeIntervalSince(date) < 120 { return String(localized: "Updated just now") }
        if Calendar.current.isDateInToday(date) {
            let time = date.formatted(date: .omitted, time: .shortened)
            return String(localized: "Updated today at \(time)")
        }
        let relative = date.formatted(.relative(presentation: .named))
        return String(localized: "Updated \(relative)")
    }
}
