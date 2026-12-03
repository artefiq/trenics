import Foundation

enum APIError: Error, LocalizedError {
    case invalidURL
    case httpError(Int, String)
    case decodingError(Error)
    case noData

    var errorDescription: String? {
        switch self {
        case .invalidURL: return "Invalid URL."
        case .httpError(let code, let message): return "HTTP \(code): \(message)"
        case .decodingError(let err): return "Failed to decode response: \(err.localizedDescription)"
        case .noData: return "No data returned."
        }
    }
}

/// Everything the app asks of App Store Connect. The live implementation is
/// `AppStoreConnectClient`; a canned implementation (demo mode, tests) can
/// stand in for it.
protocol AppStoreConnectAPI: AnyObject {
    // Apps
    func fetchAllApps(maxPages: Int) async throws -> [AppResource]
    func fetchAppIcon(appId: String) async throws -> ImageAsset?

    // Ratings & reviews
    func fetchAllReviews(appId: String, maxPages: Int) async throws -> [CustomerReview]
    func fetchReviewResponse(reviewId: String) async throws -> CustomerReviewResponse?

    // Analytics reports
    func findOrCreateOngoingRequest(appId: String) async throws -> String
    func fetchReports(requestId: String) async throws -> [AnalyticsReportResource]
    func fetchInstances(reportId: String, granularity: ReportGranularity, limit: Int) async throws -> [AnalyticsReportInstanceResource]
    func fetchSegments(instanceId: String) async throws -> [AnalyticsReportSegmentResource]
    func downloadSegment(url: String) async throws -> Data
}

extension AppStoreConnectAPI {
    func fetchAllApps() async throws -> [AppResource] {
        try await fetchAllApps(maxPages: 10)
    }

    func fetchAllReviews(appId: String) async throws -> [CustomerReview] {
        try await fetchAllReviews(appId: appId, maxPages: 10)
    }
}

final class AppStoreConnectClient: AppStoreConnectAPI {
    private let issuerId: String
    private let keyId: String
    private let privateKeyPEM: String
    private let baseURL = "https://api.appstoreconnect.apple.com/v1"

    init(issuerId: String, keyId: String, privateKeyPEM: String) {
        self.issuerId = issuerId
        self.keyId = keyId
        self.privateKeyPEM = privateKeyPEM
    }

    convenience init(account: APIAccount) {
        self.init(issuerId: account.issuerId, keyId: account.keyId, privateKeyPEM: account.privateKeyPEM)
    }

    // MARK: Apps

    func fetchAllApps(maxPages: Int) async throws -> [AppResource] {
        try await fetchAllPages(from: "\(baseURL)/apps?limit=200&sort=name", maxPages: maxPages)
    }

    /// The newest build's icon asset, or nil when the app has no build with
    /// artwork — which is normal for an app that has never been uploaded.
    func fetchAppIcon(appId: String) async throws -> ImageAsset? {
        let data = try await request(
            "\(baseURL)/builds?filter[app]=\(appId)&limit=1&sort=-uploadedDate&fields[builds]=iconAssetToken,version,uploadedDate"
        )
        let decoded = try decode(JSONAPIResponse<BuildResource>.self, from: data)
        return decoded.data.first?.attributes?.iconAssetToken
    }

    // MARK: Ratings & Reviews

    func fetchAllReviews(appId: String, maxPages: Int) async throws -> [CustomerReview] {
        try await fetchAllPages(
            from: "\(baseURL)/apps/\(appId)/customerReviews?limit=200&sort=-createdDate",
            maxPages: maxPages
        )
    }

    /// The developer's reply to a review, or nil when there isn't one. Apple
    /// answers 404 (or an empty `data`) for unanswered reviews.
    func fetchReviewResponse(reviewId: String) async throws -> CustomerReviewResponse? {
        let data: Data
        do {
            data = try await request("\(baseURL)/customerReviews/\(reviewId)/response")
        } catch APIError.httpError(404, _) {
            return nil
        }
        return try decode(JSONAPISingleResponse<CustomerReviewResponse?>.self, from: data).data
    }

    // MARK: App Analytics
    // Flow per Apple's docs: create/reuse an ONGOING analyticsReportRequest for the app,
    // list the reports it makes available, list instances (dated report runs) for a report,
    // then list & download the (gzip, tab-separated) segments for the latest instance.

    func findOrCreateOngoingRequest(appId: String) async throws -> String {
        let listData = try await request("\(baseURL)/apps/\(appId)/analyticsReportRequests")
        let existing = try decode(JSONAPIResponse<AnalyticsReportRequestResource>.self, from: listData)
        if let ongoing = existing.data.first(where: { $0.attributes?.accessType == "ONGOING" }) {
            return ongoing.id
        }

        let body: [String: Any] = [
            "data": [
                "type": "analyticsReportRequests",
                "attributes": ["accessType": "ONGOING"],
                "relationships": [
                    "app": ["data": ["type": "apps", "id": appId]]
                ]
            ]
        ]
        let bodyData = try JSONSerialization.data(withJSONObject: body)
        let created = try await request("\(baseURL)/analyticsReportRequests", method: "POST", body: bodyData)
        let decoded = try decode(JSONAPISingleResponse<AnalyticsReportRequestResource>.self, from: created)
        return decoded.data.id
    }

    func fetchReports(requestId: String) async throws -> [AnalyticsReportResource] {
        let data = try await request("\(baseURL)/analyticsReportRequests/\(requestId)/reports?limit=200")
        return try decode(JSONAPIResponse<AnalyticsReportResource>.self, from: data).data
    }

    func fetchInstances(
        reportId: String,
        granularity: ReportGranularity,
        limit: Int
    ) async throws -> [AnalyticsReportInstanceResource] {
        let data = try await request(
            "\(baseURL)/analyticsReports/\(reportId)/instances?filter[granularity]=\(granularity.rawValue)&limit=\(limit)"
        )
        return try decode(JSONAPIResponse<AnalyticsReportInstanceResource>.self, from: data).data
    }

    func fetchSegments(instanceId: String) async throws -> [AnalyticsReportSegmentResource] {
        let data = try await request("\(baseURL)/analyticsReportInstances/\(instanceId)/segments")
        return try decode(JSONAPIResponse<AnalyticsReportSegmentResource>.self, from: data).data
    }

    func downloadSegment(url: String) async throws -> Data {
        // Segment URLs are pre-signed; no Authorization header needed or wanted here.
        try await request(url, authorized: false)
    }

    // MARK: Plumbing

    private func makeToken() throws -> String {
        try AppStoreConnectJWT.generate(issuerId: issuerId, keyId: keyId, privateKeyPEM: privateKeyPEM)
    }

    /// Follows `links.next` until it runs out or `maxPages` is reached.
    private func fetchAllPages<T: Codable>(from first: String, maxPages: Int) async throws -> [T] {
        var results: [T] = []
        var urlString: String? = first
        var page = 0
        while let current = urlString, page < maxPages {
            let data = try await request(current)
            let decoded = try decode(JSONAPIResponse<T>.self, from: data)
            results.append(contentsOf: decoded.data)
            urlString = decoded.links?.next
            page += 1
        }
        return results
    }

    private func request(
        _ urlString: String,
        method: String = "GET",
        body: Data? = nil,
        authorized: Bool = true
    ) async throws -> Data {
        guard let url = URL(string: urlString) else { throw APIError.invalidURL }
        var req = URLRequest(url: url)
        req.httpMethod = method
        if authorized {
            req.setValue("Bearer \(try makeToken())", forHTTPHeaderField: "Authorization")
        }
        if let body {
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            req.httpBody = body
        }
        let (data, response) = try await URLSession.shared.data(for: req)
        guard let http = response as? HTTPURLResponse else { throw APIError.noData }
        guard (200..<300).contains(http.statusCode) else {
            let message = String(data: data, encoding: .utf8) ?? "Unknown error"
            throw APIError.httpError(http.statusCode, message)
        }
        return data
    }

    private func decode<T: Decodable>(_ type: T.Type, from data: Data) throws -> T {
        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            throw APIError.decodingError(error)
        }
    }
}
