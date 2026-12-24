import SwiftUI

struct BreakdownListView: View {
    let items: [BreakdownItem]
    var emptyMessage: LocalizedStringResource = "No breakdown available in this report."
    @ScaledMetric(relativeTo: .caption) private var shareColumn: CGFloat = 52
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var total: Double { items.reduce(0) { $0 + $1.value } }

    @ViewBuilder
    private func figures(for item: BreakdownItem, shareWidth: CGFloat? = nil) -> some View {
        Text(item.value.compactFormatted)
            .font(.subheadline.bold())
        Text(item.share(of: total).percentFormatted)
            .font(.caption)
            .foregroundStyle(.textSecondary)
            .frame(width: shareWidth, alignment: .trailing)
    }

    var body: some View {
        if items.isEmpty {
            Text(emptyMessage)
                .font(.caption)
                .foregroundStyle(.textSecondary)
        } else {
            VStack(spacing: 10) {
                ForEach(items) { item in
                    VStack(spacing: 4) {
                        if dynamicTypeSize.isAccessibilitySize {
                            // The label gets its own line, the figures go below it.
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.label)
                                    .font(.subheadline)
                                HStack {
                                    figures(for: item)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        } else {
                            HStack {
                                Text(item.label)
                                    .font(.subheadline)
                                    .lineLimit(1)
                                Spacer()
                                figures(for: item, shareWidth: shareColumn)
                            }
                        }
                        ProgressView(value: item.share(of: total))
                            .tint(Color("primaryPurple"))
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(item.label)
                    .accessibilityValue("\(item.value.compactFormatted), \(item.share(of: total).percentFormatted)")
                }
            }
        }
    }
}
