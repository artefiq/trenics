import Foundation
import CryptoKit

enum JWTError: Error, LocalizedError {
    case invalidKey
    case signingFailed

    var errorDescription: String? {
        switch self {
        case .invalidKey: return String(localized: "That doesn't look like a .p8 key.")
        case .signingFailed: return String(localized: "Failed to sign the JWT.")
        }
    }
}

/// Builds a short-lived ES256 JSON Web Token as required by the App Store Connect API.
/// See: https://developer.apple.com/documentation/appstoreconnectapi/generating-tokens-for-api-requests
enum AppStoreConnectJWT {
    /// Apple caps tokens at 20 minutes; a minute short of that leaves room
    /// for clock drift between the phone and Apple.
    static let lifetime: TimeInterval = 19 * 60

    static func generate(issuerId: String, keyId: String, privateKeyPEM: String, now date: Date = Date()) throws -> String {
        let header: [String: Any] = ["alg": "ES256", "kid": keyId, "typ": "JWT"]
        let now = Int(date.timeIntervalSince1970)
        let payload: [String: Any] = [
            "iss": issuerId,
            "iat": now,
            "exp": now + Int(lifetime),
            "aud": "appstoreconnect-v1"
        ]

        let headerData = try JSONSerialization.data(withJSONObject: header, options: [.sortedKeys])
        let payloadData = try JSONSerialization.data(withJSONObject: payload, options: [.sortedKeys])

        let signingInput = "\(base64URLEncode(headerData)).\(base64URLEncode(payloadData))"

        let pem = privateKeyPEM.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let privateKey = try? P256.Signing.PrivateKey(pemRepresentation: pem) else {
            throw JWTError.invalidKey
        }
        guard let signingData = signingInput.data(using: .utf8) else {
            throw JWTError.signingFailed
        }

        let signature = try privateKey.signature(for: signingData)
        return "\(signingInput).\(base64URLEncode(signature.rawRepresentation))"
    }

    private static func base64URLEncode(_ data: Data) -> String {
        data.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}
