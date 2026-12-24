import SwiftUI

struct StarRatingView: View {
    let rating: Int
    /// Follows Dynamic Type, so the stars keep pace with the text beside them.
    @ScaledMetric private var size: CGFloat

    init(rating: Int, size: CGFloat = 12) {
        self.rating = rating
        _size = ScaledMetric(wrappedValue: size, relativeTo: .caption)
    }

    var body: some View {
        HStack(spacing: 1) {
            ForEach(1...5, id: \.self) { star in
                Image(systemName: star <= rating ? "star.fill" : "star")
                    .font(.system(size: size))
            }
        }
        .foregroundStyle(.starRating)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(rating) out of 5 stars")
    }
}

struct RatingHistogramView: View {
    let buckets: [RatingBucket]
    @ScaledMetric(relativeTo: .caption) private var starColumn: CGFloat = 10
    @ScaledMetric(relativeTo: .caption) private var starSize: CGFloat = 9
    @ScaledMetric(relativeTo: .caption) private var countColumn: CGFloat = 30

    private var total: Int { max(buckets.reduce(0) { $0 + $1.count }, 1) }

    var body: some View {
        VStack(spacing: 6) {
            ForEach(buckets) { bucket in
                HStack(spacing: 8) {
                    Text("\(bucket.stars)")
                        .font(.caption.monospacedDigit())
                        .frame(width: starColumn)
                    Image(systemName: "star.fill")
                        .font(.system(size: starSize))
                        .foregroundStyle(.starRating)
                    ProgressView(value: Double(bucket.count) / Double(total))
                        .tint(Color("primaryPurple"))
                    Text("\(bucket.count)")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.textSecondary)
                        .frame(width: countColumn, alignment: .trailing)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(CountText.stars(bucket.stars))
                .accessibilityValue(CountText.reviews(bucket.count))
            }
        }
    }
}

struct SentimentDonutView: View {
    let counts: [ReviewSentiment: Int]
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var total: Double {
        Double(counts.values.reduce(0, +))
    }

    var body: some View {
        // The legend goes under the ring at the accessibility sizes, where it
        // has no room beside it.
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 16))
            : AnyLayout(HStackLayout(spacing: 20))
        layout {
            ZStack {
                ForEach(Array(segments.enumerated()), id: \.offset) { _, segment in
                    Circle()
                        .inset(by: 8)
                        .trim(from: segment.start, to: segment.end)
                        .stroke(segment.color, style: StrokeStyle(lineWidth: 16, lineCap: .butt))
                        .rotationEffect(.degrees(-90))
                }
                VStack(spacing: 0) {
                    Text("\(Int(total))")
                        .font(.headline)
                    Text(Int(total) == 1 ? "review" : "reviews")
                        .font(.caption2)
                        .foregroundStyle(.textSecondary)
                }
                // Has to fit inside the ring.
                .dynamicTypeSize(...DynamicTypeSize.xxLarge)
            }
            .frame(width: 112, height: 112)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(CountText.reviews(Int(total)))

            VStack(alignment: .leading, spacing: 6) {
                ForEach(ReviewSentiment.allCases, id: \.self) { sentiment in
                    HStack(spacing: 6) {
                        SentimentMarker(sentiment: sentiment)
                        Text(sentiment.displayName)
                            .font(.caption)
                        Spacer()
                        Text("\(counts[sentiment] ?? 0)")
                            .font(.caption.bold().monospacedDigit())
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text(sentiment.displayName))
                    .accessibilityValue(CountText.reviews(counts[sentiment] ?? 0))
                }
            }
        }
    }

    private var segments: [(start: Double, end: Double, color: Color)] {
        guard total > 0 else { return [] }
        // A small gap, so neighbouring parts are told apart by more than colour.
        let gap = counts.values.filter { $0 > 0 }.count > 1 ? 0.008 : 0
        var cursor = 0.0
        return ReviewSentiment.allCases.compactMap { sentiment in
            let share = Double(counts[sentiment] ?? 0) / total
            guard share > 0 else { return nil }
            let segment = (start: cursor + gap / 2, end: cursor + max(share - gap / 2, gap), color: Self.color(for: sentiment))
            cursor += share
            return segment
        }
    }

    /// The darker partner of `color(for:)`, for words written in that colour.
    static func textColor(for sentiment: ReviewSentiment) -> Color {
        switch sentiment {
        case .positive: return .positiveText
        case .neutral: return .textSecondary
        case .negative: return .negativeText
        }
    }

    static func color(for sentiment: ReviewSentiment) -> Color {
        switch sentiment {
        case .positive: return .sentimentPositive
        case .neutral: return .sentimentNeutral
        case .negative: return .sentimentNegative
        }
    }
}

/// A small mark for a sentiment. Each has its own shape as well as its own
/// colour, so they can be told apart without seeing the colour.
struct SentimentMarker: View {
    let sentiment: ReviewSentiment
    @ScaledMetric(relativeTo: .caption) private var size: CGFloat = 8

    var body: some View {
        Image(systemName: symbol)
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
            .foregroundStyle(SentimentDonutView.color(for: sentiment))
            .accessibilityHidden(true)
    }

    private var symbol: String {
        switch sentiment {
        case .positive: "arrowtriangle.up.fill"
        case .neutral: "circle.fill"
        case .negative: "arrowtriangle.down.fill"
        }
    }
}
