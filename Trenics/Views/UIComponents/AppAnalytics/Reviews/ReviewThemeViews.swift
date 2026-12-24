import SwiftUI

struct ThemeTagsView: View {
    let themes: [ReviewThemeInsight]
    @Binding var selected: String?

    var body: some View {
        // The chips' touch areas already leave a gap between lines.
        FlowLayout(spacing: 8, lineSpacing: 0) {
            ForEach(themes) { theme in
                Button {
                    selected = (selected == theme.theme) ? nil : theme.theme
                } label: {
                    HStack(spacing: 5) {
                        Circle()
                            .fill(SentimentDonutView.color(for: theme.sentiment))
                            .frame(width: 6, height: 6)
                            .accessibilityHidden(true)
                        Text(theme.theme)
                            .font(.caption.weight(selected == theme.theme ? .bold : .regular))
                        Text("\(theme.reviewCount)")
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.textSecondary)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(
                        RoundedRectangle(cornerRadius: 18).fill(
                            selected == theme.theme
                                ? Color("primaryPurple").opacity(0.18)
                                : Color.secondary.opacity(0.1)
                        )
                    )
                    .minimumHitArea()
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(theme.theme)
                .accessibilityValue("\(CountText.reviews(theme.reviewCount)), \(String(localized: theme.sentiment.displayName))")
                .accessibilityAddTraits(selected == theme.theme ? [.isButton, .isSelected] : .isButton)
            }
        }
    }
}

struct FlowLayout: Layout {
    var spacing: CGFloat = 8
    var lineSpacing: CGFloat = 8

    /// A subview's ideal size, or a wrapped one when that is wider than the
    /// line, so long chips at large text sizes don't run off the screen.
    private func size(of subview: LayoutSubview, maxWidth: CGFloat) -> CGSize {
        let ideal = subview.sizeThatFits(.unspecified)
        guard ideal.width > maxWidth else { return ideal }
        return subview.sizeThatFits(ProposedViewSize(width: maxWidth, height: nil))
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var origin = CGPoint.zero
        var lineHeight: CGFloat = 0
        var totalHeight: CGFloat = 0

        for subview in subviews {
            let size = size(of: subview, maxWidth: maxWidth)
            if origin.x + size.width > maxWidth, origin.x > 0 {
                origin.x = 0
                origin.y += lineHeight + lineSpacing
                lineHeight = 0
            }
            origin.x += size.width + spacing
            lineHeight = max(lineHeight, size.height)
            totalHeight = origin.y + lineHeight
        }
        return CGSize(width: maxWidth == .infinity ? origin.x : maxWidth, height: totalHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var origin = CGPoint(x: bounds.minX, y: bounds.minY)
        var lineHeight: CGFloat = 0

        for subview in subviews {
            let size = size(of: subview, maxWidth: bounds.width)
            if origin.x + size.width > bounds.maxX, origin.x > bounds.minX {
                origin.x = bounds.minX
                origin.y += lineHeight + lineSpacing
                lineHeight = 0
            }
            subview.place(at: origin, proposal: ProposedViewSize(size))
            origin.x += size.width + spacing
            lineHeight = max(lineHeight, size.height)
        }
    }
}
