import Foundation
import Testing
@testable import Trenics

/// A secret store whose writes can be made to fail, like a full or locked Keychain.
final class FailingSecretStore: SecretStore {
    var inner = InMemorySecretStore()
    var failWrites = false
    var failDeletes = false

    func save(_ value: String, for name: String) throws {
        if failWrites { throw KeychainError(status: errSecInteractionNotAllowed) }
        try inner.save(value, for: name)
    }
    func load(_ name: String) throws -> String? { try inner.load(name) }
    func delete(_ name: String) throws {
        if failDeletes { throw KeychainError(status: errSecInteractionNotAllowed) }
        try inner.delete(name)
    }
}

@Suite struct AccountsStoreTests {
    let defaults: UserDefaults
    let secrets = FailingSecretStore()

    init() {
        defaults = UserDefaults(suiteName: "AccountsStoreTests-\(UUID().uuidString)")!
    }

    private func makeStore(cache: AnalyticsCacheStore? = nil) -> AccountsStore {
        AccountsStore(defaults: defaults, secrets: secrets, cache: cache)
    }

    private func account(_ label: String, pem: String = "PEM") -> APIAccount {
        APIAccount(label: label, issuerId: "issuer-\(label)", keyId: "KEY\(label)", privateKeyPEM: pem)
    }

    // MARK: Selection

    @Test func firstAccountIsSelected() throws {
        let store = makeStore()
        let first = account("one")
        try store.addAccount(first)
        #expect(store.selectedAccountId == first.id)
    }

    @Test func secondAccountKeepsTheSelection() throws {
        let store = makeStore()
        let first = account("one")
        try store.addAccount(first)
        try store.addAccount(account("two"))
        #expect(store.selectedAccountId == first.id)
        #expect(store.accounts.count == 2)
    }

    @Test func deletingTheSelectedAccountSelectsTheNextOne() throws {
        let store = makeStore()
        let first = account("one"), second = account("two")
        try store.addAccount(first)
        try store.addAccount(second)
        try store.deleteAccount(first)
        #expect(store.selectedAccountId == second.id)
        try store.deleteAccount(second)
        #expect(store.selectedAccountId == nil)
        #expect(store.accounts.isEmpty)
    }

    // MARK: Updates

    @Test func updateReplacesInPlace() throws {
        let store = makeStore()
        var first = account("one")
        try store.addAccount(first)
        try store.addAccount(account("two"))
        first.label = "renamed"
        try store.updateAccount(first)
        #expect(store.accounts.map(\.label) == ["renamed", "two"])
    }

    @Test func updateOfUnknownAccountDoesNothing() throws {
        let store = makeStore()
        try store.addAccount(account("one"))
        try store.updateAccount(account("stranger"))
        #expect(store.accounts.map(\.label) == ["one"])
    }

    // MARK: Storage layout

    @Test func keysAreStoredPerAccountAndNotInDefaults() throws {
        let store = makeStore()
        let first = account("one", pem: "SECRET-ONE")
        try store.addAccount(first)
        #expect(try secrets.load(AccountsStore.Keys.privateKey(first.id)) == "SECRET-ONE")

        let list = try #require(defaults.data(forKey: AccountsStore.Keys.accountList))
        #expect(!String(decoding: list, as: UTF8.self).contains("SECRET-ONE"))
        let stored = try JSONDecoder().decode([StoredAccount].self, from: list)
        #expect(stored == [StoredAccount(id: first.id, label: "one", issuerId: "issuer-one", keyId: "KEYone")])
    }

    @Test func deleteRemovesTheKey() throws {
        let store = makeStore()
        let first = account("one")
        try store.addAccount(first)
        try store.deleteAccount(first)
        #expect(try secrets.load(AccountsStore.Keys.privateKey(first.id)) == nil)
    }

    @Test func reloadingGivesTheSameAccountsAndSelection() throws {
        let store = makeStore()
        let first = account("one", pem: "K1"), second = account("two", pem: "K2")
        try store.addAccount(first)
        try store.addAccount(second)
        store.selectedAccountId = second.id

        let reloaded = makeStore()
        #expect(reloaded.accounts == [first, second])
        #expect(reloaded.selectedAccountId == second.id)
    }

    @Test func staleSelectionFallsBackToTheFirstAccount() throws {
        let store = makeStore()
        let first = account("one")
        try store.addAccount(first)
        defaults.set(UUID().uuidString, forKey: AccountsStore.Keys.selection)
        #expect(makeStore().selectedAccountId == first.id)
    }

    @Test func unreadableKeyLoadsAsAnIncompleteAccount() throws {
        let store = makeStore()
        let first = account("one")
        try store.addAccount(first)
        try secrets.inner.delete(AccountsStore.Keys.privateKey(first.id))
        let reloaded = makeStore()
        #expect(reloaded.accounts.first?.privateKeyPEM == "")
        #expect(reloaded.accounts.first?.isUsable == false)
    }

    // MARK: Failures

    @Test func failedAddIsReportedAndChangesNothing() throws {
        let store = makeStore()
        secrets.failWrites = true
        #expect(throws: KeychainError.self) { try store.addAccount(account("one")) }
        #expect(store.accounts.isEmpty)
        #expect(store.selectedAccountId == nil)
        #expect(defaults.data(forKey: AccountsStore.Keys.accountList) == nil)
    }

    @Test func failedKeyChangeKeepsTheOldKey() throws {
        let store = makeStore()
        var first = account("one", pem: "OLD")
        try store.addAccount(first)
        secrets.failWrites = true
        first.privateKeyPEM = "NEW"
        #expect(throws: KeychainError.self) { try store.updateAccount(first) }
        #expect(store.accounts.first?.privateKeyPEM == "OLD")
        #expect(makeStore().accounts.first?.privateKeyPEM == "OLD")
    }

    @Test func renameDoesNotRewriteTheKey() throws {
        let store = makeStore()
        var first = account("one")
        try store.addAccount(first)
        secrets.failWrites = true
        first.label = "renamed"
        try store.updateAccount(first)
        #expect(store.accounts.first?.label == "renamed")
    }

    @Test func failedDeleteKeepsTheAccount() throws {
        let store = makeStore()
        let first = account("one")
        try store.addAccount(first)
        secrets.failDeletes = true
        #expect(throws: KeychainError.self) { try store.deleteAccount(first) }
        #expect(store.accounts == [first])
    }

    // MARK: Migration

    private func seedLegacy(_ accounts: [APIAccount]) throws {
        let blob = String(decoding: try JSONEncoder().encode(accounts), as: UTF8.self)
        try secrets.inner.save(blob, for: AccountsStore.Keys.legacyBlob)
        try secrets.inner.save("OLD-SINGLE-KEY", for: AccountsStore.Keys.legacySingleKey)
    }

    @Test func migratesTheLegacyBlobOnce() throws {
        let first = account("one", pem: "K1"), second = account("two", pem: "K2")
        try seedLegacy([first, second])

        let store = makeStore()
        #expect(store.accounts == [first, second])
        #expect(store.selectedAccountId == first.id)
        #expect(try secrets.load(AccountsStore.Keys.privateKey(second.id)) == "K2")
        #expect(try secrets.load(AccountsStore.Keys.legacyBlob) == nil)
        #expect(try secrets.load(AccountsStore.Keys.legacySingleKey) == nil)
        #expect(makeStore().accounts == [first, second])
    }

    @Test func failedMigrationKeepsTheBlobAndRetries() throws {
        let first = account("one", pem: "K1")
        try seedLegacy([first])
        secrets.failWrites = true

        let store = makeStore()
        #expect(store.accounts == [first], "still usable from the blob this launch")
        #expect(try secrets.load(AccountsStore.Keys.legacyBlob) != nil)
        #expect(defaults.data(forKey: AccountsStore.Keys.accountList) == nil)

        secrets.failWrites = false
        #expect(makeStore().accounts == [first])
        #expect(try secrets.load(AccountsStore.Keys.legacyBlob) == nil)
    }

    // MARK: Cache

    private func waitUntil(_ condition: () async -> Bool) async -> Bool {
        for _ in 0..<200 {
            if await condition() { return true }
            try? await Task.sleep(for: .milliseconds(5))
        }
        return false
    }

    @Test func deletingAnAccountClearsItsCache() async throws {
        let cache = AnalyticsCacheStore(directory: FileManager.default.temporaryDirectory
            .appendingPathComponent("accounts-cache-\(UUID().uuidString)"))
        let store = makeStore(cache: cache)
        let first = account("one")
        try store.addAccount(first)
        await cache.save("x", key: .reviews(account: first.id, appId: "1"))
        try store.deleteAccount(first)
        #expect(await waitUntil { await cache.load(String.self, key: .reviews(account: first.id, appId: "1")) == nil })
    }

    @Test func changingTheKeyClearsTheCacheButRenamingDoesNot() async throws {
        let cache = AnalyticsCacheStore(directory: FileManager.default.temporaryDirectory
            .appendingPathComponent("accounts-cache-\(UUID().uuidString)"))
        let store = makeStore(cache: cache)
        var first = account("one")
        try store.addAccount(first)
        let key = CacheKey.reviews(account: first.id, appId: "1")
        await cache.save("x", key: key)

        first.label = "renamed"
        try store.updateAccount(first)
        try await Task.sleep(for: .milliseconds(50))
        #expect(await cache.load(String.self, key: key)?.value == "x")

        first.keyId = "NEWKEY"
        try store.updateAccount(first)
        #expect(await waitUntil { await cache.load(String.self, key: key) == nil })
    }
}
