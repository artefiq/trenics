import SwiftUI

/// A titled breakdown list with its explainer, e.g. "Top territories".
struct BreakdownSection: View {
    let title: LocalizedStringResource
    var subtitle: LocalizedStringResource?
    var showsDivider: Bool = true
    let items: [BreakdownItem]
    /// Prefixes the breakdown in the explainer's facts, e.g. "Impressions by device".
    let factsLabel: String
    let fallback: LocalizedStringResource

    var body: some View {
        AnalyticsSection(title: title, subtitle: subtitle, showsDivider: showsDivider) {
            BreakdownListView(items: items)
            ExplainerRow(
                facts: "\(factsLabel): \(ExplainerFacts.breakdown(items))",
                fallback: fallback
            )
        }
    }
}
