import SwiftUI

struct FilterChip: View {
    let label: LocalizedStringResource
    let isSelected: Bool
    var tint: Color = Color("primaryPurple")
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(label)
                .font(.caption.weight(isSelected ? .bold : .regular))
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(
                    Capsule().fill(isSelected ? tint.opacity(0.2) : Color.secondary.opacity(0.1))
                )
                .foregroundStyle(isSelected ? tint : Color.primary)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
