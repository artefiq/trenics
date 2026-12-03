import Foundation

/// An error as the app shows it: a plain sentence, plus the raw error for a
/// "Details" disclosure when the sentence hides something useful.
nonisolated struct UserFacingError: Hashable, Sendable, Identifiable {
    let message: String
    /// The underlying error's own text, such as `HTTP 401: {"errors":[…]}`.
    /// Nil when it would only repeat `message`.
    let details: String?

    var id: Self { self }

    init(message: String, details: String? = nil) {
        self.message = message
        self.details = details == message ? nil : details
    }

    init(_ error: Error) {
        self.init(message: Self.message(for: error), details: Self.details(for: error))
    }

    static let keyRejected = String(
        localized: "This key was rejected. Check the Issuer ID and Key ID, and that the key has Admin access."
    )
    static let rateLimited = String(localized: "Apple is limiting requests. Try again in a minute.")
    static let offline = String(localized: "You're offline.")
    static let badKey = String(localized: "That doesn't look like a .p8 key.")
    static let timedOut = String(localized: "App Store Connect took too long to answer. Try again.")
    static let serverError = String(localized: "App Store Connect is having trouble right now. Try again later.")
    static let generic = String(localized: "Something went wrong talking to App Store Connect. Try again.")

    static func message(for error: Error) -> String {
        switch error {
        case APIError.httpError(let status, _):
            switch status {
            case 401, 403: return keyRejected
            case 429: return rateLimited
            case 500..<600: return serverError
            default: return generic
            }
        case JWTError.invalidKey:
            return badKey
        case let urlError as URLError:
            switch urlError.code {
            case .notConnectedToInternet, .networkConnectionLost, .dataNotAllowed,
                 .internationalRoamingOff, .cannotFindHost, .cannotConnectToHost, .dnsLookupFailed:
                return offline
            case .timedOut:
                return timedOut
            default:
                return generic
            }
        case is APIError, is JWTError:
            return generic
        default:
            // The app's own errors (`AnalyticsError` and friends) are already
            // written for people.
            return error.localizedDescription
        }
    }

    /// True for failures that say nothing about the app's data: no network,
    /// a timeout, a rejected key or a busy Apple. Results that failed this way
    /// shouldn't be cached.
    static func isConnectionProblem(_ error: Error) -> Bool {
        switch error {
        case is URLError, is JWTError: return true
        case APIError.httpError(let status, _): return status == 401 || status == 403 || status == 429 || status >= 500
        default: return false
        }
    }

    private static func details(for error: Error) -> String? {
        switch error {
        case let urlError as URLError:
            return "\(urlError.localizedDescription) (URLError \(urlError.code.rawValue))"
        default:
            return error.localizedDescription
        }
    }
}

nonisolated extension Array where Element: Hashable {
    /// The elements in their original order, each kept once. Two reports
    /// failing for the same reason should show one banner, not two.
    func removingDuplicates() -> [Element] {
        var seen = Set<Element>()
        return filter { seen.insert($0).inserted }
    }
}
