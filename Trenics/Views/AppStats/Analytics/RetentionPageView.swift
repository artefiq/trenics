import SwiftUI

struct RetentionPageView: View {
    @StateObject private var model: RetentionPageModel

    init(session: AnalyticsSession) {
        _model = StateObject(wrappedValue: RetentionPageModel(session: session))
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
                        DataLoadingView(symbol: "arrow.trianglehead.counterclockwise", text: "Loading retention data…")
                    } else if !model.metrics.hasData {
                        AnalyticsEmptyState(
                            systemImage: "arrow.trianglehead.counterclockwise",
                            title: "No usage data yet",
                            message: "Apple hasn't produced session, retention or deletion data for this app in the selected period."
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
            // Kept transparent so MainLayout's texture shows through.
            .scrollContentBackground(.hidden)
            .task { await model.loadIfNeeded() }
            .refreshable { await model.refresh() }
            .announcesLoading(
                model.isLoading,
                finished: "Retention loaded",
                error: model.loadError?.message
            )
            .onChange(of: model.range) { _, _ in
                Task { await model.rangeChanged() }
            }
        }
        .navigationTitle("Retention")
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder
    private var content: some View {
        let metrics = model.metrics

        if !metrics.curve.isEmpty {
            RetentionCurveSection(curve: metrics.curve)
        }

        RetentionHeadlineSection(metrics: metrics)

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

        if !metrics.sessionSeries.isEmpty || !metrics.deletionSeries.isEmpty {
            ChurnSection(metrics: metrics)
        }

        if !metrics.crashSeries.isEmpty {
            CrashSection(series: metrics.crashSeries)
        }

        if !metrics.crashesByVersion.isEmpty {
            BreakdownSection(
                title: "Crashes by app version",
                subtitle: "A strong leading indicator for retention drops",
                items: metrics.crashesByVersion,
                factsLabel: "Crashes by app version",
                fallback: """
                Crashes split by the version people were running. One version carrying most of \
                them points at a regression you shipped in that release rather than a \
                long-standing bug.
                """
            )
        }
        if !metrics.deletionsByVersion.isEmpty {
            BreakdownSection(
                title: "Deletions by app version",
                showsDivider: false,
                items: metrics.deletionsByVersion,
                factsLabel: "Deletions by app version",
                fallback: """
                Uninstalls split by version. If one release is losing far more people than the \
                others, whatever changed in it is worth a close look.
                """
            )
        }
    }
}
