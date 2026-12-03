import Foundation
import Testing
@testable import Trenics

@Suite struct AnalyticsCacheStoreTests {
    let folder: URL
    let cache: AnalyticsCacheStore
    let account = UUID()

    init() {
        folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("cache-tests-\(UUID().uuidString)", isDirectory: true)
        cache = AnalyticsCacheStore(directory: folder)
    }

    private func files(in account: UUID? = nil) -> [String] {
        let dir = account.map { folder.appendingPathComponent($0.uuidString) } ?? folder
        return ((try? FileManager.default.contentsOfDirectory(atPath: dir.path)) ?? []).sorted()
    }

    // MARK: Read / write

    @Test func savedValueLoadsWithItsFetchTime() async {
        let key = CacheKey.reviews(account: account, appId: "123")
        let stamped = await cache.save(["a", "b"], key: key, now: Fixture.now)
        let loaded = await cache.load([String].self, key: key)
        #expect(stamped == Fixture.now)
        #expect(loaded?.value == ["a", "b"])
        #expect(loaded?.fetchedAt == Fixture.now)
    }

    @Test func missingKeyLoadsNil() async {
        #expect(await cache.load(String.self, key: .reviews(account: account, appId: "nope")) == nil)
    }

    @Test func corruptFileLoadsNil() async throws {
        let key = CacheKey.reviews(account: account, appId: "123")
        await cache.save("ok", key: key)
        let file = folder.appendingPathComponent(account.uuidString).appendingPathComponent("123-reviews.json")
        try Data("{not json".utf8).write(to: file)
        #expect(await cache.load(String.self, key: key) == nil)
    }

    @Test func wrongTypeLoadsNil() async {
        let key = CacheKey.reviews(account: account, appId: "123")
        await cache.save("text", key: key)
        #expect(await cache.load(Int.self, key: key) == nil)
    }

    @Test func invalidateRemovesOneKey() async {
        let reviews = CacheKey.reviews(account: account, appId: "123")
        let icon = CacheKey.iconURL(account: account, appId: "123")
        await cache.save("r", key: reviews)
        await cache.save("i", key: icon)
        await cache.invalidate(key: reviews)
        #expect(await cache.load(String.self, key: reviews) == nil)
        #expect(await cache.load(String.self, key: icon)?.value == "i")
    }

    // MARK: Scoping

    @Test func accountsDontShareEntries() async {
        let other = UUID()
        await cache.save("mine", key: .reviews(account: account, appId: "123"))
        await cache.save("theirs", key: .reviews(account: other, appId: "123"))
        #expect(await cache.load(String.self, key: .reviews(account: account, appId: "123"))?.value == "mine")
        #expect(await cache.load(String.self, key: .reviews(account: other, appId: "123"))?.value == "theirs")
    }

    @Test func invalidateAllForAnAccountLeavesOthers() async {
        let other = UUID()
        await cache.save("a", key: .reviews(account: account, appId: "123"))
        await cache.save("b", key: .dashboardMetrics(account: account, appId: "456"))
        await cache.save("c", key: .reviews(account: other, appId: "123"))
        await cache.invalidateAll(account: account)
        #expect(await cache.load(String.self, key: .reviews(account: account, appId: "123")) == nil)
        #expect(await cache.load(String.self, key: .dashboardMetrics(account: account, appId: "456")) == nil)
        #expect(await cache.load(String.self, key: .reviews(account: other, appId: "123"))?.value == "c")
    }

    /// The bug from finding 6: clearing by prefix wiped app 1234 with app 123.
    @Test func invalidateAllForAppMatchesTheIdExactly() async {
        await cache.save("a", key: .reviews(account: account, appId: "123"))
        await cache.save("b", key: .report(account: account, appId: "123", metric: .sessions, range: .week))
        await cache.save("c", key: .reviews(account: account, appId: "1234"))
        await cache.invalidateAll(appId: "123", account: account)
        #expect(await cache.load(String.self, key: .reviews(account: account, appId: "123")) == nil)
        #expect(await cache.load(String.self, key: .report(account: account, appId: "123", metric: .sessions, range: .week)) == nil)
        #expect(await cache.load(String.self, key: .reviews(account: account, appId: "1234"))?.value == "c")
    }

    // MARK: Pruning

    @Test func pruneDeletesOnlyOldEntries() async throws {
        let old = CacheKey.reviews(account: account, appId: "old")
        let fresh = CacheKey.reviews(account: account, appId: "fresh")
        await cache.save("o", key: old)
        await cache.save("f", key: fresh)
        let oldFile = folder.appendingPathComponent(account.uuidString).appendingPathComponent("old-reviews.json")
        try FileManager.default.setAttributes(
            [.modificationDate: Date().addingTimeInterval(-31 * 86_400)], ofItemAtPath: oldFile.path
        )

        let removed = await cache.pruneExpired()
        #expect(removed == 1)
        #expect(await cache.load(String.self, key: old) == nil)
        #expect(await cache.load(String.self, key: fresh)?.value == "f")
    }

    @Test func pruneRemovesEmptiedAccountFolders() async throws {
        await cache.save("o", key: .reviews(account: account, appId: "old"))
        let removed = await cache.pruneExpired(now: Date().addingTimeInterval(31 * 86_400))
        #expect(removed == 1)
        #expect(files().isEmpty)
    }

    /// Entries written before keys were scoped by account sit at the top
    /// level and can never be read again.
    @Test func pruneRemovesUnscopedLegacyFiles() async throws {
        try Data("{}".utf8).write(to: folder.appendingPathComponent("123-reviews.json"))
        await cache.save("keep", key: .reviews(account: account, appId: "123"))
        await cache.pruneExpired()
        #expect(files() == [account.uuidString])
        #expect(files(in: account) == ["123-reviews.json"])
    }

    // MARK: Freshness

    @Test func freshForTodayUntilMidnight() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Jakarta")!
        // 08:00 in Jakarta (UTC+7) on 30 Nov.
        let fetched = Fixture.utc(2026, 11, 30, 1)
        let lateSameDay = Fixture.utc(2026, 11, 30, 16, 59)   // 23:59 local
        let justAfterMidnight = Fixture.utc(2026, 11, 30, 17, 1) // 00:01 local, 1 Dec
        #expect(AnalyticsCacheStore.isFreshForToday(fetched, now: lateSameDay, calendar: calendar))
        #expect(!AnalyticsCacheStore.isFreshForToday(fetched, now: justAfterMidnight, calendar: calendar))
    }

    @Test func freshWithinInterval() {
        let fetched = Fixture.now
        #expect(AnalyticsCacheStore.isFresh(fetched, within: 3600, now: fetched.addingTimeInterval(3599)))
        #expect(!AnalyticsCacheStore.isFresh(fetched, within: 3600, now: fetched.addingTimeInterval(3601)))
    }
}
