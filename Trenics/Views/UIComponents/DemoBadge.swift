import SwiftUI

/// Marks anything showing sample data, so it's never mistaken for real figures.
struct DemoBadge: View {
    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "sparkles")
                .foregroundStyle(.orange)
            Text("Demo")
        }
        .font(.caption.bold())
        .lineLimit(1)
        .foregroundStyle(.warningText)
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(Capsule().fill(Color.orange.opacity(0.15)))
        // Never squeezed into two lines by a crowded row.
        .fixedSize()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Demo account, showing sample data")
    }
}

#Preview {
    DemoBadge()
}
