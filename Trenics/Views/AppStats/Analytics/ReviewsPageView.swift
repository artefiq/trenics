import SwiftUI
#if canImport(Translation)
import Translation
#endif

struct ReviewsPageView: View {
    @StateObject private var model: ReviewsPageModel
    @StateObject private var translation = ReviewTranslationStore()
    #if canImport(Translation)
    /// Setting this is what starts a pass — `.translationTask` opens a session
    /// whenever the configuration changes.
    @State private var translationConfiguration: TranslationSession.Configuration?
    #endif

    init(session: AnalyticsSession) {
        _model = StateObject(wrappedValue: ReviewsPageModel(session: session))
    }

    var body: some View {
        MainLayout {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 16) {
                    AnalyticsPageHeader(
                        range: $model.range,
                        lastUpdated: model.lastUpdated,
                        isLoading: model.isLoading
                    )

                    if let loadError = model.loadError {
                        ErrorBanner(error: loadError)
                    } else if model.isLoading && !model.metrics.hasData {
                        DataLoadingView(symbol: "star.bubble.fill", text: "Loading reviews…")
                    } else if !model.metrics.hasData {
                        AnalyticsEmptyState(
                            systemImage: "star.bubble",
                            title: "No reviews yet",
                            message: "This app has no customer reviews in the selected period."
                        )
                    } else {
                        content
                    }
                }
                .padding(20)
            }
            // Kept transparent so MainLayout's texture shows through.
            .scrollContentBackground(.hidden)
            .task { await model.loadIfNeeded() }
            .refreshable { await model.refresh() }
            .announcesLoading(
                model.isLoading,
                finished: "Reviews loaded",
                error: model.loadError?.message
            )
            .onChange(of: model.range) { _, _ in
                model.rangeChanged()
            }
        }
        .navigationTitle("Reviews")
        .navigationBarTitleDisplayMode(.inline)
        #if canImport(Translation)
        .translationTask(translationConfiguration) { session in
            await translation.translate(items: translatableItems, using: session)
        }
        #endif
    }

    @ViewBuilder
    private var content: some View {
        RatingHeroSection(metrics: model.metrics)
        AISummaryDisclosure(
            findings: model.findings,
            isLoading: model.isGeneratingInsights,
            unavailableMessage: model.insightUnavailableMessage
        )
        AINextStepDisclosure(
            actions: model.actions,
            isLoading: model.isGeneratingInsights
        )

        Divider()

        SentimentSection(counts: model.metrics.sentimentCounts)

        let trend = model.trend
        if trend.count > 1 {
            ReviewTrendSection(trend: trend)
        }

        ThemesAndReviewsSection(
            model: model,
            translation: translation,
            toggleTranslation: toggleTranslation
        )
    }

    private var translatableItems: [TranslatableItem] {
        ReviewTranslationIDs.items(themes: model.themes, reviews: model.filteredReviews)
    }

    private func toggleTranslation() {
        if translation.isShowingTranslation {
            translation.showOriginal()
            return
        }
        let items = translatableItems
        guard !items.isEmpty else { return }
        // Already translated once, so just switch back to it.
        if translation.isCovered(items) {
            translation.showTranslation()
            return
        }
        #if DEBUG
        // Screenshots: the Translation framework doesn't run in the Simulator.
        if TemplateInsights.isOn {
            translation.finish(with: TemplateInsights.translations(for: items))
            return
        }
        #endif
        #if canImport(Translation)
        translation.beginTranslating()
        // A fresh configuration each time, otherwise an unchanged value would
        // not retrigger the task after an earlier failure.
        translationConfiguration = TranslationSession.Configuration(
            source: nil,
            target: Locale.Language(identifier: "en")
        )
        #else
        translation.fail("Translation isn't available on this device.")
        #endif
    }
}
