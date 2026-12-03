import Foundation
import Testing
@testable import Trenics

@Suite struct RetentionPageModelTests {
    private let sessions = tsvTable(
        "Date\tSessions\tUnique Devices",
        "2026-11-28\t100\t40",
        "2026-11-29\t120\t50"
    )

    private let installsAndDeletions = tsvTable(
        "Date\tEvent\tApp Version\tCounts",
        "2026-11-28\tInstall\t2.0\t50",
        "2026-11-28\tDelete\t2.0\t5",
        "2026-11-29\tReinstall\t2.0\t10",
        "2026-11-29\tDelete\t2.1\t15"
    )

    private func metrics() throws -> RetentionMetrics {
        RetentionMetrics.make(
            retention: try fixtureTable("retention_segment.tsv"),
            sessions: sessions,
            installsAndDeletions: installsAndDeletions,
            crashes: try fixtureTable("crashes_segment.tsv"),
            range: .week,
            now: Fixture.now
        )
    }

    @Test func retentionCurve() throws {
        let metrics = try metrics()
        #expect(metrics.curve.map(\.day) == [1, 7, 14, 28])
        #expect(abs(try #require(metrics.day1) - 0.40) < 0.0001)
        #expect(abs(try #require(metrics.day7) - 0.19) < 0.0001)
        #expect(abs(try #require(metrics.day28) - 0.09) < 0.0001)
    }

    @Test func sessionTotals() throws {
        let metrics = try metrics()
        #expect(metrics.sessions == 220)
        #expect(metrics.activeDevices == 90)
        #expect(metrics.sessionSeries.map(\.date) == [november(28), november(29)])
    }

    @Test func churn() throws {
        let metrics = try metrics()
        #expect(metrics.installs == 60)
        #expect(metrics.deletions == 20)
        #expect(abs(metrics.deletionRate - 20.0 / 60) < 0.0001)
        #expect(metrics.deletionSeries.map(\.value) == [5, 15])
        #expect(metrics.deletionsByVersion.map(\.label) == ["2.1", "2.0"])
    }

    @Test func crashSeries() throws {
        let metrics = try metrics()
        #expect(metrics.crashes == 11)
        #expect(metrics.crashSeries.map(\.date) == [november(28), november(29)])
        #expect(metrics.crashSeries.map(\.value) == [3, 8])
        #expect(metrics.crashesByVersion.map(\.label) == ["2.0", "2.1"])
        #expect(abs(metrics.crashRate - 11.0 / 220) < 0.0001)
    }

    @Test func fewerDeletionsCountAsAnImprovement() throws {
        let lifecycle = tsvTable(
            "Date\tEvent\tCounts",
            "2026-11-20\tDelete\t20",
            "2026-11-28\tDelete\t10"
        )
        let metrics = RetentionMetrics.make(
            retention: nil, sessions: nil, installsAndDeletions: lifecycle, crashes: nil,
            range: .week, now: Fixture.now
        )
        let delta = try #require(metrics.deletionsDelta)
        #expect(delta.change == -0.5)
        #expect(delta.isPositive)
    }

    @Test(arguments: [nil, ReportTable.empty])
    func emptyTablesShowTheEmptyState(table: ReportTable?) {
        let metrics = RetentionMetrics.make(
            retention: table, sessions: table, installsAndDeletions: table, crashes: table,
            range: .month, now: Fixture.now
        )
        #expect(!metrics.hasData)
        #expect(metrics.day1 == nil)
        #expect(metrics.deletionRate == 0)
        #expect(metrics.crashRate == 0)
    }

    @Test func factSheetPutsTheNumbersSideBySide() throws {
        let sheet = try metrics().factSheet(appName: "Habit Garden", range: .week)
        #expect(sheet.contains("Day 1 retention: "))
        #expect(sheet.contains("Deletions: 20"))
        #expect(sheet.contains("Crashes by app version: 2.0: 10, 2.1: 1"))
    }
}
