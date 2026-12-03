import Foundation

// MARK: - Column extraction

/// Everything the pages need to read a `ReportTable` without knowing the exact
/// column layout Apple happened to ship. Header names differ between the
/// "Standard" and "Detailed" variants of each report, so lookups are keyword
/// based: exact match wins, substring match is the fallback.
nonisolated enum MetricExtractor {

    // MARK: Column lookup

    static func columnIndex(_ table: ReportTable, matching keywords: [String]) -> Int? {
        let normalized = table.headers.map { $0.lowercased().trimmingCharacters(in: .whitespaces) }
        for keyword in keywords {
            let needle = keyword.lowercased()
            if let exact = normalized.firstIndex(of: needle) { return exact }
        }
        for keyword in keywords {
            let needle = keyword.lowercased()
            if let partial = normalized.firstIndex(where: { $0.contains(needle) }) { return partial }
        }
        return nil
    }

    /// The column holding the numeric measurement for this report.
    static func valueColumn(_ table: ReportTable) -> Int? {
        columnIndex(table, matching: [
            "counts", "count", "sessions", "crashes", "units", "installations", "downloads", "value"
        ])
    }

    static func dateColumn(_ table: ReportTable) -> Int? {
        columnIndex(table, matching: ["date", "download date", "processing date"])
    }

    // MARK: Row access

    static func cell(_ row: [String], _ index: Int?) -> String? {
        guard let index, index >= 0, index < row.count else { return nil }
        return row[index]
    }

    static func number(_ row: [String], _ index: Int?) -> Double? {
        guard let raw = cell(row, index) else { return nil }
        // Reports may include thousands separators or a trailing % sign.
        let cleaned = raw.replacingOccurrences(of: ",", with: "")
            .replacingOccurrences(of: "%", with: "")
            .trimmingCharacters(in: .whitespaces)
        return Double(cleaned)
    }

    /// Keeps rows whose `column` value contains any of `values` (case-insensitive).
    static func rows(_ table: ReportTable, where column: Int?, matchesAny values: [String]) -> [[String]] {
        guard let column else { return table.rows }
        let needles = values.map { $0.lowercased() }
        return table.rows.filter { row in
            guard let raw = cell(row, column)?.lowercased() else { return false }
            return needles.contains { raw.contains($0) }
        }
    }

    static func rows(_ table: ReportTable, notMatching column: Int?, values: [String]) -> [[String]] {
        guard let column else { return table.rows }
        let needles = values.map { $0.lowercased() }
        return table.rows.filter { row in
            guard let raw = cell(row, column)?.lowercased() else { return true }
            return !needles.contains { raw.contains($0) }
        }
    }

    // MARK: Aggregation

    static func total(_ rows: [[String]], valueColumn: Int?) -> Double {
        rows.reduce(0) { $0 + (number($1, valueColumn) ?? 0) }
    }

    /// Sums the value column per calendar day, sorted ascending.
    static func dailySeries(_ rows: [[String]], dateColumn: Int?, valueColumn: Int?) -> [TrendPoint] {
        guard let dateColumn else { return [] }
        var buckets: [Date: Double] = [:]
        for row in rows {
            guard let raw = cell(row, dateColumn), let date = ASCDate.parse(raw) else { continue }
            buckets[date, default: 0] += number(row, valueColumn) ?? 0
        }
        return buckets
            .map { TrendPoint(date: $0.key, value: $0.value) }
            .sorted { $0.date < $1.date }
    }

    /// Top-N grouped totals for a dimension such as Source Type or Territory.
    static func breakdown(
        _ rows: [[String]],
        dimensionColumn: Int?,
        valueColumn: Int?,
        limit: Int = 5
    ) -> [BreakdownItem] {
        guard let dimensionColumn else { return [] }
        var buckets: [String: Double] = [:]
        for row in rows {
            guard let key = cell(row, dimensionColumn), !key.isEmpty else { continue }
            buckets[key, default: 0] += number(row, valueColumn) ?? 0
        }
        return buckets
            .map { BreakdownItem(label: $0.key, value: $0.value) }
            .sorted { $0.value > $1.value }
            .prefix(limit)
            .map { $0 }
    }

    /// Rows dated inside the range's current window: the same window
    /// `periodTotals` calls "current", so a page's totals match its deltas.
    /// Falls back to every row when none are dated or none fall inside, so
    /// stale data still shows something.
    static func rows(
        _ rows: [[String]],
        dateColumn: Int?,
        within range: AnalyticsTimeRange,
        now: Date = Date()
    ) -> [[String]] {
        guard let dateColumn else { return rows }
        let dated = rows.compactMap { row in cell(row, dateColumn).flatMap(ASCDate.parse).map { (row, $0) } }
        guard let latest = dated.map(\.1).max() else { return rows }
        let end = min(latest.addingTimeInterval(86_400), now)
        let start = end.addingTimeInterval(-Double(range.days) * 86_400)
        let scoped = dated.filter { $0.1 >= start }.map(\.0)
        return scoped.isEmpty ? rows : scoped
    }

    /// Splits a series into the most recent `days` and the equal window before it.
    ///
    /// The windows end with the latest day that has data, not at `now`. Apple's
    /// reports lag by at least a day, so counting back from `now` left the
    /// current window a day short of the previous one and every comparison
    /// about 1/7 too low.
    static func periodTotals(_ series: [TrendPoint], days: Int, now: Date = Date()) -> (current: Double, previous: Double) {
        let latestDayEnd = series.map(\.date).max().map { $0.addingTimeInterval(86_400) } ?? now
        let end = min(latestDayEnd, now)
        let currentStart = end.addingTimeInterval(-Double(days) * 86_400)
        let previousStart = end.addingTimeInterval(-Double(days) * 2 * 86_400)
        let current = series
            .filter { (point: TrendPoint) in point.date >= currentStart }
            .reduce(0) { $0 + $1.value }
        let previous = series
            .filter { (point: TrendPoint) in point.date >= previousStart && point.date < currentStart }
            .reduce(0) { $0 + $1.value }
        return (current, previous)
    }

    static func within(_ series: [TrendPoint], range: AnalyticsTimeRange, now: Date = Date()) -> [TrendPoint] {
        let cutoff = range.bounds(relativeTo: now).current
        let filtered = series.filter { $0.date >= cutoff }
        // If the report's data is older than the window (common right after
        // creating an ONGOING request), show what exists rather than nothing.
        return filtered.isEmpty ? series : filtered
    }
}

// MARK: - Retention

nonisolated enum RetentionExtractor {
    /// Retention reports lay days out as columns ("Day 1", "Day 7", "Day 28").
    /// Values arrive either as percentages (0–100) or as 0–1 fractions.
    static let trackedDays = [1, 7, 14, 28]

    static func curve(from table: ReportTable) -> [RetentionPoint] {
        guard !table.headers.isEmpty, !table.rows.isEmpty else { return [] }
        var points: [RetentionPoint] = []
        for day in trackedDays {
            guard let column = dayColumn(table, day: day) else { continue }
            let values = table.rows.compactMap { MetricExtractor.number($0, column) }.filter { $0 > 0 }
            guard !values.isEmpty else { continue }
            let mean = values.reduce(0, +) / Double(values.count)
            points.append(RetentionPoint(day: day, rate: normalize(mean)))
        }
        return points
    }

    private static func dayColumn(_ table: ReportTable, day: Int) -> Int? {
        MetricExtractor.columnIndex(table, matching: [
            "day \(day)", "day\(day)", "d\(day)", "\(day) day", "\(day)-day"
        ])
    }

    /// Percentages come through as 0–100 in some report variants and 0–1 in others.
    private static func normalize(_ value: Double) -> Double {
        value > 1 ? min(value / 100, 1) : value
    }
}
