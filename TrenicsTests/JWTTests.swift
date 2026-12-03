import CryptoKit
import Foundation
import Testing
@testable import Trenics

@Suite struct JWTTests {
    private func token() throws -> String {
        try AppStoreConnectJWT.generate(issuerId: "issuer-123", keyId: "KEY123", privateKeyPEM: Fixture.testKeyPEM())
    }

    private func segments(_ token: String) -> [String] {
        token.split(separator: ".", omittingEmptySubsequences: false).map(String.init)
    }

    private func decodeBase64URL(_ segment: String) throws -> Data {
        var base64 = segment.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        base64 += String(repeating: "=", count: (4 - base64.count % 4) % 4)
        return try #require(Data(base64Encoded: base64))
    }

    private func json(_ segment: String) throws -> [String: Any] {
        try #require(JSONSerialization.jsonObject(with: decodeBase64URL(segment)) as? [String: Any])
    }

    @Test func hasThreeBase64URLSegments() throws {
        let parts = segments(try token())
        #expect(parts.count == 3)
        for part in parts {
            #expect(!part.isEmpty)
            #expect(!part.contains("+") && !part.contains("/") && !part.contains("="))
        }
    }

    @Test func headerNamesTheKey() throws {
        let header = try json(segments(try token())[0])
        #expect(header["alg"] as? String == "ES256")
        #expect(header["kid"] as? String == "KEY123")
        #expect(header["typ"] as? String == "JWT")
    }

    @Test func payloadExpiresAfterNineteenMinutes() throws {
        let payload = try json(segments(try token())[1])
        #expect(payload["iss"] as? String == "issuer-123")
        #expect(payload["aud"] as? String == "appstoreconnect-v1")
        let iat = try #require(payload["iat"] as? Int)
        let exp = try #require(payload["exp"] as? Int)
        #expect(exp - iat == 1140)
        #expect(exp - iat < 20 * 60, "Apple rejects tokens that live longer than 20 minutes")
    }

    @Test func signatureVerifiesWithThePublicKey() throws {
        let parts = segments(try token())
        let publicKey = try P256.Signing.PrivateKey(pemRepresentation: Fixture.testKeyPEM()).publicKey
        let signature = try P256.Signing.ECDSASignature(rawRepresentation: decodeBase64URL(parts[2]))
        #expect(publicKey.isValidSignature(signature, for: Data("\(parts[0]).\(parts[1])".utf8)))
    }

    @Test func garbageKeyThrowsInvalidKey() {
        #expect(throws: JWTError.invalidKey) {
            try AppStoreConnectJWT.generate(issuerId: "i", keyId: "k", privateKeyPEM: "not a key")
        }
    }

    @Test func emptyKeyThrowsInvalidKey() {
        #expect(throws: JWTError.invalidKey) {
            try AppStoreConnectJWT.generate(issuerId: "i", keyId: "k", privateKeyPEM: "")
        }
    }

    /// CredentialsView stores the pasted text as-is, so the signer has to
    /// cope with whatever a text editor or a download adds around the key.
    @Test func keyWithCRLFLineEndingsIsAccepted() throws {
        let pasted = try Fixture.testKeyPEM().replacingOccurrences(of: "\n", with: "\r\n")
        #expect(throws: Never.self) {
            try AppStoreConnectJWT.generate(issuerId: "i", keyId: "k", privateKeyPEM: pasted)
        }
    }

    /// A paste with a blank line or spaces before the BEGIN line is saved
    /// untrimmed by CredentialsView, then rejected here as `.invalidKey`.
    @Test func keyWithSurroundingWhitespaceIsAccepted() throws {
        let pasted = "\n  \(try Fixture.testKeyPEM())\n\n"
        withKnownIssue("Neither CredentialsView nor the signer trims the pasted key") {
            try AppStoreConnectJWT.generate(issuerId: "i", keyId: "k", privateKeyPEM: pasted)
        }
    }
}
