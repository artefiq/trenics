import Foundation
import Security

/// A Keychain call that didn't succeed, with Apple's status code.
nonisolated struct KeychainError: Error, LocalizedError, Equatable {
    let status: OSStatus

    var errorDescription: String? {
        let detail = SecCopyErrorMessageString(status, nil) as String? ?? "Unknown error"
        // A plain string, so the code isn't grouped like a number ("-25,308").
        let code = String(status)
        return String(localized: "Keychain error \(code): \(detail)")
    }
}

/// Reads and writes UTF-8 strings as generic-password items in the Keychain.
///
/// Items are `AfterFirstUnlockThisDeviceOnly`: readable by background work
/// after the first unlock, but never synced through iCloud Keychain or
/// restored onto another device from a backup.
nonisolated enum KeychainHelper {
    static var accessibility: CFString { kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly }

    /// Stores `value`, replacing any existing item. An empty value deletes it.
    static func save(_ value: String, service: String, account: String) throws {
        guard !value.isEmpty else {
            try delete(service: service, account: account)
            return
        }
        let query = baseQuery(service: service, account: account)
        let attributes: [String: Any] = [
            kSecValueData as String: Data(value.utf8),
            kSecAttrAccessible as String: accessibility
        ]
        // Update in place rather than delete-then-add, so a failed write can't
        // leave the old value gone and the new one missing.
        let updateStatus = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
        switch updateStatus {
        case errSecSuccess:
            return
        case errSecItemNotFound:
            let addStatus = SecItemAdd(query.merging(attributes) { $1 } as CFDictionary, nil)
            guard addStatus == errSecSuccess else { throw KeychainError(status: addStatus) }
        default:
            throw KeychainError(status: updateStatus)
        }
    }

    /// The stored value, or nil when there's no item.
    static func load(service: String, account: String) throws -> String? {
        var query = baseQuery(service: service, account: account)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        switch status {
        case errSecSuccess:
            guard let data = result as? Data else { return nil }
            return String(data: data, encoding: .utf8)
        case errSecItemNotFound:
            return nil
        default:
            throw KeychainError(status: status)
        }
    }

    /// Removes the item. Deleting an item that isn't there is not an error.
    static func delete(service: String, account: String) throws {
        let status = SecItemDelete(baseQuery(service: service, account: account) as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw KeychainError(status: status)
        }
    }

    private static func baseQuery(service: String, account: String) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
    }
}
