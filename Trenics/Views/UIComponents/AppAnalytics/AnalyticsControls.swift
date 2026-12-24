import SwiftUI

struct TimeRangePicker: View {
    @Binding var range: AnalyticsTimeRange

    var body: some View {
        Picker("Time range", selection: $range) {
            ForEach(AnalyticsTimeRange.allCases) { option in
                Text(option.label)
                    .accessibilityLabel("\(option.days) days")
                    .tag(option)
            }
        }
        .pickerStyle(.segmented)
    }
}

struct LastUpdatedLabel: View {
    let date: Date?

    var body: some View {
        if let date {
            Text(Self.phrase(for: date))
                .font(.caption2)
                .foregroundStyle(.textSecondary)
        }
    }

    private static func phrase(for date: Date) -> String {
        if Calendar.current.isDateInToday(date) {
            let time = date.formatted(date: .omitted, time: .shortened)
            return String(localized: "Updated today at \(time)")
        }
        let relative = date.formatted(.relative(presentation: .named))
        return String(localized: "Updated \(relative)")
    }
}

struct ErrorBanner: View {
    let error: UserFacingError

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
                .accessibilityLabel("Warning")
            VStack(alignment: .leading, spacing: 6) {
                Text(error.message)
                    .font(.footnote)
                    .fixedSize(horizontal: false, vertical: true)
                ErrorDetailsDisclosure(details: error.details)
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color.orange.opacity(0.12)))
    }
}

/// The raw error behind a friendly message, collapsed by default. Shows
/// nothing when there are no details.
struct ErrorDetailsDisclosure: View {
    let details: String?
    /// Where the "Details" toggle sits. The raw text is always left-aligned.
    var alignment: HorizontalAlignment = .leading
    @State private var isExpanded = false

    var body: some View {
        if let details {
            // A plain toggle rather than DisclosureGroup, whose chevron ignores
            // the tint and stretches to the far edge of the row.
            VStack(alignment: alignment, spacing: 4) {
                Button {
                    withAnimation(.snappy) { isExpanded.toggle() }
                } label: {
                    HStack(spacing: 4) {
                        Text("Details")
                        Image(systemName: "chevron.right")
                            .font(.caption2.weight(.semibold))
                            .rotationEffect(.degrees(isExpanded ? 90 : 0))
                            .accessibilityHidden(true)
                    }
                    .font(.caption)
                    .foregroundStyle(.textSecondary)
                    .minimumHitArea()
                }
                .buttonStyle(.plain)
                .accessibilityValue(isExpanded ? "Expanded" : "Collapsed")

                if isExpanded {
                    Text(details)
                        .font(.caption.monospaced())
                        .foregroundStyle(.textSecondary)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}

struct AnalyticsEmptyState: View {
    let systemImage: String
    let title: LocalizedStringResource
    let message: LocalizedStringResource

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: systemImage)
                .font(.largeTitle)
                .foregroundStyle(.tertiary)
                .accessibilityHidden(true)
            Text(title).font(.headline)
                .accessibilityAddTraits(.isHeader)
            Text(message)
                .font(.footnote)
                .foregroundStyle(.textSecondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 32)
    }
}
