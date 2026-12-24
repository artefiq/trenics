import SwiftUI

struct ImpressionsPageView: View {
    @StateObject private var model: ImpressionsPageModel

    init(session: AnalyticsSession) {
        _model = StateObject(wrappedValue: ImpressionsPageModel(session: session))
    }

    var body: some View {
        MainLayout {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    AnalyticsPageHeader(
                        range: $model.range,
                        lastUpdated: model.lastUpdated,
                        isLoading: model.isLoading
                    )

                    if let loadError = model.loadError {
                        ErrorBanner(error: loadError)
                    } else if model.isLoading && !model.metrics.hasData {
                        DataLoadingView(symbol: "chart.bar.fill", text: "Loading discovery data…")
                    } else if !model.metrics.hasData {
                        AnalyticsEmptyState(
                            systemImage: "chart.bar.doc.horizontal",
                            title: "No discovery data yet",
                            message: "Apple hasn't produced impression or download data for this app in the selected period."
                        )
                    } else {
                        content
                    }

                    ForEach(model.warnings, id: \.self) { warning in
                        ErrorBanner(error: warning)
                    }
                }
                .padding(20)
            }
            .scrollContentBackground(.hidden)
            .task { await model.loadIfNeeded() }
            .refreshable { await model.refresh() }
            .announcesLoading(
                model.isLoading,
                finished: "Impressions loaded",
                error: model.loadError?.message
            )
            .onChange(of: model.range) { _, _ in
                Task { await model.rangeChanged() }
            }
        }
        .navigationTitle("Impressions")
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder
    private var content: some View {
        let metrics = model.metrics

        ImpressionsHeadlineSection(metrics: metrics)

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

        DiscoveryFunnelSection(metrics: metrics)

        if !metrics.impressionSeries.isEmpty || !metrics.downloadSeries.isEmpty {
            DiscoveryTrendSection(metrics: metrics)
        }

        DiscoveryBreakdownSections(metrics: metrics)
    }
}
