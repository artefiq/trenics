import Foundation
import Testing
@testable import Trenics

@Suite struct ASCDateTests {
    @Test func parsesPlainDatesAsUTCMidnight() {
        #expect(ASCDate.parse("2026-11-20") == Fixture.utc(2026, 11, 20))
        #expect(ASCDate.parse(" 2026-01-05 ") == Fixture.utc(2026, 1, 5))
    }

    @Test func parsesTimestampsWithFractionalSeconds() throws {
        let parsed = ASCDate.parseTimestamp("2026-11-19T22:40:10.123-08:00")
        let expected = Fixture.utc(2026, 11, 20, 6, 40, 10).addingTimeInterval(0.123)
        #expect(abs(try #require(parsed).timeIntervalSince(expected)) < 0.001)
    }

    @Test func timestampsWithoutFractionalSecondsStillParse() {
        #expect(ASCDate.parseTimestamp("2026-11-20T09:15:00-08:00") != nil)
        #expect(ASCDate.parseTimestamp("2026-11-18T10:00:00Z") != nil)
    }

    /// Apple sends review dates without fractional seconds, e.g.
    /// `2026-11-20T09:15:00-08:00`. The formatter only accepts fractional
    /// seconds, so these fall back to the date-only parser: the time and the
    /// offset are dropped, and a review written late in the evening west of
    /// UTC, or early morning east of it, lands on the wrong day.
    @Test func timestampsWithoutFractionalSecondsKeepTheirTime() {
        withKnownIssue("parseTimestamp drops time and offset without fractional seconds") {
            #expect(ASCDate.parseTimestamp("2026-11-20T09:15:00-08:00") == Fixture.utc(2026, 11, 20, 17, 15))
            #expect(ASCDate.parseTimestamp("2026-11-15T03:30:00+07:00") == Fixture.utc(2026, 11, 14, 20, 30))
        }
    }

    @Test(arguments: ["", "hello", "2026-11", "abcd-ef-gh", "2026-xx-01"])
    func malformedInputReturnsNil(_ raw: String) {
        #expect(ASCDate.parse(raw) == nil)
        #expect(ASCDate.parseTimestamp(raw) == nil)
    }

    @Test func resultDoesNotDependOnTheDeviceTimeZone() {
        // The parser uses its own UTC calendar, so the instant is the same
        // whatever TimeZone.current is.
        let parsed = ASCDate.parse("2026-03-29")
        #expect(parsed?.timeIntervalSince1970 == 1_774_742_400)
    }
}
