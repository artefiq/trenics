import Foundation
import Testing
@testable import Trenics

@Suite struct ReportParserTests {
    private func parse(_ text: String) -> ReportTable {
        ReportParser.parseTSV(Data(text.utf8))
    }

    @Test func readsHeaderAndRows() throws {
        let table = ReportParser.parseTSV(try Fixture.data("discovery_segment.tsv"))
        #expect(table.headers.first == "Date")
        #expect(table.headers.count == 10)
        #expect(table.rows.count == 6)
        #expect(table.rows.allSatisfy { $0.count == table.headers.count })
    }

    @Test func trimsWhitespaceAroundFields() {
        let table = parse(" Date \t Counts \n 2026-11-01 \t 5 \n")
        #expect(table.headers == ["Date", "Counts"])
        #expect(table.rows == [["2026-11-01", "5"]])
    }

    /// Apple's TSVs don't quote fields, so quotes are kept as part of the value.
    /// Pinned so a change here is deliberate.
    @Test func keepsQuotesAsPartOfTheValue() {
        let table = parse("Name\tCounts\n\"Habit Garden\"\t5\n")
        #expect(table.rows == [["\"Habit Garden\"", "5"]])
    }

    @Test func trailingNewlineAddsNoEmptyRow() {
        let table = parse("Date\tCounts\n2026-11-01\t5\n\n")
        #expect(table.rows == [["2026-11-01", "5"]])
    }

    /// In Swift "\r\n" is one Character, so `split(separator: "\n")` never
    /// splits a CRLF file and the whole report collapses into the header row.
    @Test func crlfLineEndingsSplitIntoRows() {
        let table = parse("Date\tCounts\r\n2026-11-01\t5\r\n2026-11-02\t6\r\n")
        withKnownIssue("parseTSV doesn't split CRLF line endings") {
            #expect(table.headers == ["Date", "Counts"])
            #expect(table.rows == [["2026-11-01", "5"], ["2026-11-02", "6"]])
        }
    }

    @Test func emptyFileGivesEmptyTable() {
        let table = parse("")
        #expect(table.isEmpty)
        #expect(table == .empty)
    }

    @Test func headerOnlyFileIsEmpty() {
        let table = parse("Date\tCounts\n")
        #expect(table.headers == ["Date", "Counts"])
        #expect(table.isEmpty)
    }

    @Test func mergeConcatenatesRowsOfSameHeaders() {
        let a = ReportTable(headers: ["Date", "Counts"], rows: [["d1", "1"]])
        let b = ReportTable(headers: ["Date", "Counts"], rows: [["d2", "2"], ["d3", "3"]])
        let merged = ReportParser.merge([a, b])
        #expect(merged.headers == ["Date", "Counts"])
        #expect(merged.rows == [["d1", "1"], ["d2", "2"], ["d3", "3"]])
    }

    /// Current behaviour: the first non-empty header row wins and every row is
    /// kept, even when the columns don't line up. Needs a decision (reject,
    /// or drop mismatched tables) before it's changed.
    @Test func mergeWithDifferentHeadersKeepsTheFirstHeaders() {
        let a = ReportTable(headers: ["Date", "Counts"], rows: [["d1", "1"]])
        let b = ReportTable(headers: ["Counts", "Date", "Territory"], rows: [["2", "d2", "US"]])
        let merged = ReportParser.merge([a, b])
        #expect(merged.headers == ["Date", "Counts"])
        #expect(merged.rows == [["d1", "1"], ["2", "d2", "US"]])
    }

    @Test func mergeSkipsTablesWithoutHeaders() {
        let a = ReportTable.empty
        let b = ReportTable(headers: ["Date"], rows: [["d1"]])
        #expect(ReportParser.merge([a, b]).headers == ["Date"])
    }

    @Test func mergeOfNothingIsEmpty() {
        #expect(ReportParser.merge([]) == .empty)
    }
}
