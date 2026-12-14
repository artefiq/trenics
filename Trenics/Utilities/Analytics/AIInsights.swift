import Foundation
#if canImport(FoundationModels)
import FoundationModels
#endif

// MARK: - Generator

actor InsightGenerator {
    static let shared = InsightGenerator()

    private let maxReviewsForThemes = 40
    private let maxReviewCharacters = 280

    var availability: InsightAvailability {
        #if DEBUG
        if TemplateInsights.isOn { return .available }
        #endif
        #if canImport(FoundationModels)
        switch SystemLanguageModel.default.availability {
        case .available:
            return .available
        case .unavailable(let reason):
            return .unavailable(Self.describe(reason))
        @unknown default:
            return .unavailable("On-device summaries aren't available on this device.")
        }
        #else
        return .unavailable("On-device summaries require iOS 26 or later.")
        #endif
    }

    // MARK: Summary & suggestion

    func summary(instructions: String, facts: String) async -> InsightSummary? {
        #if DEBUG
        if TemplateInsights.isOn { return TemplateInsights.summary(instructions: instructions, facts: facts) }
        #endif
        #if canImport(FoundationModels)
        guard availability.isAvailable else { return nil }
        do {
            let session = LanguageModelSession(instructions: instructions)
            let response = try await session.respond(
                to: Self.summaryPrompt(facts: facts),
                generating: InsightSummaryOutput.self
            )
            let output = response.content
            return InsightSummary(
                headline: output.headline,
                detail: output.detail,
                highlight: output.highlight
            )
        } catch {
            return nil
        }
        #else
        return nil
        #endif
    }

    func suggestion(instructions: String, facts: String) async -> InsightSuggestion? {
        #if DEBUG
        if TemplateInsights.isOn { return nil }
        #endif
        #if canImport(FoundationModels)
        guard availability.isAvailable else { return nil }
        do {
            let session = LanguageModelSession(instructions: instructions)
            let response = try await session.respond(
                to: Self.suggestionPrompt(facts: facts),
                generating: InsightSuggestionOutput.self
            )
            let output = response.content
            return InsightSuggestion(
                action: output.action,
                rationale: output.rationale,
                confidence: output.confidence
            )
        } catch {
            return nil
        }
        #else
        return nil
        #endif
    }

    // MARK: Structured findings & actions

    /// The analytics pages render these as numbered, expandable lists, so the
    /// model is asked for structure rather than prose.
    func findings(instructions: String, facts: String) async -> [InsightFinding] {
        #if DEBUG
        if TemplateInsights.isOn { return TemplateInsights.findings(instructions: instructions, facts: facts) }
        #endif
        #if canImport(FoundationModels)
        guard availability.isAvailable else { return [] }
        do {
            let session = LanguageModelSession(instructions: instructions)
            let response = try await session.respond(
                to: Self.summaryPrompt(facts: facts),
                generating: InsightFindingsOutput.self
            )
            return response.content.findings.map {
                InsightFinding(
                    title: $0.title,
                    points: $0.points,
                    plainMeaning: $0.plainMeaning
                )
            }
        } catch {
            return []
        }
        #else
        return []
        #endif
    }

    func actions(instructions: String, facts: String) async -> [InsightAction] {
        #if DEBUG
        if TemplateInsights.isOn { return TemplateInsights.actions(instructions: instructions, facts: facts) }
        #endif
        #if canImport(FoundationModels)
        guard availability.isAvailable else { return [] }
        do {
            let session = LanguageModelSession(instructions: instructions)
            let response = try await session.respond(
                to: Self.suggestionPrompt(facts: facts),
                generating: InsightActionsOutput.self
            )
            return response.content.actions.map {
                InsightAction(title: $0.title, steps: $0.steps)
            }
        } catch {
            return []
        }
        #else
        return []
        #endif
    }

    // MARK: Per-stat explanation

    /// Plain-language explanation of one specific figure, for the
    /// "What does it mean?" rows. Returns free text rather than a @Generable
    /// struct because the caller renders it as a single paragraph.
    func explanation(instructions: String, facts: String) async -> String? {
        #if DEBUG
        if TemplateInsights.isOn { return nil }
        #endif
        #if canImport(FoundationModels)
        guard availability.isAvailable else { return nil }
        do {
            let session = LanguageModelSession(instructions: instructions)
            let response = try await session.respond(
                to: """
                Explain what these figures mean for the developer:

                \(facts)
                """
            )
            return response.content.trimmingCharacters(in: .whitespacesAndNewlines)
        } catch {
            return nil
        }
        #else
        return nil
        #endif
    }

    // MARK: Review themes

    func reviewThemes(from reviews: [CustomerReview]) async -> [ReviewThemeInsight] {
        #if DEBUG
        if TemplateInsights.isOn { return TemplateInsights.reviewThemes(from: reviews) }
        #endif
        #if canImport(FoundationModels)
        guard availability.isAvailable else { return [] }
        let corpus = Self.corpus(
            from: reviews,
            maxReviews: maxReviewsForThemes,
            maxCharacters: maxReviewCharacters
        )
        guard !corpus.isEmpty else { return [] }
        do {
            let session = LanguageModelSession(instructions: Self.reviewThemeInstructions)
            let response = try await session.respond(
                to: """
                Identify the recurring themes across these App Store reviews. Each line is one \
                review, prefixed with its star rating.

                \(corpus)
                """,
                generating: ReviewThemesOutput.self
            )
            return response.content.themes.map { output in
                ReviewThemeInsight(
                    theme: output.theme,
                    sentiment: ReviewSentiment(rawValue: output.sentiment.lowercased()) ?? .neutral,
                    reviewCount: max(0, output.reviewCount),
                    representativeQuote: output.representativeQuote
                )
            }
        } catch {
            return []
        }
        #else
        return []
        #endif
    }

    // MARK: Prompt construction

    private static func summaryPrompt(facts: String) -> String {
        """
        Summarise what happened, based only on these figures:

        \(facts)

        Describe what the numbers show. Do not recommend any action — a separate \
        card handles recommendations.
        """
    }

    private static func suggestionPrompt(facts: String) -> String {
        """
        Based only on these figures, recommend the single highest-value next step:

        \(facts)

        Prescribe an action. Do not restate the numbers as a summary.
        """
    }

    private static let reviewThemeInstructions = """
    You cluster App Store review text into recurring themes for an app developer. \
    Only use themes actually present in the supplied reviews. Quote verbatim. \
    If a theme appears in fewer than two reviews, leave it out.
    """

    private static func corpus(from reviews: [CustomerReview], maxReviews: Int, maxCharacters: Int) -> String {
        reviews
            .prefix(maxReviews)
            .compactMap { review -> String? in
                let title = review.attributes.title ?? ""
                let body = review.attributes.body ?? ""
                let text = [title, body]
                    .filter { !$0.isEmpty }
                    .joined(separator: " — ")
                    .replacingOccurrences(of: "\n", with: " ")
                guard !text.isEmpty else { return nil }
                return "\(review.attributes.rating)★ \(String(text.prefix(maxCharacters)))"
            }
            .joined(separator: "\n")
    }

    #if canImport(FoundationModels)
    private static func describe(_ reason: SystemLanguageModel.Availability.UnavailableReason) -> String {
        switch reason {
        case .deviceNotEligible:
            return String(localized: "This device doesn't support on-device summaries.")
        case .appleIntelligenceNotEnabled:
            return String(localized: "Turn on Apple Intelligence in Settings to see on-device summaries.")
        case .modelNotReady:
            return String(localized: "The on-device model is still downloading. Try again shortly.")
        @unknown default:
            return String(localized: "On-device summaries aren't available right now.")
        }
    }
    #endif
}
