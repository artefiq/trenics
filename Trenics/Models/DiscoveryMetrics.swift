import Foundation

struct DiscoveryMetrics: Sendable, Equatable {
    var impressions: Double = 0
    var pageViews: Double = 0
    var downloads: Double = 0
    var impressionSeries: [TrendPoint] = []
    var downloadSeries: [TrendPoint] = []
    var impressionsDelta: MetricDelta?
    var downloadsDelta: MetricDelta?
    var sourceBreakdown: [BreakdownItem] = []
    var territoryBreakdown: [BreakdownItem] = []
    var deviceBreakdown: [BreakdownItem] = []
    var downloadTypeBreakdown: [BreakdownItem] = []

    var conversionRate: Double { impressions > 0 ? downloads / impressions : 0 }
    var pageConversionRate: Double { pageViews > 0 ? downloads / pageViews : 0 }

    var funnel: [FunnelStage] {
        var stages: [FunnelStage] = [FunnelStage(label: String(localized: "Impressions"), value: impressions)]
        if pageViews > 0 { stages.append(FunnelStage(label: String(localized: "Product Page Views"), value: pageViews)) }
        stages.append(FunnelStage(label: String(localized: "Downloads"), value: downloads))
        return stages
    }

    var hasData: Bool { impressions > 0 || downloads > 0 }

    // MARK: Computation

    static func make(
        discovery: ReportTable?,
        downloads downloadsTable: ReportTable?,
        range: AnalyticsTimeRange,
        now: Date = Date()
    ) -> DiscoveryMetrics {
        var metrics = DiscoveryMetrics()

        if let discovery, !discovery.isEmpty {
            let valueColumn = MetricExtractor.valueColumn(discovery)
            let dateColumn = MetricExtractor.dateColumn(discovery)
            let eventColumn = MetricExtractor.columnIndex(discovery, matching: ["event"])

            let impressionRows = eventRows(discovery, eventColumn: eventColumn, keyword: "impression")
            let pageViewRows = eventRows(discovery, eventColumn: eventColumn, keyword: "page view")
            // Totals and breakdowns cover the selected range; the series and
            // deltas below need the older rows too.
            let rangeImpressions = MetricExtractor.rows(impressionRows, dateColumn: dateColumn, within: range, now: now)
            let rangePageViews = MetricExtractor.rows(pageViewRows, dateColumn: dateColumn, within: range, now: now)

            metrics.impressions = MetricExtractor.total(rangeImpressions, valueColumn: valueColumn)
            metrics.pageViews = MetricExtractor.total(rangePageViews, valueColumn: valueColumn)

            let series = MetricExtractor.dailySeries(
                impressionRows, dateColumn: dateColumn, valueColumn: valueColumn
            )
            metrics.impressionSeries = MetricExtractor.within(series, range: range, now: now)
            let totals = MetricExtractor.periodTotals(series, days: range.days, now: now)
            metrics.impressionsDelta = .between(current: totals.current, previous: totals.previous)

            metrics.sourceBreakdown = MetricExtractor.breakdown(
                rangeImpressions,
                dimensionColumn: MetricExtractor.columnIndex(discovery, matching: ["source type", "source"]),
                valueColumn: valueColumn
            )
            metrics.territoryBreakdown = MetricExtractor.breakdown(
                rangeImpressions,
                dimensionColumn: MetricExtractor.columnIndex(discovery, matching: ["territory", "country"]),
                valueColumn: valueColumn
            )
            metrics.deviceBreakdown = MetricExtractor.breakdown(
                rangeImpressions,
                dimensionColumn: MetricExtractor.columnIndex(discovery, matching: ["device"]),
                valueColumn: valueColumn
            )
        }

        if let downloadsTable, !downloadsTable.isEmpty {
            let valueColumn = MetricExtractor.valueColumn(downloadsTable)
            let dateColumn = MetricExtractor.dateColumn(downloadsTable)

            let rangeDownloads = MetricExtractor.rows(downloadsTable.rows, dateColumn: dateColumn, within: range, now: now)

            metrics.downloads = MetricExtractor.total(rangeDownloads, valueColumn: valueColumn)

            let series = MetricExtractor.dailySeries(
                downloadsTable.rows, dateColumn: dateColumn, valueColumn: valueColumn
            )
            metrics.downloadSeries = MetricExtractor.within(series, range: range, now: now)
            let totals = MetricExtractor.periodTotals(series, days: range.days, now: now)
            metrics.downloadsDelta = .between(current: totals.current, previous: totals.previous)

            metrics.downloadTypeBreakdown = MetricExtractor.breakdown(
                rangeDownloads,
                dimensionColumn: MetricExtractor.columnIndex(downloadsTable, matching: ["download type", "type"]),
                valueColumn: valueColumn
            )
            if metrics.territoryBreakdown.isEmpty {
                metrics.territoryBreakdown = MetricExtractor.breakdown(
                    rangeDownloads,
                    dimensionColumn: MetricExtractor.columnIndex(downloadsTable, matching: ["territory", "country"]),
                    valueColumn: valueColumn
                )
            }
        }

        return metrics
    }

    private static func eventRows(_ table: ReportTable, eventColumn: Int?, keyword: String) -> [[String]] {
        guard let eventColumn else {
            return table.rows
        }
        return table.rows.filter { row in
            guard let event = MetricExtractor.cell(row, eventColumn)?.lowercased() else { return false }
            return event.contains(keyword) && !event.contains("unique")
        }
    }

    func factSheet(appName: String, range: AnalyticsTimeRange) -> String {
        var lines = [
            "App: \(appName)",
            "Period: \(range.longLabel)",
            "Impressions: \(Int(impressions))",
            "Product page views: \(Int(pageViews))",
            "Downloads: \(Int(downloads))",
            "Impression-to-download conversion: \(conversionRate.percentFormatted)"
        ]
        if pageViews > 0 {
            lines.append("Page-view-to-download conversion: \(pageConversionRate.percentFormatted)")
        }
        if let impressionsDelta {
            lines.append("Impressions change vs previous period: \(impressionsDelta.formatted)")
        }
        if let downloadsDelta {
            lines.append("Downloads change vs previous period: \(downloadsDelta.formatted)")
        }
        if !sourceBreakdown.isEmpty {
            let total = sourceBreakdown.reduce(0) { $0 + $1.value }
            let described = sourceBreakdown
                .map { "\($0.label) \($0.share(of: total).percentFormatted)" }
                .joined(separator: ", ")
            lines.append("Impressions by source: \(described)")
        }
        if !territoryBreakdown.isEmpty {
            let described = territoryBreakdown.prefix(3)
                .map { "\($0.label) \(Int($0.value))" }
                .joined(separator: ", ")
            lines.append("Top territories: \(described)")
        }
        return lines.joined(separator: "\n")
    }
}
