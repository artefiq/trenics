import Foundation

/// Stands in for App Store Connect in demo mode. It answers every call with
/// the demo story's data, in the same shapes Apple uses (JSON:API resources,
/// gzipped TSV reports), so the dashboard, pages, cache and AI insights all run
/// exactly as they do for a real account.
///
/// Read-only: nothing is sent anywhere.
final class DemoClient: AppStoreConnectAPI {
    private let story: DemoStory

    init(story: DemoStory = DemoStory()) {
        self.story = story
    }

    // MARK: Apps

    func fetchAllApps(maxPages: Int) async throws -> [AppResource] {
        DemoStory.apps.map {
            AppResource(id: $0.id, attributes: AppAttributes(name: $0.name, bundleId: $0.bundleId, sku: nil))
        }
    }

    /// The demo apps have no artwork, so cards show their placeholder glyph.
    func fetchAppIcon(appId: String) async throws -> ImageAsset? { nil }

    // MARK: Reviews

    func fetchAllReviews(appId: String, maxPages: Int) async throws -> [CustomerReview] {
        (DemoStory.reviews[appId] ?? []).enumerated().map { index, review in
            CustomerReview(
                id: Self.reviewId(appId: appId, index: index),
                attributes: ReviewAttributes(
                    rating: review.rating,
                    title: review.title,
                    body: review.body,
                    reviewerNickname: nil,
                    createdDate: story.dayString(review.daysAgo) + "T09:00:00Z",
                    territory: review.territory
                )
            )
        }
    }

    func fetchReviewResponse(reviewId: String) async throws -> CustomerReviewResponse? {
        let parts = reviewId.split(separator: "-")
        guard parts.count == 3, let index = Int(parts[2]),
              let reviews = DemoStory.reviews[String(parts[1])], reviews.indices.contains(index),
              let body = reviews[index].response else { return nil }
        return CustomerReviewResponse(
            id: "\(reviewId)-response",
            attributes: ReviewResponseAttributes(responseBody: body, lastModifiedDate: nil, state: "PUBLISHED")
        )
    }

    private static func reviewId(appId: String, index: Int) -> String {
        "review-\(appId)-\(index)"
    }

    // MARK: Analytics reports

    private static let reportNames: [ReportMetric: String] = [
        .discovery: "App Store Discovery and Engagement Detailed",
        .downloads: "App Downloads Detailed",
        .installsAndDeletions: "App Store Installation and Deletion Detailed",
        .sessions: "App Sessions Detailed",
        .retention: "App Retention Detailed",
        .crashes: "App Crashes Expanded"
    ]

    func findOrCreateOngoingRequest(appId: String) async throws -> String {
        appId
    }

    /// Report ids are "<app id>.<metric>", so later calls know what to serve.
    func fetchReports(requestId: String) async throws -> [AnalyticsReportResource] {
        ReportMetric.allCases.map { metric in
            AnalyticsReportResource(
                id: "\(requestId).\(metric.rawValue)",
                attributes: AnalyticsReportAttributes(
                    name: Self.reportNames[metric] ?? metric.displayName,
                    category: metric.category ?? ""
                )
            )
        }
    }

    /// One instance covering the whole story, whatever the granularity.
    func fetchInstances(reportId: String, granularity: ReportGranularity, limit: Int) async throws -> [AnalyticsReportInstanceResource] {
        [AnalyticsReportInstanceResource(
            id: reportId,
            attributes: AnalyticsReportInstanceAttributes(
                granularity: granularity.rawValue,
                processingDate: story.dayString(1)
            )
        )]
    }

    func fetchSegments(instanceId: String) async throws -> [AnalyticsReportSegmentResource] {
        [AnalyticsReportSegmentResource(
            id: instanceId,
            attributes: AnalyticsReportSegmentAttributes(url: "demo://\(instanceId)", sizeInBytes: nil, checksum: nil)
        )]
    }

    func downloadSegment(url: String) async throws -> Data {
        let parts = url.replacingOccurrences(of: "demo://", with: "").split(separator: ".")
        guard parts.count == 2,
              let app = DemoStory.app(id: String(parts[0])),
              let metric = ReportMetric(rawValue: String(parts[1])) else {
            throw APIError.noData
        }
        return Gzip.compress(Data(story.report(metric, for: app).utf8))
    }
}
