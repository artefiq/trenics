import SwiftUI

struct DashboardSearchBar: View {
    @Binding var text: String

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.textSecondary)
                .accessibilityHidden(true)
            TextField("Search", text: $text, prompt: Text("Search").foregroundStyle(.textSecondary))
                .accessibilityLabel("Search apps")
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.search)
            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.textSecondary)
                        .minimumHitArea()
                }
                .buttonStyle(.plain)
                // The larger touch area sits in the bar's own padding.
                .padding(.vertical, -14)
                .padding(.trailing, -12)
                .accessibilityLabel("Clear search")
            }
        }
        .font(.body)
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.secondary.opacity(0.12))
        )
    }
}
