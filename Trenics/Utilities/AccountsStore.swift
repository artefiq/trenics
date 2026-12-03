//
//  AccountsStore.swift
//  Trenics
//
//  Created by Ida Bagus Putu Ryan Paramasatya Putra on 14/08/26.
//

import Foundation
internal import Combine

struct APIAccount: Identifiable, Codable, Equatable, Hashable {
    var id: UUID = UUID()
    var label: String
    var issuerId: String
    var keyId: String
    var privateKeyPEM: String

    /// True when a change to this account means its cached data was fetched
    /// with different credentials.
    func hasDifferentCredentials(from other: APIAccount) -> Bool {
        issuerId != other.issuerId || keyId != other.keyId || privateKeyPEM != other.privateKeyPEM
    }
}

// MARK: - Demo account

extension APIAccount {
    /// The read-only sample account behind demo mode. It has placeholder
    /// credentials and is never written to the Keychain.
    static let demo = APIAccount(
        id: UUID(uuidString: "00000000-0000-0000-0000-0000000DE770")!,
        label: "Demo", issuerId: "demo", keyId: "demo", privateKeyPEM: "demo"
    )

    var isDemo: Bool { id == Self.demo.id }

    /// The client for this account: sample data for the demo, App Store
    /// Connect for everything else.
    func makeClient() -> any AppStoreConnectAPI {
        isDemo ? DemoClient() : AppStoreConnectClient(account: self)
    }
}

// MARK: - Secret storage

/// Where private keys live. The app uses the Keychain; previews and tests use
/// memory.
protocol SecretStore {
    func save(_ value: String, for name: String) throws
    func load(_ name: String) throws -> String?
    func delete(_ name: String) throws
}

struct KeychainSecretStore: SecretStore {
    let service: String

    func save(_ value: String, for name: String) throws {
        try KeychainHelper.save(value, service: service, account: name)
    }

    func load(_ name: String) throws -> String? {
        try KeychainHelper.load(service: service, account: name)
    }

    func delete(_ name: String) throws {
        try KeychainHelper.delete(service: service, account: name)
    }
}

final class InMemorySecretStore: SecretStore {
    private(set) var values: [String: String]

    init(_ values: [String: String] = [:]) {
        self.values = values
    }

    func save(_ value: String, for name: String) throws { values[name] = value }
    func load(_ name: String) throws -> String? { values[name] }
    func delete(_ name: String) throws { values[name] = nil }
}

// MARK: - Accounts

/// The parts of an account that aren't secret. Stored in UserDefaults, while
/// each private key gets its own Keychain item.
nonisolated struct StoredAccount: Codable, Equatable {
    let id: UUID
    let label: String
    let issuerId: String
    let keyId: String
}

final class AccountsStore: ObservableObject {
    @Published private(set) var accounts: [APIAccount]

    @Published var selectedAccountId: UUID? {
        didSet { defaults.set(selectedAccountId?.uuidString, forKey: Keys.selection) }
    }

    /// How many apps each account has, filled in when the dashboard loads them.
    /// Kept in memory only; it's display information, not account data.
    @Published var appCounts: [UUID: Int] = [:]

    enum Keys {
        static let accountList = "accounts_v2"
        static let selection = "selectedAccountId"
        /// Whether the demo account is in the list. The account itself isn't stored.
        static let demoActive = "demoActive"
        /// Before v2, every account (keys included) was one JSON blob in a
        /// single Keychain item.
        static let legacyBlob = "accounts_v1"
        /// The single key stored by the app before it supported several accounts.
        static let legacySingleKey = "p8key"

        static func privateKey(_ id: UUID) -> String { "key-\(id.uuidString)" }
    }

    private let defaults: UserDefaults
    private let secrets: SecretStore
    private let cache: AnalyticsCacheStore?

    init(
        defaults: UserDefaults = .standard,
        secrets: SecretStore = KeychainSecretStore(service: "AppStoreStats"),
        cache: AnalyticsCacheStore? = .shared
    ) {
        self.defaults = defaults
        self.secrets = secrets
        self.cache = cache

        let loaded = Self.migrateIfNeeded(defaults: defaults, secrets: secrets)
            ?? Self.loadAccounts(defaults: defaults, secrets: secrets)
        accounts = defaults.bool(forKey: Keys.demoActive) ? loaded + [.demo] : loaded

        if let idString = defaults.string(forKey: Keys.selection),
           let uuid = UUID(uuidString: idString),
           accounts.contains(where: { $0.id == uuid }) {
            selectedAccountId = uuid
        } else {
            selectedAccountId = accounts.first?.id
        }
    }

    var selectedAccount: APIAccount? {
        accounts.first { $0.id == selectedAccountId }
    }

    var isDemoActive: Bool { accounts.contains(where: \.isDemo) }

    // MARK: Demo

    /// Adds the sample account and switches to it.
    func startDemo() {
        if !isDemoActive {
            accounts.append(.demo)
            defaults.set(true, forKey: Keys.demoActive)
        }
        selectedAccountId = APIAccount.demo.id
    }

    /// Removes the sample account and its cached data. With no real account
    /// left, the app goes back to onboarding.
    func leaveDemo() {
        guard isDemoActive else { return }
        accounts.removeAll(where: \.isDemo)
        defaults.set(false, forKey: Keys.demoActive)
        clearCache(for: APIAccount.demo.id)
        if selectedAccountId == APIAccount.demo.id {
            selectedAccountId = accounts.first?.id
        }
    }

    // MARK: Changes
    //
    // Each change writes the key first and only updates the list once that
    // succeeds, so a failed Keychain write leaves everything as it was and
    // the error reaches the caller.

    func addAccount(_ account: APIAccount) throws {
        try secrets.save(account.privateKeyPEM, for: Keys.privateKey(account.id))
        accounts.append(account)
        persistList()
        // Adding a real key while trying the demo means "show me my apps now".
        if selectedAccountId == nil || selectedAccount?.isDemo == true {
            selectedAccountId = account.id
        }
    }

    func updateAccount(_ account: APIAccount) throws {
        // The demo account is read-only.
        guard !account.isDemo else { return }
        guard let index = accounts.firstIndex(where: { $0.id == account.id }) else { return }
        let previous = accounts[index]
        if account.privateKeyPEM != previous.privateKeyPEM {
            try secrets.save(account.privateKeyPEM, for: Keys.privateKey(account.id))
        }
        accounts[index] = account
        persistList()
        if account.hasDifferentCredentials(from: previous) {
            clearCache(for: account.id)
        }
    }

    func deleteAccount(_ account: APIAccount) throws {
        guard !account.isDemo else { return leaveDemo() }
        try secrets.delete(Keys.privateKey(account.id))
        accounts.removeAll { $0.id == account.id }
        persistList()
        clearCache(for: account.id)
        if selectedAccountId == account.id {
            selectedAccountId = accounts.first?.id
        }
    }

    func makeClient(for account: APIAccount) -> any AppStoreConnectAPI {
        account.makeClient()
    }

    // MARK: Persistence

    private func persistList() {
        Self.writeList(accounts.filter { !$0.isDemo }, to: defaults)
    }

    private func clearCache(for id: UUID) {
        guard let cache else { return }
        Task { await cache.invalidateAll(account: id) }
    }

    private static func writeList(_ accounts: [APIAccount], to defaults: UserDefaults) {
        let stored = accounts.map {
            StoredAccount(id: $0.id, label: $0.label, issuerId: $0.issuerId, keyId: $0.keyId)
        }
        defaults.set(try? JSONEncoder().encode(stored), forKey: Keys.accountList)
    }

    private static func loadAccounts(defaults: UserDefaults, secrets: SecretStore) -> [APIAccount] {
        guard let data = defaults.data(forKey: Keys.accountList),
              let stored = try? JSONDecoder().decode([StoredAccount].self, from: data) else { return [] }
        return stored.map { item in
            // A key that can't be read shows up as an incomplete account,
            // which asks the user to paste it again rather than hiding it.
            let pem = (try? secrets.load(Keys.privateKey(item.id))) ?? nil
            return APIAccount(
                id: item.id, label: item.label, issuerId: item.issuerId,
                keyId: item.keyId, privateKeyPEM: pem ?? ""
            )
        }
    }

    /// Moves accounts out of the old single-blob item, once. Returns the
    /// accounts when there was something to migrate, nil otherwise.
    ///
    /// The old blob is only deleted after every key and the list are written,
    /// so a failure part-way keeps the old data and the next launch retries.
    /// Until then the accounts are still usable from the blob in memory.
    private static func migrateIfNeeded(defaults: UserDefaults, secrets: SecretStore) -> [APIAccount]? {
        defer { try? secrets.delete(Keys.legacySingleKey) }
        guard defaults.data(forKey: Keys.accountList) == nil else {
            // Already migrated; finish the clean-up if a past launch couldn't.
            try? secrets.delete(Keys.legacyBlob)
            return nil
        }
        guard let blob = try? secrets.load(Keys.legacyBlob),
              let legacy = try? JSONDecoder().decode([APIAccount].self, from: Data(blob.utf8)) else {
            return nil
        }
        do {
            for account in legacy {
                try secrets.save(account.privateKeyPEM, for: Keys.privateKey(account.id))
            }
            writeList(legacy, to: defaults)
            try secrets.delete(Keys.legacyBlob)
        } catch {
            // Leave the blob for the next launch.
        }
        return legacy
    }
}

#if DEBUG
extension AccountsStore {
    /// A store that touches neither the Keychain nor the user's defaults.
    static func inMemory(_ accounts: [APIAccount] = []) -> AccountsStore {
        let defaults = UserDefaults(suiteName: "preview-\(UUID().uuidString)")!
        let store = AccountsStore(defaults: defaults, secrets: InMemorySecretStore(), cache: nil)
        for account in accounts {
            try? store.addAccount(account)
        }
        return store
    }
}
#endif
