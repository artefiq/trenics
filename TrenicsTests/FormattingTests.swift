import Foundation
import Testing
@testable import Trenics

@Suite struct FormattingTests {
    @Test(arguments: [
        (0.0, "0"),
        (2.5, "2.5"),
        (999.0, "999"),
        (1_000.0, "1.0K"),
        (1_500.0, "1.5K"),
        (1_000_000.0, "1.0M"),
        (2_500_000_000.0, "2.5B"),
        (-1_500.0, "-1.5K"),
        (-5.0, "-5"),
    ])
    func compactFormatted(_ value: Double, _ expected: String) {
        #expect(value.compactFormatted == expected)
    }

    /// Values just under a threshold round up inside the lower unit.
    @Test func compactFormattedJustBelowAMillion() {
        #expect(999_999.0.compactFormatted == "1.0M")
        #expect(999.6.compactFormatted == "1.0K")
        #expect(999_949.0.compactFormatted == "999.9K")
    }

    @Test(arguments: [(0.0, "0.0%"), (0.1234, "12.3%"), (1.0, "100.0%")])
    func percentFormatted(_ value: Double, _ expected: String) {
        #expect(value.percentFormatted == expected)
    }
}

@Suite struct ImageAssetTests {
    @Test func fillsInApplesTemplate() {
        let asset = ImageAsset(
            templateUrl: "https://is1-ssl.mzstatic.com/image/thumb/Purple/v4/ab/cd/icon.png/{w}x{h}{c}.{f}",
            width: 1024, height: 1024
        )
        #expect(asset.url(size: 120)?.absoluteString
                == "https://is1-ssl.mzstatic.com/image/thumb/Purple/v4/ab/cd/icon.png/120x120bb.png")
        #expect(asset.url(size: 60, format: "jpg")?.absoluteString.hasSuffix("/60x60bb.jpg") == true)
    }
}
