import Foundation

/// A cached value plus the moment it was fetched.
nonisolated struct CachedPayload<Value: Codable & Sendable>: Codable, Sendable {
    let value: Value
    let fetchedAt: Date
}

/// Names one cache entry. Every entry belongs to an account, so two accounts
/// that can see the same app never read each other's data, and removing an
/// account removes all of its entries.
nonisolated struct CacheKey: Hashable, Sendable {
    let account: UUID
    /// Starts with the app id followed by `-`, which is what
    /// `invalidateAll(appId:account:)` matches on.
    let name: String

    static func report(account: UUID, appId: String, metric: ReportMetric, range: AnalyticsTimeRange) -> CacheKey {
        CacheKey(account: account, name: "\(appId)-\(metric.rawValue)-\(range.rawValue)")
    }

    static func reviews(account: UUID, appId: String) -> CacheKey {
        CacheKey(account: account, name: "\(appId)-reviews")
    }

    static func dashboardMetrics(account: UUID, appId: String) -> CacheKey {
        CacheKey(account: account, name: "\(appId)-dashboard-metrics")
    }

    static func ratingSnapshot(account: UUID, appId: String) -> CacheKey {
        CacheKey(account: account, name: "\(appId)-rating-snapshot")
    }

    static func iconURL(account: UUID, appId: String) -> CacheKey {
        CacheKey(account: account, name: "\(appId)-icon-url")
    }
}

/// JSON files under Caches/AnalyticsCache/<account id>/<entry>.json.
actor AnalyticsCacheStore {
    static let shared = AnalyticsCacheStore()

    /// Entries untouched for this long are deleted at launch.
    static let maxAge: TimeInterval = 30 * 24 * 60 * 60

    private let directory: URL
    private let fileManager = FileManager.default
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    /// `directory` defaults to Caches/AnalyticsCache. Tests pass a temporary folder.
    init(directory: URL? = nil) {
        if let directory {
            self.directory = directory
        } else {
            let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
                ?? URL(fileURLWithPath: NSTemporaryDirectory())
            self.directory = caches.appendingPathComponent("AnalyticsCache", isDirectory: true)
        }
        encoder.dateEncodingStrategy = .iso8601
        decoder.dateDecodingStrategy = .iso8601
        try? FileManager.default.createDirectory(at: self.directory, withIntermediateDirectories: true)
    }

    // MARK: Freshness

    /// True when the value was fetched earlier today — the rule for report data.
    nonisolated static func isFreshForToday(
        _ fetchedAt: Date,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> Bool {
        calendar.isDate(fetchedAt, inSameDayAs: now)
    }

    /// True when the value is younger than `interval` — used for reviews, which
    /// post at any hour rather than on Apple's nightly schedule.
    nonisolated static func isFresh(_ fetchedAt: Date, within interval: TimeInterval, now: Date = Date()) -> Bool {
        now.timeIntervalSince(fetchedAt) < interval
    }

    // MARK: Read / write

    /// The cached value, or nil when there's none or the file can't be read.
    func load<Value: Codable & Sendable>(_ type: Value.Type, key: CacheKey) -> CachedPayload<Value>? {
        guard let data = try? Data(contentsOf: fileURL(for: key)) else { return nil }
        return try? decoder.decode(CachedPayload<Value>.self, from: data)
    }

    @discardableResult
    func save<Value: Codable & Sendable>(_ value: Value, key: CacheKey, now: Date = Date()) -> Date {
        let payload = CachedPayload(value: value, fetchedAt: now)
        if let data = try? encoder.encode(payload) {
            try? fileManager.createDirectory(at: accountDirectory(key.account), withIntermediateDirectories: true)
            try? data.write(to: fileURL(for: key), options: .atomic)
        }
        return now
    }

    func invalidate(key: CacheKey) {
        try? fileManager.removeItem(at: fileURL(for: key))
    }

    /// Drops every entry for one account — used when it's deleted or its
    /// credentials change.
    func invalidateAll(account: UUID) {
        try? fileManager.removeItem(at: accountDirectory(account))
    }

    /// Drops every entry for one app within an account. Matches the app id
    /// exactly, so clearing app `123` leaves app `1234` alone.
    func invalidateAll(appId: String, account: UUID) {
        let prefix = sanitize(appId) + "-"
        for url in contents(of: accountDirectory(account)) where url.lastPathComponent.hasPrefix(prefix) {
            try? fileManager.removeItem(at: url)
        }
    }

    /// Deletes entries last written more than `maxAge` ago, account folders
    /// left empty, and files from before entries were scoped by account.
    /// Returns how many files were removed.
    @discardableResult
    func pruneExpired(maxAge: TimeInterval = AnalyticsCacheStore.maxAge, now: Date = Date()) -> Int {
        var removed = 0
        for url in contents(of: directory) {
            guard isDirectory(url) else {
                // Unscoped entries from earlier versions can't be read any more.
                if (try? fileManager.removeItem(at: url)) != nil { removed += 1 }
                continue
            }
            for file in contents(of: url) {
                let modified = (try? file.resourceValues(forKeys: [.contentModificationDateKey]))?
                    .contentModificationDate ?? .distantPast
                if now.timeIntervalSince(modified) > maxAge,
                   (try? fileManager.removeItem(at: file)) != nil {
                    removed += 1
                }
            }
            if contents(of: url).isEmpty {
                try? fileManager.removeItem(at: url)
            }
        }
        return removed
    }

    // MARK: Paths

    private func accountDirectory(_ account: UUID) -> URL {
        directory.appendingPathComponent(account.uuidString, isDirectory: true)
    }

    private func fileURL(for key: CacheKey) -> URL {
        accountDirectory(key.account).appendingPathComponent("\(sanitize(key.name)).json")
    }

    private func contents(of folder: URL) -> [URL] {
        (try? fileManager.contentsOfDirectory(
            at: folder, includingPropertiesForKeys: [.isDirectoryKey, .contentModificationDateKey]
        )) ?? []
    }

    private func isDirectory(_ url: URL) -> Bool {
        (try? url.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory ?? false
    }

    private nonisolated func sanitize(_ name: String) -> String {
        name.replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: ":", with: "_")
            .replacingOccurrences(of: ".", with: "_")
    }
}
