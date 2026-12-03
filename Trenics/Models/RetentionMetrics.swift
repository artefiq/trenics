import Foundation

struct RetentionMetrics: Sendable, Equatable {
    var curve: [RetentionPoint] = []
    var sessions: Double = 0
    var activeDevices: Double = 0
    var installs: Double = 0
    var deletions: Double = 0
    var crashes: Double = 0
    var sessionSeries: [TrendPoint] = []
    var deletionSeries: [TrendPoint] = []
    var crashSeries: [TrendPoint] = []
    var sessionsDelta: MetricDelta?
    var deletionsDelta: MetricDelta?
    var crashesByVersion: [BreakdownItem] = []
    var deletionsByVersion: [BreakdownItem] = []

    var day1: Double? { curve.first { $0.day == 1 }?.rate }
    var day7: Double? { curve.first { $0.day == 7 }?.rate }
    var day28: Double? { curve.first { $0.day == 28 }?.rate }

    /// Deletions as a share of installs — the churn signal that pairs with the curve.
    var deletionRate: Double { installs > 0 ? deletions / installs : 0 }
    /// Crashes per session, the usual normalisation.
    var crashRate: Double { sessions > 0 ? crashes / sessions : 0 }

    var hasData: Bool {
        !curve.isEmpty || sessions > 0 || deletions > 0 || installs > 0
    }

    static func make(
        retention: ReportTable?,
        sessions sessionsTable: ReportTable?,
        installsAndDeletions: ReportTable?,
        crashes crashesTable: ReportTable?,
        range: AnalyticsTimeRange,
        now: Date = Date()
    ) -> RetentionMetrics {
        var metrics = RetentionMetrics()

        if let retention, !retention.isEmpty {
            let rows = MetricExtractor.rows(
                retention.rows, dateColumn: MetricExtractor.dateColumn(retention), within: range, now: now
            )
            metrics.curve = RetentionExtractor.curve(from: ReportTable(headers: retention.headers, rows: rows))
        }

        if let sessionsTable, !sessionsTable.isEmpty {
            let valueColumn = MetricExtractor.columnIndex(sessionsTable, matching: ["sessions", "counts", "count"])
            let dateColumn = MetricExtractor.dateColumn(sessionsTable)
            let rangeRows = MetricExtractor.rows(sessionsTable.rows, dateColumn: dateColumn, within: range, now: now)
            metrics.sessions = MetricExtractor.total(rangeRows, valueColumn: valueColumn)
            let series = MetricExtractor.dailySeries(
                sessionsTable.rows, dateColumn: dateColumn, valueColumn: valueColumn
            )
            metrics.sessionSeries = MetricExtractor.within(series, range: range, now: now)
            let totals = MetricExtractor.periodTotals(series, days: range.days, now: now)
            metrics.sessionsDelta = .between(current: totals.current, previous: totals.previous)

            if let deviceColumn = MetricExtractor.columnIndex(sessionsTable, matching: ["unique devices", "active devices"]) {
                metrics.activeDevices = MetricExtractor.total(rangeRows, valueColumn: deviceColumn)
            }
        }

        if let installsAndDeletions, !installsAndDeletions.isEmpty {
            let valueColumn = MetricExtractor.valueColumn(installsAndDeletions)
            let dateColumn = MetricExtractor.dateColumn(installsAndDeletions)
            let eventColumn = MetricExtractor.columnIndex(installsAndDeletions, matching: ["event"])

            let installRows = MetricExtractor.rows(
                installsAndDeletions, where: eventColumn, matchesAny: ["install", "reinstall"]
            )
            let deletionRows = MetricExtractor.rows(
                installsAndDeletions, where: eventColumn, matchesAny: ["delete", "deletion", "uninstall"]
            )
            let rangeInstalls = MetricExtractor.rows(installRows, dateColumn: dateColumn, within: range, now: now)
            let rangeDeletions = MetricExtractor.rows(deletionRows, dateColumn: dateColumn, within: range, now: now)
            metrics.installs = MetricExtractor.total(rangeInstalls, valueColumn: valueColumn)
            metrics.deletions = MetricExtractor.total(rangeDeletions, valueColumn: valueColumn)

            let series = MetricExtractor.dailySeries(
                deletionRows, dateColumn: dateColumn, valueColumn: valueColumn
            )
            metrics.deletionSeries = MetricExtractor.within(series, range: range, now: now)
            let totals = MetricExtractor.periodTotals(series, days: range.days, now: now)
            metrics.deletionsDelta = .between(current: totals.current, previous: totals.previous, lowerIsBetter: true)

            metrics.deletionsByVersion = MetricExtractor.breakdown(
                rangeDeletions,
                dimensionColumn: MetricExtractor.columnIndex(installsAndDeletions, matching: ["app version", "version"]),
                valueColumn: valueColumn
            )
        }

        if let crashesTable, !crashesTable.isEmpty {
            let valueColumn = MetricExtractor.columnIndex(crashesTable, matching: ["crashes", "counts", "count"])
            let dateColumn = MetricExtractor.dateColumn(crashesTable)
            let rangeCrashes = MetricExtractor.rows(crashesTable.rows, dateColumn: dateColumn, within: range, now: now)
            metrics.crashes = MetricExtractor.total(rangeCrashes, valueColumn: valueColumn)
            let series = MetricExtractor.dailySeries(
                crashesTable.rows, dateColumn: dateColumn, valueColumn: valueColumn
            )
            metrics.crashSeries = MetricExtractor.within(series, range: range, now: now)
            metrics.crashesByVersion = MetricExtractor.breakdown(
                rangeCrashes,
                dimensionColumn: MetricExtractor.columnIndex(crashesTable, matching: ["app version", "version"]),
                valueColumn: valueColumn
            )
        }

        return metrics
    }

    /// The model's job on this page is specifically to notice correlations
    /// across these numbers, so retention, churn, crashes and version are all
    /// presented side by side rather than one at a time.
    func factSheet(appName: String, range: AnalyticsTimeRange) -> String {
        var lines = [
            "App: \(appName)",
            "Period: \(range.longLabel)"
        ]
        for point in curve {
            lines.append("Day \(point.day) retention: \(point.rate.percentFormatted)")
        }
        if sessions > 0 { lines.append("Sessions: \(Int(sessions))") }
        if activeDevices > 0 { lines.append("Active devices: \(Int(activeDevices))") }
        if installs > 0 { lines.append("Installs: \(Int(installs))") }
        if deletions > 0 {
            lines.append("Deletions: \(Int(deletions)) (\(deletionRate.percentFormatted) of installs)")
        }
        if crashes > 0 {
            lines.append("Crashes: \(Int(crashes)) (\(crashRate.percentFormatted) per session)")
        }
        if let sessionsDelta {
            lines.append("Sessions change vs previous period: \(sessionsDelta.formatted)")
        }
        if let deletionsDelta {
            lines.append("Deletions change vs previous period: \(deletionsDelta.formatted)")
        }
        if !crashesByVersion.isEmpty {
            let described = crashesByVersion.prefix(3)
                .map { "\($0.label): \(Int($0.value))" }
                .joined(separator: ", ")
            lines.append("Crashes by app version: \(described)")
        }
        if !deletionsByVersion.isEmpty {
            let described = deletionsByVersion.prefix(3)
                .map { "\($0.label): \(Int($0.value))" }
                .joined(separator: ", ")
            lines.append("Deletions by app version: \(described)")
        }
        return lines.joined(separator: "\n")
    }
}
