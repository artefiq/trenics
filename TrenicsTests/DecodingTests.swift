import Foundation
import Testing
@testable import Trenics

@Suite struct DecodingTests {
    private func decode<T: Decodable>(_ type: T.Type, _ fixture: String) throws -> T {
        try JSONDecoder().decode(T.self, from: Fixture.data(fixture))
    }

    @Test func apps() throws {
        let page1 = try decode(JSONAPIResponse<AppResource>.self, "apps.json")
        #expect(page1.data.map(\.attributes.name) == ["Habit Garden", "Lumen Photo"])
        #expect(page1.links?.next != nil)

        // The last page has no `next` link, and the app has no SKU.
        let page2 = try decode(JSONAPIResponse<AppResource>.self, "apps_page2.json")
        #expect(page2.links?.next == nil)
        #expect(page2.data.first?.attributes.sku == nil)
    }

    @Test func customerReviews() throws {
        let reviews = try decode(JSONAPIResponse<CustomerReview>.self, "customerReviews.json").data
        #expect(reviews.count == 5)
        #expect(reviews.map(\.attributes.rating) == [5, 1, 2, 3, 4])
        // Missing title and nickname don't fail decoding.
        #expect(reviews[4].attributes.title == nil)
        #expect(reviews[4].attributes.reviewerNickname == nil)
        #expect(reviews[3].attributes.body == "")
    }

    @Test func reviewResponse() throws {
        let response = try decode(JSONAPISingleResponse<CustomerReviewResponse?>.self, "reviewResponse.json")
        #expect(response.data?.attributes.responseBody == "Thanks! A fix for sync is in 2.1.")
        #expect(response.data?.attributes.state == "PUBLISHED")
    }

    @Test func emptyReviewResponseMeansNoReply() throws {
        let response = try decode(JSONAPISingleResponse<CustomerReviewResponse?>.self, "reviewResponse_empty.json")
        #expect(response.data == nil)
    }

    @Test func analyticsReportRequests() throws {
        let ongoing = try decode(JSONAPIResponse<AnalyticsReportRequestResource>.self, "analyticsReportRequests_ongoing.json")
        #expect(ongoing.data.first { $0.attributes?.accessType == "ONGOING" }?.id == "req-ongoing")

        let empty = try decode(JSONAPIResponse<AnalyticsReportRequestResource>.self, "analyticsReportRequests_empty.json")
        #expect(empty.data.isEmpty)
    }

    @Test func reports() throws {
        let reports = try decode(JSONAPIResponse<AnalyticsReportResource>.self, "reports.json").data
        #expect(reports.count == 8)
        #expect(Set(reports.map(\.attributes.category)) == ["APP_STORE_ENGAGEMENT", "COMMERCE", "APP_USAGE", "PERFORMANCE"])
    }

    @Test func instancesAndSegments() throws {
        let instances = try decode(JSONAPIResponse<AnalyticsReportInstanceResource>.self, "instances.json").data
        #expect(instances.map(\.attributes.processingDate) == ["2026-11-30", "2026-11-29"])

        let segments = try decode(JSONAPIResponse<AnalyticsReportSegmentResource>.self, "segments.json").data
        #expect(segments.first?.attributes.url.hasPrefix("https://") == true)
        #expect(segments.first?.attributes.sizeInBytes == 512)
    }

    @Test func buildIcon() throws {
        let builds = try decode(JSONAPIResponse<BuildResource>.self, "builds.json").data
        #expect(builds.first?.attributes?.iconAssetToken?.width == 1024)
    }
}
