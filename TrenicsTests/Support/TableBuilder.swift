import Foundation
@testable import Trenics

/// Builds a `ReportTable` from inline TSV lines, for reports with no fixture file.
func tsvTable(_ lines: String...) -> ReportTable {
    ReportParser.parseTSV(Data(lines.joined(separator: "\n").utf8))
}

func fixtureTable(_ name: String) throws -> ReportTable {
    ReportParser.parseTSV(try Fixture.data(name))
}

/// Day `day` of November 2026, UTC midnight, matching how `ASCDate.parse` reads report dates.
func november(_ day: Int) -> Date {
    Fixture.utc(2026, 11, day)
}
