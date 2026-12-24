import SwiftUI

/// Themes and the reviews they were drawn from, in one section. They are
/// the same material — a theme is a summary of these reviews — so a divider
/// between them implied a separation that isn't there.
struct ThemesAndReviewsSection: View {
    @ObservedObject var model: ReviewsPageModel
    @ObservedObject var translation: ReviewTranslationStore
    let toggleTranslation: () -> Void

    var body: some View {
        AnalyticsSection(
            title: "Themes & Reviews",
            subtitle: "Extracted on-device from your review text — tap one to filter",
            showsDivider: false
        ) {
            themeContent
            reviewContent
        } accessory: {
            TranslateButton(
                isShowingTranslation: translation.isShowingTranslation,
                isTranslating: translation.isTranslating,
                action: toggleTranslation
            )
        }
        .onChange(of: translation.errorMessage) { _, message in
            if let message { Announce.post(message) }
        }
    }

    @ViewBuilder
    private var themeContent: some View {
        if model.isGeneratingInsights && model.themes.isEmpty {
            AIThinkingRow(style: .insight, text: "Finding what people keep mentioning…")
        } else if !model.themes.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                ThemeTagsView(
                    themes: displayThemes,
                    selected: $model.filter.theme
                )
                if let selected = model.filter.theme,
                   let theme = model.themes.first(where: { $0.theme == selected }),
                   !theme.representativeQuote.isEmpty {
                    let quoteId = ReviewTranslationIDs.quote(theme)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("“\(translation.display(theme.representativeQuote, id: quoteId))”")
                            .font(.callout.italic())
                            .foregroundStyle(.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                        if translation.hasTranslation(id: quoteId) {
                            TranslatedBadge()
                        }
                    }
                }
                if let message = translation.errorMessage {
                    Text(message)
                        .font(.caption)
                        .foregroundStyle(.warningText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                OnDeviceBadge()
            }
        }
    }

    @ViewBuilder
    private var reviewContent: some View {
        let filtered = model.filteredReviews

        VStack(alignment: .leading, spacing: 12) {
            HStack {
                ReviewFilterBar(filter: $model.filter)
                if model.filter.isActive {
                    Button("Clear") { model.filter = ReviewFilter() }
                        .font(.caption)
                        .tint(.linkText)
                        .minimumHitArea()
                        .accessibilityLabel("Clear filters")
                }
            }

            if filtered.isEmpty {
                AnalyticsEmptyState(
                    systemImage: "line.3.horizontal.decrease.circle",
                    title: "Nothing matches",
                    message: "No reviews in this period match the current filters."
                )
            } else {
                ForEach(filtered) { review in
                    let titleId = ReviewTranslationIDs.title(review)
                    let bodyId = ReviewTranslationIDs.body(review)
                    ReviewCard(
                        review: review,
                        response: model.response(for: review),
                        isLoadingResponse: model.isLoadingResponse(review),
                        displayTitle: translation.display(review.attributes.title ?? "", id: titleId),
                        displayBody: translation.display(review.attributes.body ?? "", id: bodyId),
                        isTranslated: translation.hasTranslation(id: bodyId)
                            || translation.hasTranslation(id: titleId)
                    )
                    .task { await model.loadResponseIfNeeded(for: review) }
                }
            }
        }
    }

    /// Theme names go through translation too, so a filter chip reads in the
    /// same language as the quote it belongs to.
    private var displayThemes: [ReviewThemeInsight] {
        guard translation.isShowingTranslation else { return model.themes }
        return model.themes.map { theme in
            ReviewThemeInsight(
                theme: translation.display(theme.theme, id: ReviewTranslationIDs.theme(theme)),
                sentiment: theme.sentiment,
                reviewCount: theme.reviewCount,
                representativeQuote: theme.representativeQuote
            )
        }
    }
}
