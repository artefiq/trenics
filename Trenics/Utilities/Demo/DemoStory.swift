import Foundation

/// The sample data behind demo mode: one fictional account with three made-up
/// apps and 90 days of history, always ending yesterday.
///
/// - Habit Garden grows steadily, to show what "good" looks like.
/// - Lumen Photo's impressions fall about 35% after its 4.1 update eight days
///   ago, and day 7 retention slips with them. It's the app *Needs attention*
///   picks.
/// - Pocket Ledger's 3.2 release nine days ago crashes on sync, and a cluster of
///   1–2★ reviews follows, several of them in other languages.
///
/// Everything is generated from a fixed seed, so the same day always produces
/// the same numbers. Tests pass a fixed `now`.
nonisolated struct DemoStory: Sendable {
    let now: Date

    init(now: Date = Date()) {
        self.now = now
    }

    static let days = 90

    // MARK: Apps

    struct App: Sendable {
        let id: String
        let name: String
        let bundleId: String
        /// Base daily impressions 90 days ago.
        let impressionBase: Double
        /// Daily growth in impressions, as a fraction.
        let impressionGrowth: Double
        /// When set, impressions are multiplied by `factor` from `daysAgo` onwards.
        let impressionDrop: (daysAgo: Int, factor: Double)?
        let downloadRate: Double
        let territories: [(String, Double)]
        let versions: (old: String, new: String, releasedDaysAgo: Int)
        /// Day 7 retention, in percent, 90 days ago and today.
        let day7: (start: Double, end: Double)
        /// Day 7 retention change from the release onwards, in points.
        let day7AfterRelease: Double
        let crashesPerDay: (before: Double, after: Double)
        let deletionsPerDay: (before: Double, after: Double)
    }

    static let apps: [App] = [
        App(
            id: "6400000001", name: "Habit Garden", bundleId: "com.example.habitgarden",
            impressionBase: 1_400, impressionGrowth: 0.006, impressionDrop: nil, downloadRate: 0.07,
            territories: [("US", 0.45), ("GB", 0.2), ("DE", 0.15), ("JP", 0.12), ("ID", 0.08)],
            versions: ("2.3", "2.4", 30), day7: (17, 21), day7AfterRelease: 0,
            crashesPerDay: (3, 2), deletionsPerDay: (18, 16)
        ),
        App(
            id: "6400000002", name: "Lumen Photo", bundleId: "com.example.lumenphoto",
            impressionBase: 2_600, impressionGrowth: 0.001, impressionDrop: (8, 0.65), downloadRate: 0.05,
            territories: [("US", 0.35), ("JP", 0.25), ("GB", 0.15), ("FR", 0.15), ("BR", 0.1)],
            versions: ("4.0", "4.1", 8), day7: (22, 22.5), day7AfterRelease: -3,
            crashesPerDay: (6, 7), deletionsPerDay: (40, 55)
        ),
        App(
            id: "6400000003", name: "Pocket Ledger", bundleId: "com.example.pocketledger",
            impressionBase: 900, impressionGrowth: 0.002, impressionDrop: nil, downloadRate: 0.08,
            territories: [("DE", 0.3), ("ID", 0.25), ("US", 0.2), ("ES", 0.15), ("JP", 0.1)],
            versions: ("3.1", "3.2", 9), day7: (24, 26), day7AfterRelease: 0,
            crashesPerDay: (3, 28), deletionsPerDay: (12, 21)
        )
    ]

    static func app(id: String) -> App? {
        apps.first { $0.id == id }
    }

    // MARK: Dates

    private static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }()

    /// Midnight UTC, `daysAgo` days before today. Yesterday is 1.
    func day(_ daysAgo: Int) -> Date {
        let today = Self.calendar.startOfDay(for: now)
        return Self.calendar.date(byAdding: .day, value: -daysAgo, to: today)!
    }

    func dayString(_ daysAgo: Int) -> String {
        let parts = Self.calendar.dateComponents([.year, .month, .day], from: day(daysAgo))
        return String(format: "%04d-%02d-%02d", parts.year!, parts.month!, parts.day!)
    }

    /// Oldest first, ending yesterday.
    private var reportDays: [Int] { Array((1...Self.days).reversed()) }

    // MARK: Reports

    func report(_ metric: ReportMetric, for app: App) -> String {
        var random = SeededRandom(seed: "\(app.id)-\(metric.rawValue)")
        switch metric {
        case .discovery: return discovery(app, &random)
        case .downloads: return downloads(app, &random)
        case .sessions: return sessions(app, &random)
        case .installsAndDeletions: return installsAndDeletions(app, &random)
        case .crashes: return crashes(app, &random)
        case .retention: return retention(app, &random)
        }
    }

    private func impressions(_ app: App, daysAgo: Int) -> Double {
        let elapsed = Double(Self.days - daysAgo)
        var value = app.impressionBase * pow(1 + app.impressionGrowth, elapsed)
        if let drop = app.impressionDrop, daysAgo <= drop.daysAgo {
            value *= drop.factor
        }
        // A weekend lift, so the line isn't suspiciously smooth.
        let weekday = Self.calendar.component(.weekday, from: day(daysAgo))
        if weekday == 1 || weekday == 7 { value *= 1.12 }
        return value
    }

    private func version(_ app: App, daysAgo: Int) -> String {
        daysAgo <= app.versions.releasedDaysAgo ? app.versions.new : app.versions.old
    }

    private func isAfterRelease(_ app: App, daysAgo: Int) -> Bool {
        daysAgo <= app.versions.releasedDaysAgo
    }

    private static let sources: [(String, Double, Double)] = [
        // name, share of impressions, page-view rate
        ("App Store Search", 0.52, 0.24),
        ("App Store Browse", 0.28, 0.16),
        ("App Referrer", 0.12, 0.3),
        ("Web Referrer", 0.08, 0.35)
    ]

    private func discovery(_ app: App, _ random: inout SeededRandom) -> String {
        var lines = ["Date\tApp Name\tApp Apple Identifier\tEvent\tPage Type\tSource Type\tDevice\tTerritory\tCounts\tUnique Counts"]
        for daysAgo in reportDays {
            let total = impressions(app, daysAgo: daysAgo)
            for (source, share, pageRate) in Self.sources {
                for (territory, weight) in app.territories {
                    for (device, deviceShare) in [("iPhone", 0.8), ("iPad", 0.2)] {
                        let count = Int(total * share * weight * deviceShare * random.jitter(0.12))
                        let views = Int(Double(count) * pageRate * random.jitter(0.1))
                        let date = dayString(daysAgo)
                        lines.append("\(date)\t\(app.name)\t\(app.id)\tImpression\tProduct page\t\(source)\t\(device)\t\(territory)\t\(count)\t\(Int(Double(count) * 0.8))")
                        lines.append("\(date)\t\(app.name)\t\(app.id)\tPage view\tProduct page\t\(source)\t\(device)\t\(territory)\t\(views)\t\(Int(Double(views) * 0.85))")
                    }
                }
            }
        }
        return lines.joined(separator: "\n")
    }

    private func downloads(_ app: App, _ random: inout SeededRandom) -> String {
        var lines = ["Date\tApp Apple Identifier\tDownload Type\tTerritory\tDevice\tCounts"]
        for daysAgo in reportDays {
            let total = impressions(app, daysAgo: daysAgo) * app.downloadRate
            for (territory, weight) in app.territories {
                let firstTime = Int(total * weight * 0.85 * random.jitter(0.15))
                let again = Int(total * weight * 0.15 * random.jitter(0.3))
                lines.append("\(dayString(daysAgo))\t\(app.id)\tFirst-time download\t\(territory)\tiPhone\t\(firstTime)")
                lines.append("\(dayString(daysAgo))\t\(app.id)\tRedownload\t\(territory)\tiPhone\t\(again)")
            }
        }
        return lines.joined(separator: "\n")
    }

    private func sessions(_ app: App, _ random: inout SeededRandom) -> String {
        var lines = ["Date\tApp Apple Identifier\tApp Version\tDevice\tSessions\tUnique Devices"]
        for daysAgo in reportDays {
            let base = impressions(app, daysAgo: daysAgo) * app.downloadRate * 9
            let sessions = Int(base * random.jitter(0.08))
            lines.append("\(dayString(daysAgo))\t\(app.id)\t\(version(app, daysAgo: daysAgo))\tiPhone\t\(sessions)\t\(Int(Double(sessions) * 0.42))")
        }
        return lines.joined(separator: "\n")
    }

    private func installsAndDeletions(_ app: App, _ random: inout SeededRandom) -> String {
        var lines = ["Date\tApp Apple Identifier\tEvent\tApp Version\tDevice\tCounts"]
        for daysAgo in reportDays {
            let after = isAfterRelease(app, daysAgo: daysAgo)
            let installs = impressions(app, daysAgo: daysAgo) * app.downloadRate * 0.9
            let deletions = after ? app.deletionsPerDay.after : app.deletionsPerDay.before
            let version = version(app, daysAgo: daysAgo)
            let date = dayString(daysAgo)
            lines.append("\(date)\t\(app.id)\tInstall\t\(version)\tiPhone\t\(Int(installs * random.jitter(0.1)))")
            lines.append("\(date)\t\(app.id)\tReinstall\t\(version)\tiPhone\t\(Int(installs * 0.1 * random.jitter(0.3)))")
            lines.append("\(date)\t\(app.id)\tDelete\t\(version)\tiPhone\t\(Int(deletions * random.jitter(0.2)))")
        }
        return lines.joined(separator: "\n")
    }

    private func crashes(_ app: App, _ random: inout SeededRandom) -> String {
        var lines = ["Date\tApp Apple Identifier\tApp Version\tDevice\tPlatform Version\tCrashes"]
        for daysAgo in reportDays {
            let after = isAfterRelease(app, daysAgo: daysAgo)
            let crashes = after ? app.crashesPerDay.after : app.crashesPerDay.before
            lines.append("\(dayString(daysAgo))\t\(app.id)\t\(version(app, daysAgo: daysAgo))\tiPhone\t26.1\t\(Int(crashes * random.jitter(0.35)))")
        }
        return lines.joined(separator: "\n")
    }

    /// Day 7 retention, in percent, for the cohort that installed `daysAgo` days ago.
    func day7Retention(_ app: App, daysAgo: Int) -> Double {
        let progress = Double(Self.days - daysAgo) / Double(Self.days - 1)
        var value = app.day7.start + (app.day7.end - app.day7.start) * progress
        if isAfterRelease(app, daysAgo: daysAgo) { value += app.day7AfterRelease }
        return value
    }

    private func retention(_ app: App, _ random: inout SeededRandom) -> String {
        var lines = ["Date\tApp Apple Identifier\tDay 1\tDay 7\tDay 14\tDay 28"]
        for daysAgo in reportDays {
            let day7 = day7Retention(app, daysAgo: daysAgo) + random.noise(0.3)
            let day1 = day7 * 2.1 + random.noise(0.5)
            let day14 = day7 * 0.7 + random.noise(0.3)
            let day28 = day7 * 0.48 + random.noise(0.2)
            lines.append(String(format: "%@\t%@\t%.1f\t%.1f\t%.1f\t%.1f", dayString(daysAgo), app.id, day1, day7, day14, day28))
        }
        return lines.joined(separator: "\n")
    }
}

// MARK: - Random numbers

/// SplitMix64, seeded from a string, so the demo is the same on every run.
nonisolated struct SeededRandom {
    private var state: UInt64

    init(seed: String) {
        // FNV-1a, because String.hashValue changes between launches.
        var hash: UInt64 = 0xcbf2_9ce4_8422_2325
        for byte in seed.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 0x100_0000_01b3
        }
        state = hash
    }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    /// Uniform in 0..<1.
    mutating func unit() -> Double {
        Double(next() >> 11) / Double(1 << 53)
    }

    /// A multiplier within ±`spread` of 1.
    mutating func jitter(_ spread: Double) -> Double {
        1 + (unit() * 2 - 1) * spread
    }

    /// An offset within ±`spread`.
    mutating func noise(_ spread: Double) -> Double {
        (unit() * 2 - 1) * spread
    }
}
