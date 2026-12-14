#if DEBUG
import Foundation
import Testing
@testable import Trenics

/// The debug-only stand-ins used for App Store screenshots must line up with
/// the sample data, or a capture would show an empty card or an untranslated line.
@Suite struct TemplateInsightsTests {
    @Test func readsTheAppNameFromAFactSheet() {
        let facts = DiscoveryMetrics().factSheet(appName: "Lumen Photo", range: .month)
        #expect(TemplateInsights.appName(in: facts) == "Lumen Photo")
        #expect(TemplateInsights.appName(in: "Account: Demo") == nil)
    }

    @Test func screenshotPagesHaveFindingsAndActions() {
        let impressions = DiscoveryMetrics().factSheet(appName: "Lumen Photo", range: .month)
        #expect(!TemplateInsights.findings(instructions: InsightInstructions.discoverySummary, facts: impressions).isEmpty)
        #expect(!TemplateInsights.actions(instructions: InsightInstructions.discoverySuggestion, facts: impressions).isEmpty)

        let reviews = "App: Pocket Ledger\nPeriod: last 30 days"
        #expect(!TemplateInsights.findings(instructions: InsightInstructions.reviewsSummary, facts: reviews).isEmpty)
        #expect(!TemplateInsights.actions(instructions: InsightInstructions.reviewsSuggestion, facts: reviews).isEmpty)

        // A summary prompt never gets the suggestion text, and vice versa.
        #expect(TemplateInsights.actions(instructions: InsightInstructions.discoverySummary, facts: impressions).isEmpty)
    }

    @Test func everyTranslationMatchesASampleReview() {
        let texts = Set(DemoStory.reviews.values.flatMap { $0.flatMap { [$0.title, $0.body] } })
        for original in TemplateInsights.english.keys {
            #expect(texts.contains(original), "No sample review says \(original)")
        }
    }

    @Test func everyForeignSampleReviewIsTranslated() {
        let foreignTitles = [
            "Se cierra al sincronizar", "Absturz beim Synchronisieren", "Aplikasi keluar sendiri",
            "同期でクラッシュ", "最高のアプリ"
        ]
        let samples = DemoStory.reviews.values.flatMap { $0 }.filter { foreignTitles.contains($0.title) }
        #expect(samples.count == foreignTitles.count)
        let items = samples.flatMap {
            [TranslatableItem(id: "\($0.title)-title", text: $0.title),
             TranslatableItem(id: "\($0.title)-body", text: $0.body)]
        }
        #expect(TemplateInsights.translations(for: items).count == items.count)
    }

    @Test func themesFollowTheApp() throws {
        let ledger = try #require(DemoStory.reviews["6400000003"]).map(Self.review)
        #expect(TemplateInsights.reviewThemes(from: ledger).first?.theme == "Crashes while syncing")
        let garden = try #require(DemoStory.reviews["6400000001"]).map(Self.review)
        #expect(TemplateInsights.reviewThemes(from: garden).isEmpty)
    }

    private static func review(_ sample: DemoStory.Review) -> CustomerReview {
        CustomerReview(
            id: sample.title,
            attributes: ReviewAttributes(
                rating: sample.rating, title: sample.title, body: sample.body,
                reviewerNickname: nil, createdDate: "", territory: sample.territory
            )
        )
    }
}
#endif
