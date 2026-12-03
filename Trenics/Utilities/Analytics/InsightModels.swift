import Foundation
#if canImport(FoundationModels)
import FoundationModels
#endif

// MARK: - View-facing results
nonisolated struct InsightSummary: Sendable, Equatable {
    let headline: String
    let detail: String
    let highlight: String
}

nonisolated struct InsightSuggestion: Sendable, Equatable {
    let action: String
    let rationale: String
    let confidence: String
}

nonisolated struct ReviewThemeInsight: Identifiable, Sendable, Equatable {
    var id: String { theme }
    let theme: String
    let sentiment: ReviewSentiment
    let reviewCount: Int
    let representativeQuote: String
}

/// One thing the numbers show: a heading, the observations behind it, and the
/// same point restated in everyday language.
nonisolated struct InsightFinding: Identifiable, Sendable, Equatable {
    var id: String { title }
    let title: String
    let points: [String]
    let plainMeaning: String
}

/// One recommended action, broken into the steps that carry it out.
nonisolated struct InsightAction: Identifiable, Sendable, Equatable {
    var id: String { title }
    let title: String
    let steps: [String]
}

nonisolated enum InsightAvailability: Sendable, Equatable {
    case available
    case unavailable(String)

    var isAvailable: Bool { self == .available }
    var message: String? {
        if case .unavailable(let reason) = self { return reason }
        return nil
    }
}

// MARK: - Generable schemas

#if canImport(FoundationModels)

@Generable
nonisolated struct InsightSummaryOutput {
    @Guide(description: "One short sentence stating the single most important change in the numbers. No greeting, no preamble.")
    var headline: String

    @Guide(description: "One or two sentences explaining what likely drove that change, referencing the specific figures given. Never invent numbers that were not provided.")
    var detail: String

    @Guide(description: "The one dimension that stands out most — a source, territory, version, or theme. A few words only.")
    var highlight: String
}

@Generable
nonisolated struct InsightSuggestionOutput {
    @Guide(description: "A single concrete action the developer should take next, phrased as an imperative. One sentence.")
    var action: String

    @Guide(description: "One sentence tying the action back to the specific numbers provided.")
    var rationale: String

    @Guide(description: "How well the data supports this action. Exactly one of: High, Medium, Low.")
    var confidence: String
}

@Generable
nonisolated struct InsightFindingOutput {
    @Guide(description: "A short heading naming what is happening, under ten words. Do not number it.")
    var title: String

    @Guide(description: "One or two short factual observations. Each is a complete sentence citing a figure that was supplied. Never invent a number.")
    var points: [String]

    @Guide(description: "The same finding restated in everyday language for someone who does not read analytics. One sentence, no numbers.")
    var plainMeaning: String
}

@Generable
nonisolated struct InsightFindingsOutput {
    @Guide(description: "Two findings, the most important first.")
    var findings: [InsightFindingOutput]
}

@Generable
nonisolated struct InsightActionOutput {
    @Guide(description: "The action as a short imperative heading, for example 'Refresh your screenshots and keywords'. Under ten words.")
    var title: String

    @Guide(description: "Two or three steps that carry out this action, in the order they should be done. Each step is one short imperative sentence describing something the developer can actually do. Not restatements of the numbers.")
    var steps: [String]
}

@Generable
nonisolated struct InsightActionsOutput {
    @Guide(description: "Two actions, the most valuable first.")
    var actions: [InsightActionOutput]
}

@Generable
nonisolated struct ReviewThemeOutput {
    @Guide(description: "A recurring topic in two or three words, lowercase — for example 'subscription pricing' or 'sync reliability'.")
    var theme: String

    @Guide(description: "Overall sentiment of reviews on this theme. Exactly one of: positive, neutral, negative.")
    var sentiment: String

    @Guide(description: "How many of the supplied reviews mention this theme.")
    var reviewCount: Int

    @Guide(description: "A short verbatim phrase from one of the supplied reviews that captures this theme. Do not paraphrase.")
    var representativeQuote: String
}

@Generable
nonisolated struct ReviewThemesOutput {
    @Guide(description: "The three to five most frequently recurring themes, ordered by how often they appear.")
    var themes: [ReviewThemeOutput]
}

#endif
