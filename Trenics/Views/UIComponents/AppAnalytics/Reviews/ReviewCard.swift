import SwiftUI

struct ReviewCard: View {
    let review: CustomerReview
    let response: String?
    let isLoadingResponse: Bool
    /// Supplied by the page so it can swap in a translation; defaults to what
    /// the customer actually wrote.
    var displayTitle: String?
    var displayBody: String?
    var isTranslated: Bool = false
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            // One line normally; stacked at the accessibility sizes, where the
            // stars, country and date don't fit side by side.
            let header = dynamicTypeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
                : AnyLayout(HStackLayout())
            header {
                StarRatingView(rating: review.attributes.rating)
                if let territory = review.attributes.territory {
                    Text(territory)
                        .font(.caption2)
                        .foregroundStyle(.textSecondary)
                }
                if !dynamicTypeSize.isAccessibilitySize { Spacer() }
                Text(Self.dateLabel(review.attributes.createdDate))
                    .font(.caption2)
                    .foregroundStyle(.textSecondary)
            }

            let title = displayTitle ?? review.attributes.title ?? ""
            let body = displayBody ?? review.attributes.body ?? ""

            if !title.isEmpty {
                Text(title).font(.subheadline.bold())
            }
            if !body.isEmpty {
                Text(body)
                    .font(.callout)
                    .foregroundStyle(.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if isTranslated {
                TranslatedBadge()
            }
            if let nickname = review.attributes.reviewerNickname {
                Text("— \(nickname)")
                    .font(.caption2)
                    .foregroundStyle(.textSecondary)
            }

            responseFooter
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Color.cardBG)
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .shadow(color: .black.opacity(0.06), radius: 5, y: 2)
        // One VoiceOver stop per review: rating, country, date, text, response.
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var responseFooter: some View {
        if isLoadingResponse {
            Label("Checking for a response…", systemImage: "ellipsis.bubble")
                .font(.caption2)
                .foregroundStyle(.textSecondary)
        } else if let body = response, !body.isEmpty {
            VStack(alignment: .leading, spacing: 4) {
                Label("Your response", systemImage: "arrowshape.turn.up.left.fill")
                    .font(.caption2.bold())
                    .foregroundStyle(.accentText)
                Text(body)
                    .font(.caption)
                    .foregroundStyle(.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 10)
                    .fill(Color("primaryPurple").opacity(0.08))
            )
        } else {
            Label("Not answered", systemImage: "bubble.left")
                .font(.caption2)
                .foregroundStyle(.textSecondary)
        }
    }

    private static func dateLabel(_ raw: String) -> String {
        guard let date = ASCDate.parseTimestamp(raw) else { return raw }
        return date.formatted(date: .abbreviated, time: .omitted)
    }
}
