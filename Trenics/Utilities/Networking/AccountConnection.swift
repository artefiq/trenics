import CryptoKit
import Foundation

/// Signs App Store Connect tokens for one key, and hands out the same token
/// until it's close to expiring instead of signing a new one per request.
final class TokenCache {
    /// Apple tokens from `AppStoreConnectJWT` live 19 minutes. A cached one is
    /// replaced this long before it runs out, so a request that starts just
    /// before the cut-off doesn't reach Apple with an expired token.
    static let refreshMargin: TimeInterval = 60

    private let issuerId: String
    private let keyId: String
    private let privateKeyPEM: String
    private var cached: (token: String, expiresAt: Date)?

    /// How many tokens have been signed. Tests use it to check reuse.
    private(set) var signCount = 0

    init(issuerId: String, keyId: String, privateKeyPEM: String) {
        self.issuerId = issuerId
        self.keyId = keyId
        self.privateKeyPEM = privateKeyPEM
    }

    func token(now: Date = Date()) throws -> String {
        if let cached, now < cached.expiresAt.addingTimeInterval(-Self.refreshMargin) {
            return cached.token
        }
        let token = try AppStoreConnectJWT.generate(
            issuerId: issuerId, keyId: keyId, privateKeyPEM: privateKeyPEM, now: now
        )
        signCount += 1
        cached = (token, now.addingTimeInterval(AppStoreConnectJWT.lifetime))
        return token
    }

    /// Drops the cached token, so the next request signs a fresh one. Called
    /// when Apple rejects a token we thought was still good.
    func invalidate() {
        cached = nil
    }
}

/// What every client for the same credentials shares: one request limiter and
/// one token cache.
///
/// Screens build their own `AppStoreConnectClient`s, so the sharing lives
/// here rather than in the client. Connections are keyed by issuer, key ID
/// and a hash of the private key, so editing an account's key starts a new
/// connection and never reuses a token signed with the old one.
final class AccountConnection {
    /// At most this many requests in flight per account.
    static let maxConcurrentRequests = 4

    let limiter: RequestLimiter
    let tokens: TokenCache

    init(issuerId: String, keyId: String, privateKeyPEM: String, maxConcurrentRequests: Int = maxConcurrentRequests) {
        self.limiter = RequestLimiter(limit: maxConcurrentRequests)
        self.tokens = TokenCache(issuerId: issuerId, keyId: keyId, privateKeyPEM: privateKeyPEM)
    }

    private static var shared: [String: AccountConnection] = [:]

    static func shared(issuerId: String, keyId: String, privateKeyPEM: String) -> AccountConnection {
        let key = fingerprint(issuerId: issuerId, keyId: keyId, privateKeyPEM: privateKeyPEM)
        if let existing = shared[key] { return existing }
        let created = AccountConnection(issuerId: issuerId, keyId: keyId, privateKeyPEM: privateKeyPEM)
        shared[key] = created
        return created
    }

    private static func fingerprint(issuerId: String, keyId: String, privateKeyPEM: String) -> String {
        let digest = SHA256.hash(data: Data(privateKeyPEM.utf8))
        let keyHash = digest.map { String(format: "%02x", $0) }.joined()
        return "\(issuerId)|\(keyId)|\(keyHash)"
    }
}
