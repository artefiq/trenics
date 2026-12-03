import Foundation
import Testing
@testable import Trenics

@Suite struct MetricDeltaTests {
    @Test func changeWhenValueGoesUpOrDown() throws {
        let up = try #require(MetricDelta.between(current: 110, previous: 100))
        #expect(abs(up.change - 0.10) < 1e-9)
        let down = try #require(MetricDelta.between(current: 75, previous: 100))
        #expect(abs(down.change - -0.25) < 1e-9)
    }

    /// No previous value means there's nothing to compare, so no delta is
    /// shown rather than an infinite percentage.
    @Test func zeroPreviousGivesNil() {
        #expect(MetricDelta.between(current: 50, previous: 0) == nil)
        #expect(MetricDelta.between(current: 0, previous: 0) == nil)
    }

    @Test func lowerIsBetterFlipsIsPositive() throws {
        let rising = try #require(MetricDelta.between(current: 12, previous: 10))
        #expect(rising.isPositive)
        let risingCrashes = try #require(MetricDelta.between(current: 12, previous: 10, lowerIsBetter: true))
        #expect(!risingCrashes.isPositive)
        let fallingCrashes = try #require(MetricDelta.between(current: 8, previous: 10, lowerIsBetter: true))
        #expect(fallingCrashes.isPositive)
    }

    @Test func noChangeCountsAsPositiveEitherWay() {
        #expect(MetricDelta(change: 0, lowerIsBetter: false).isPositive)
        #expect(MetricDelta(change: 0, lowerIsBetter: true).isPositive)
    }

    @Test(arguments: [
        (0.1, "+10.0%"),
        (-0.25, "\u{2212}25.0%"),
        (0.0, "+0.0%"),
        (0.12345, "+12.3%"),
        (1.5, "+150.0%"),
    ])
    func formatted(_ change: Double, _ expected: String) {
        #expect(MetricDelta(change: change, lowerIsBetter: false).formatted == expected)
    }
}

@Suite struct BreakdownItemTests {
    @Test func shareOfZeroIsZero() {
        let share = BreakdownItem(label: "US", value: 5).share(of: 0)
        #expect(share == 0)
        #expect(share.isFinite)
    }

    @Test func shareOfTotal() {
        #expect(BreakdownItem(label: "US", value: 25).share(of: 100) == 0.25)
    }
}
