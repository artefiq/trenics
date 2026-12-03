import Foundation

// MARK: - Time range

nonisolated enum AnalyticsTimeRange: Int, CaseIterable, Identifiable, Sendable, Codable {
    case week = 7
    case month = 30
    case quarter = 90

    var id: Int { rawValue }
    var days: Int { rawValue }
    var label: String { String(localized: "\(rawValue)D", comment: "Time range picker: days, e.g. 7D") }
    var longLabel: String { "Last \(rawValue) days" }

    /// Apple produces one report instance per granularity period. Asking for
    /// DAILY over 90 days would mean 90 instance downloads, so coarser ranges
    /// step up to weekly/monthly instances instead.
    var granularity: ReportGranularity {
        switch self {
        case .week: return .daily
        case .month: return .weekly
        case .quarter: return .monthly
        }
    }

    /// How many of the most recent instances to pull to cover the range.
    var instanceCount: Int {
        switch self {
        case .week: return 7
        case .month: return 5
        case .quarter: return 4
        }
    }

    /// Start of the window, and the start of the equal-length window before it
    /// (used for period-over-period deltas).
    func bounds(relativeTo now: Date = Date()) -> (current: Date, previous: Date) {
        let current = now.addingTimeInterval(-Double(days) * 86_400)
        let previous = now.addingTimeInterval(-Double(days) * 2 * 86_400)
        return (current, previous)
    }
}

nonisolated enum ReportGranularity: String, Sendable, Codable {
    case daily = "DAILY"
    case weekly = "WEEKLY"
    case monthly = "MONTHLY"
}

// MARK: - Report metrics

/// A logical metric the UI needs, mapped onto whichever App Store Connect
/// analytics report actually carries it. Report names vary by account and by
/// what Apple has enabled, so matching is by name substring rather than by a
/// hardcoded identifier.
nonisolated enum ReportMetric: String, CaseIterable, Sendable, Codable {
    /// Impressions *and* product page views live in one report, keyed by an "Event" column.
    case discovery
    case downloads
    case installsAndDeletions
    case sessions
    case retention
    case crashes

    var displayName: String {
        switch self {
        case .discovery: return "Discovery & Engagement"
        case .downloads: return "Downloads"
        case .installsAndDeletions: return "Installs & Deletions"
        case .sessions: return "Sessions"
        case .retention: return "Retention"
        case .crashes: return "Crashes"
        }
    }

    /// `displayName` in the user's language, for messages shown in the app.
    /// `displayName` itself stays English: the demo uses it as a report name.
    var localizedName: String {
        switch self {
        case .discovery: String(localized: "Discovery & Engagement")
        case .downloads: String(localized: "Downloads")
        case .installsAndDeletions: String(localized: "Installs & Deletions")
        case .sessions: String(localized: "Sessions")
        case .retention: String(localized: "Retention")
        case .crashes: String(localized: "Crashes")
        }
    }

    /// Ordered best-match first; compared case-insensitively as substrings.
    var reportNameCandidates: [String] {
        switch self {
        case .discovery:
            return ["app store discovery and engagement detailed",
                    "app store discovery and engagement standard",
                    "discovery and engagement",
                    "app store discovery"]
        case .downloads:
            return ["app downloads detailed", "app downloads standard", "app downloads", "downloads"]
        case .installsAndDeletions:
            return ["app store installation and deletion detailed",
                    "app store installation and deletion standard",
                    "installation and deletion", "installs and deletions"]
        case .sessions:
            return ["app sessions detailed", "app sessions standard", "app sessions", "sessions"]
        case .retention:
            return ["app retention detailed", "app retention standard", "retention"]
        case .crashes:
            return ["app crashes expanded", "app crashes detailed", "app crashes", "crashes"]
        }
    }

    var category: String? {
        switch self {
        case .discovery: return "APP_STORE_ENGAGEMENT"
        case .downloads: return "COMMERCE"
        case .installsAndDeletions, .sessions, .retention: return "APP_USAGE"
        case .crashes: return "PERFORMANCE"
        }
    }
}

// MARK: - Derived series

nonisolated struct TrendPoint: Identifiable, Sendable, Equatable {
    var id: Date { date }
    let date: Date
    let value: Double
}

nonisolated struct BreakdownItem: Identifiable, Sendable, Equatable {
    var id: String { label }
    let label: String
    let value: Double

    func share(of total: Double) -> Double {
        total > 0 ? value / total : 0
    }
}

nonisolated struct FunnelStage: Identifiable, Sendable, Equatable {
    var id: String { label }
    let label: String
    let value: Double
}

nonisolated struct RetentionPoint: Identifiable, Sendable, Equatable {
    var id: Int { day }
    let day: Int
    /// 0...1
    let rate: Double
}

/// Period-over-period change, expressed as a fraction (0.12 == +12%).
nonisolated struct MetricDelta: Sendable, Equatable {
    let change: Double
    /// Some metrics are better when they fall (deletions, crashes).
    let lowerIsBetter: Bool

    var isPositive: Bool { lowerIsBetter ? change <= 0 : change >= 0 }
    var formatted: String {
        let pct = abs(change) * 100
        let sign = change >= 0 ? "+" : "−"
        return String(format: "%@%.1f%%", sign, pct)
    }

    static func between(current: Double, previous: Double, lowerIsBetter: Bool = false) -> MetricDelta? {
        guard previous > 0 else { return nil }
        return MetricDelta(change: (current - previous) / previous, lowerIsBetter: lowerIsBetter)
    }
}

// MARK: - Date handling

/// App Store Connect emits `yyyy-MM-dd`. Parsed by hand so the helper stays
/// `Sendable` and usable from detached parsing tasks (DateFormatter is not).
nonisolated enum ASCDate {
    static func parse(_ raw: String) -> Date? {
        let trimmed = raw.trimmingCharacters(in: .whitespaces)
        let parts = trimmed.split(separator: "-")
        guard parts.count >= 3,
              let year = Int(parts[0]),
              let month = Int(parts[1]),
              let day = Int(parts[2].prefix(2)) else { return nil }
        var components = DateComponents()
        components.year = year
        components.month = month
        components.day = day
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .gmt
        return calendar.date(from: components)
    }

    /// Reviews use full ISO-8601 timestamps, with or without fractional seconds.
    static func parseTimestamp(_ raw: String) -> Date? {
        ISO8601DateFormatter.shared.date(from: raw)
            ?? ISO8601DateFormatter.withoutFractionalSeconds.date(from: raw)
            ?? parse(raw)
    }
}

nonisolated extension ISO8601DateFormatter {
    nonisolated(unsafe) static let shared: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()

    /// Accepts `2026-11-20T09:15:00-08:00`, which `shared` rejects.
    nonisolated(unsafe) static let withoutFractionalSeconds: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter
    }()
}
