#if DEBUG
import Foundation

/// Hand-written AI insights and review translations for the sample-data apps,
/// for App Store screenshots and the preview recorded in the Simulator.
///
/// Foundation Models and the Translation framework don't run in the Simulator,
/// and on a device the model writes something slightly different every time.
/// Launching with `-templateInsights YES` makes the insight cards and the
/// translate button use the text below instead, so captures are repeatable.
/// Every line describes what the sample data actually shows (`DemoStory`):
/// the text is what the on-device model is asked to write, not a claim the
/// app couldn't make.
///
/// Debug builds only: compiled out of TestFlight and App Store builds.
nonisolated enum TemplateInsights {
    /// The launch argument that turns the templates on.
    static let launchArgument = "templateInsights"

    /// True when launched with `-templateInsights YES`.
    static var isOn: Bool {
        UserDefaults.standard.bool(forKey: launchArgument)
    }

    // MARK: Generator stand-ins

    /// The dashboard card's summary of the whole account.
    static func summary(instructions: String, facts: String) -> InsightSummary? {
        guard instructions == InsightInstructions.accountOverview else { return nil }
        return InsightSummary(
            headline: "Lumen Photo needs a look",
            detail: "Lumen Photo's impressions fell by about a third after the 4.1 update, while Habit Garden keeps growing. Pocket Ledger's newest reviews are mostly about a sync crash.",
            highlight: "Impressions down after 4.1"
        )
    }

    /// The numbered findings in a page's Summary card.
    static func findings(instructions: String, facts: String) -> [InsightFinding] {
        switch (appName(in: facts), instructions) {
        case ("Lumen Photo", InsightInstructions.discoverySummary):
            return [
                InsightFinding(
                    title: "Impressions dropped after 4.1",
                    points: [
                        "Daily impressions fell by about a third eight days ago, the day 4.1 was released.",
                        "They haven't recovered since."
                    ],
                    plainMeaning: "Fewer people are seeing the app in the App Store since the update."
                ),
                InsightFinding(
                    title: "The product page still converts",
                    points: [
                        "The share of page views that end in a download held steady.",
                        "Downloads fell in line with impressions, not faster."
                    ],
                    plainMeaning: "The page works. The problem is how many people reach it."
                )
            ]
        case ("Lumen Photo", InsightInstructions.retentionSummary):
            return [
                InsightFinding(
                    title: "Day 7 retention slipped with 4.1",
                    points: [
                        "Day 7 retention is about three points lower since the release.",
                        "Deletions per day rose at the same time."
                    ],
                    plainMeaning: "More new users stop using the app in their first week since the update."
                )
            ]
        case ("Lumen Photo", InsightInstructions.reviewsSummary):
            return [
                InsightFinding(
                    title: "The 4.1 redesign is the main complaint",
                    points: [
                        "The newest low ratings say the editor's tools are harder to find.",
                        "One says exports got slower since the update."
                    ],
                    plainMeaning: "People like the results but not the new layout."
                )
            ]
        case ("Pocket Ledger", InsightInstructions.reviewsSummary):
            return [
                InsightFinding(
                    title: "A sync crash since 3.2",
                    points: [
                        "Most 1★ and 2★ reviews this month say the app closes while syncing.",
                        "They come from six countries, in five languages."
                    ],
                    plainMeaning: "One bug in 3.2 is behind almost every bad review."
                ),
                InsightFinding(
                    title: "Budgets still win praise",
                    points: ["Older reviews rate the budgets and monthly report highly."],
                    plainMeaning: "People like the app when sync works."
                )
            ]
        case ("Pocket Ledger", InsightInstructions.retentionSummary):
            return [
                InsightFinding(
                    title: "Crashes jumped with 3.2",
                    points: ["Crashes per day rose about ninefold after the release, and deletions nearly doubled."],
                    plainMeaning: "The update is driving people away."
                )
            ]
        default:
            return []
        }
    }

    /// The steps in a page's Next Step card.
    static func actions(instructions: String, facts: String) -> [InsightAction] {
        switch (appName(in: facts), instructions) {
        case ("Lumen Photo", InsightInstructions.discoverySuggestion):
            return [
                InsightAction(
                    title: "Check what 4.1 changed on the listing",
                    steps: [
                        "Compare the 4.1 screenshots and keywords with 4.0's.",
                        "Bring back the keywords that were dropped.",
                        "Watch impressions for a week after the change."
                    ]
                ),
                InsightAction(
                    title: "Test a new first screenshot",
                    steps: [
                        "Run a product page test with the editor's best-known tool up front.",
                        "Keep the version that converts better."
                    ]
                )
            ]
        case ("Lumen Photo", InsightInstructions.retentionSuggestion):
            return [
                InsightAction(
                    title: "Help returning users find their tools",
                    steps: [
                        "Show a one-time tour of where 4.1 moved curves and HSL.",
                        "Compare day 7 retention before and after the tour ships."
                    ]
                )
            ]
        case ("Lumen Photo", InsightInstructions.reviewsSuggestion):
            return [
                InsightAction(
                    title: "Answer the layout reviews",
                    steps: [
                        "Reply to the curves-tool reviews with where it moved.",
                        "Mention the export fix in the next release notes."
                    ]
                )
            ]
        case ("Pocket Ledger", InsightInstructions.reviewsSuggestion):
            return [
                InsightAction(
                    title: "Ship the sync fix and tell people",
                    steps: [
                        "Release 3.2.1 as soon as it's approved.",
                        "Reply to each crash review, in its language, once it's out.",
                        "Ask affected users to update before syncing again."
                    ]
                )
            ]
        case ("Pocket Ledger", InsightInstructions.retentionSuggestion):
            return [
                InsightAction(
                    title: "Stop the crash first",
                    steps: [
                        "Use the crash reports in Xcode Organizer to confirm it's the sync crash.",
                        "Track deletions for a week after 3.2.1."
                    ]
                )
            ]
        default:
            return []
        }
    }

    /// The recurring themes above the review list.
    static func reviewThemes(from reviews: [CustomerReview]) -> [ReviewThemeInsight] {
        let text = reviews.compactMap(\.attributes.title).joined(separator: "\n")
        if text.contains("Crashes every time it syncs") {
            return [
                ReviewThemeInsight(
                    theme: "Crashes while syncing",
                    sentiment: .negative,
                    reviewCount: 8,
                    representativeQuote: "Since 3.2 the app closes as soon as it starts syncing with iCloud."
                ),
                ReviewThemeInsight(
                    theme: "Clear budgets and reports",
                    sentiment: .positive,
                    reviewCount: 4,
                    representativeQuote: "Clear categories and the monthly report is great."
                )
            ]
        }
        if text.contains("Where did the curves tool go?") {
            return [
                ReviewThemeInsight(
                    theme: "The new editor layout",
                    sentiment: .negative,
                    reviewCount: 3,
                    representativeQuote: "The 4.1 redesign hid the tools I use every day."
                ),
                ReviewThemeInsight(
                    theme: "Excellent film presets",
                    sentiment: .positive,
                    reviewCount: 3,
                    representativeQuote: "The film presets are the best I've used on a phone."
                )
            ]
        }
        return []
    }

    // MARK: Translation stand-in

    /// English for every sample review that isn't written in English, keyed by
    /// the original text. Anything else is left as it is.
    static let english: [String: String] = [
        "Se cierra al sincronizar": "Closes when syncing",
        "Desde la actualización la app se cierra cada vez que sincroniza.": "Since the update, the app closes every time it syncs.",
        "Absturz beim Synchronisieren": "Crash when syncing",
        "Seit Version 3.2 stürzt die App beim Abgleich mit dem iPad ab.": "Since version 3.2, the app crashes when syncing with the iPad.",
        "Aplikasi keluar sendiri": "The app closes by itself",
        "Setelah update, aplikasi selalu keluar saat sinkronisasi.": "After the update, the app always closes while syncing.",
        "同期でクラッシュ": "Crashes when syncing",
        "3.2にしてから同期のたびに落ちます。": "Since 3.2 it crashes every time it syncs.",
        "最高のアプリ": "The best app",
        "シンプルで使いやすい。毎日続けられています。": "Simple and easy to use. I've kept it up every day."
    ]

    /// What a translation pass returns for these items: the English for each
    /// one that has it.
    static func translations(for items: [TranslatableItem]) -> [String: String] {
        var results: [String: String] = [:]
        for item in items {
            if let translated = english[item.text] {
                results[item.id] = translated
            }
        }
        return results
    }

    // MARK: Helpers

    /// The app a fact sheet is about, from its `App: …` line.
    static func appName(in facts: String) -> String? {
        facts
            .split(separator: "\n")
            .first { $0.hasPrefix("App: ") }
            .map { String($0.dropFirst("App: ".count)) }
    }
}
#endif
