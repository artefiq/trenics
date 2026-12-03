import Foundation

// MARK: - Customer reviews (GET /v1/apps/{appId}/customerReviews,
// GET /v1/appStoreVersions/{versionId}/customerReviews)

struct CustomerReviewResource: Identifiable, Hashable, Codable {
    let id: String
    let attributes: Attributes

    struct Attributes: Hashable, Codable {
        let rating: Int
        let title: String?
        let body: String
        let reviewerNickname: String?
        let createdDate: Date
        let territory: String?
    }
}

// MARK: - Developer response (GET /v1/customerReviews/{reviewId}/response)

struct CustomerReviewResponseResource: Identifiable, Hashable, Codable {
    let id: String
    let attributes: Attributes

    struct Attributes: Hashable, Codable {
        let responseBody: String
        let lastModifiedDate: Date
        let state: String
    }
}
