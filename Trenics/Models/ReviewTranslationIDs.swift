import Foundation

/// The ids the Reviews page uses to look up translations, and the full set of
/// text it sends for one translation pass.
enum ReviewTranslationIDs {
    static func theme(_ theme: ReviewThemeInsight) -> String { "theme-\(theme.theme)" }
    static func quote(_ theme: ReviewThemeInsight) -> String { "quote-\(theme.theme)" }
    static func title(_ review: CustomerReview) -> String { "\(review.id)-title" }
    static func body(_ review: CustomerReview) -> String { "\(review.id)-body" }

    /// Everything visible in the themes and reviews section, so one pass covers
    /// the themes, their quotes and the reviews underneath.
    static func items(themes: [ReviewThemeInsight], reviews: [CustomerReview]) -> [TranslatableItem] {
        var items: [TranslatableItem] = []
        for theme in themes {
            items.append(TranslatableItem(id: Self.theme(theme), text: theme.theme))
            if !theme.representativeQuote.isEmpty {
                items.append(TranslatableItem(id: quote(theme), text: theme.representativeQuote))
            }
        }
        for review in reviews {
            if let title = review.attributes.title, !title.isEmpty {
                items.append(TranslatableItem(id: Self.title(review), text: title))
            }
            if let body = review.attributes.body, !body.isEmpty {
                items.append(TranslatableItem(id: Self.body(review), text: body))
            }
        }
        return items
    }
}
