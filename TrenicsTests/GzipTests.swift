import Foundation
import Testing
@testable import Trenics

@Suite struct GzipTests {
    @Test func decompressesToTheMatchingTSV() throws {
        let decompressed = try Gzip.decompress(Fixture.data("discovery_segment.tsv.gz"))
        #expect(decompressed == (try Fixture.data("discovery_segment.tsv")))
    }

    @Test func missingMagicBytesThrowsInvalidHeader() throws {
        let plain = try Fixture.data("discovery_segment.tsv")
        #expect(throws: GzipError.invalidHeader) { try Gzip.decompress(plain) }
    }

    @Test func emptyDataThrows() {
        #expect(throws: GzipError.invalidHeader) { try Gzip.decompress(Data()) }
    }

    @Test func truncatedInputThrowsWithoutCrashing() throws {
        let full = try Fixture.data("discovery_segment.tsv.gz")
        let truncated = full.prefix(full.count / 2)
        #expect(throws: GzipError.self) { try Gzip.decompress(truncated) }
    }
}
