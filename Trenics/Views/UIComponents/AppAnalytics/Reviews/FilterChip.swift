import SwiftUI

struct FilterChip: View {
    let label: LocalizedStringResource
    let isSelected: Bool
    /// What VoiceOver says when the label is a symbol, such as "5★".
    var spokenLabel: String?
    var tint: Color = .accentText
    /// The selected label's colour, when `tint` is too light for small text.
    var textTint: Color?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(label)
                .font(.caption.weight(isSelected ? .bold : .regular))
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(
                    Capsule().fill(isSelected ? tint.opacity(0.15) : Color.secondary.opacity(0.1))
                )
                .foregroundStyle(isSelected ? (textTint ?? tint) : Color.primary)
                .minimumHitArea()
        }
        .buttonStyle(.plain)
        .accessibilityLabel(spokenLabel ?? String(localized: label))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
