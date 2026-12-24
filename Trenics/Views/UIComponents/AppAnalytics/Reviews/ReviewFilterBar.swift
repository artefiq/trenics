import SwiftUI

/// Star and sentiment chips. Tapping a selected chip clears it.
struct ReviewFilterBar: View {
    @Binding var filter: ReviewFilter

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach((1...5).reversed(), id: \.self) { stars in
                    FilterChip(
                        label: "\(stars)★",
                        isSelected: filter.stars == stars,
                        spokenLabel: CountText.stars(stars)
                    ) {
                        filter.stars = filter.stars == stars ? nil : stars
                    }
                }
                Divider().frame(height: 20)
                ForEach(ReviewSentiment.allCases, id: \.self) { sentiment in
                    FilterChip(
                        label: sentiment.displayName,
                        isSelected: filter.sentiment == sentiment,
                        tint: SentimentDonutView.color(for: sentiment),
                        textTint: SentimentDonutView.textColor(for: sentiment)
                    ) {
                        filter.sentiment = filter.sentiment == sentiment ? nil : sentiment
                    }
                }
            }
        }
    }
}
