import SwiftUI

/// Source, territory, device and download-type breakdowns, each shown only
/// when Apple's report has that column.
struct DiscoveryBreakdownSections: View {
    let metrics: DiscoveryMetrics

    var body: some View {
        if !metrics.sourceBreakdown.isEmpty {
            BreakdownSection(
                title: "By source",
                subtitle: "Search, Browse, Referrer, Apple Ads",
                items: metrics.sourceBreakdown,
                factsLabel: "Impressions by source",
                fallback: """
                Where people were when they saw your app. Search means they typed something, \
                Browse means the App Store surfaced you, and Referrer means another app or site \
                sent them. Search-heavy traffic usually rewards keywords; browse-heavy traffic \
                rewards your icon and screenshots.
                """
            )
        }
        if !metrics.territoryBreakdown.isEmpty {
            BreakdownSection(
                title: "Top territories",
                items: metrics.territoryBreakdown,
                factsLabel: "Impressions by territory",
                fallback: """
                The countries your app is being seen in most. A country high here but low on \
                downloads is often a localisation gap rather than a lack of interest.
                """
            )
        }
        if !metrics.deviceBreakdown.isEmpty {
            BreakdownSection(
                title: "By device",
                items: metrics.deviceBreakdown,
                factsLabel: "Impressions by device",
                fallback: """
                Which devices your audience is on. It tells you which screen sizes your \
                screenshots and layout most need to look right on.
                """
            )
        }
        if !metrics.downloadTypeBreakdown.isEmpty {
            BreakdownSection(
                title: "Download type",
                subtitle: "First-time installs versus redownloads",
                showsDivider: false,
                items: metrics.downloadTypeBreakdown,
                factsLabel: "Downloads by type",
                fallback: """
                First-time downloads are new people. Redownloads are people who had your app \
                before and came back. Growth comes from the first number; the second is a sign \
                of how well you are remembered.
                """
            )
        }
    }
}
