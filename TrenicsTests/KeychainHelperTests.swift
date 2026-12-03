import Foundation
import Security
import Testing
@testable import Trenics

/// Runs against the simulator's real Keychain, under a service name only
/// these tests use.
@Suite(.serialized) struct KeychainHelperTests {
    let service = "TrenicsTests-\(UUID().uuidString)"

    @Test func savedValueLoadsBack() throws {
        defer { try? KeychainHelper.delete(service: service, account: "a") }
        try KeychainHelper.save("hello", service: service, account: "a")
        #expect(try KeychainHelper.load(service: service, account: "a") == "hello")
    }

    @Test func savingAgainReplacesTheValue() throws {
        defer { try? KeychainHelper.delete(service: service, account: "a") }
        try KeychainHelper.save("one", service: service, account: "a")
        try KeychainHelper.save("two", service: service, account: "a")
        #expect(try KeychainHelper.load(service: service, account: "a") == "two")
    }

    @Test func savingEmptyDeletes() throws {
        try KeychainHelper.save("hello", service: service, account: "a")
        try KeychainHelper.save("", service: service, account: "a")
        #expect(try KeychainHelper.load(service: service, account: "a") == nil)
    }

    @Test func missingItemLoadsNil() throws {
        #expect(try KeychainHelper.load(service: service, account: "missing") == nil)
    }

    @Test func deletingAMissingItemIsNotAnError() throws {
        try KeychainHelper.delete(service: service, account: "missing")
    }

    @Test func itemsStayOnThisDevice() throws {
        defer { try? KeychainHelper.delete(service: service, account: "a") }
        try KeychainHelper.save("hello", service: service, account: "a")
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: "a",
            kSecReturnAttributes as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: AnyObject?
        #expect(SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess)
        let attributes = try #require(result as? [String: Any])
        #expect(attributes[kSecAttrAccessible as String] as? String
                == kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly as String)
    }

    @Test func errorsCarryTheStatus() {
        let error = KeychainError(status: errSecInteractionNotAllowed)
        #expect(error.errorDescription?.contains("\(errSecInteractionNotAllowed)") == true)
    }
}
