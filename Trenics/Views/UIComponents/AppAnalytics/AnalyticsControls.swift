import SwiftUI

struct TimeRangePicker: View {
    @Binding var range: AnalyticsTimeRange

    var body: some View {
        Picker("Time range", selection: $range) {
            ForEach(AnalyticsTimeRange.allCases) { option in
                Text(option.label).tag(option)
            }
        }
        .pickerStyle(.segmented)
    }
}

struct LastUpdatedLabel: View {
    let date: Date?

    var body: some View {
        if let date {
            Text("Updated \(Self.phrase(for: date))")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
    }

    private static func phrase(for date: Date) -> String {
        if Calendar.current.isDateInToday(date) {
            return "today at " + date.formatted(date: .omitted, time: .shortened)
        }
        return date.formatted(.relative(presentation: .named))
    }
}

struct ErrorBanner: View {
    let error: UserFacingError

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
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
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .accessibilityValue(isExpanded ? "Expanded" : "Collapsed")

                if isExpanded {
                    Text(details)
                        .font(.caption.monospaced())
                        .foregroundStyle(.secondary)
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
    let title: String
    let message: String

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: systemImage)
                .font(.largeTitle)
                .foregroundStyle(.tertiary)
            Text(title).font(.headline)
            Text(message)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 32)
    }
}
