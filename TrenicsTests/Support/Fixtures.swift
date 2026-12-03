import Foundation
import Testing

/// Loads files from `TrenicsTests/Fixtures`. Xcode copies them into the test
/// bundle, flattened or under `Fixtures/` depending on how the folder is synced,
/// so both places are checked.
enum Fixture {
    private final class BundleToken {}
    static let bundle = Bundle(for: BundleToken.self)

    static func url(_ name: String) throws -> URL {
        let ext = (name as NSString).pathExtension
        let base = (name as NSString).deletingPathExtension
        let found = bundle.url(forResource: base, withExtension: ext, subdirectory: "Fixtures")
            ?? bundle.url(forResource: base, withExtension: ext)
        return try #require(found, "Missing fixture \(name)")
    }

    static func data(_ name: String) throws -> Data {
        try Data(contentsOf: url(name))
    }

    static func string(_ name: String) throws -> String {
        try #require(String(data: data(name), encoding: .utf8))
    }

    /// The throwaway test key, without the comment line at the top of the file.
    static func testKeyPEM() throws -> String {
        try string("test_key.p8")
            .split(separator: "\n")
            .filter { !$0.hasPrefix("#") }
            .joined(separator: "\n")
    }

    /// A fixed instant, so nothing depends on when the tests run.
    /// 2026-11-30 12:00:00 UTC.
    static let now = utc(2026, 11, 30, 12)

    static func utc(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 0, _ minute: Int = 0, _ second: Int = 0) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar.date(from: DateComponents(
            year: year, month: month, day: day, hour: hour, minute: minute, second: second
        ))!
    }
}
