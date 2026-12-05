import Foundation
import Testing
import StudienfinderConformance
import StudienfinderCore

/// Pfade relativ zu dieser Datei: Tests/StudienfinderCoreTests/<Datei> → 4 Ebenen über dem Ordner liegt die Repo-Wurzel.
enum Paths {
    static let repoRoot: URL = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()  // Tests/StudienfinderCoreTests
        .deletingLastPathComponent()  // Tests
        .deletingLastPathComponent()  // ios/StudienfinderKit
        .deletingLastPathComponent()  // ios
        .deletingLastPathComponent()  // Repo-Wurzel
    static let conformance = repoRoot.appendingPathComponent("conformance")
    static let fixtures = repoRoot.appendingPathComponent("backend/fixtures/patients")
}

@Suite("Konformität Python ↔ Swift (conformance/*.json)")
struct ConformanceTests {
    private func run(_ body: (ConformanceRunner.Context, inout ConformanceReport) throws -> Void) throws -> ConformanceReport {
        let ctx = try ConformanceRunner.Context(directory: Paths.conformance)
        var report = ConformanceReport()
        try body(ctx, &report)
        return report
    }

    private func expectAllPassed(_ report: ConformanceReport) {
        #expect(report.total > 0, "keine Fälle gefunden")
        for c in report.categories {
            #expect(c.passed == c.total, "\(c.name): \(c.passed)/\(c.total) bestanden")
        }
        if !report.failures.isEmpty {
            Issue.record("\(report.summary(maxFailures: 20))")
        }
    }

    @Test("Repo-Wurzel und conformance/ werden über #filePath gefunden")
    func locatesConformanceDirectory() {
        #expect(FileManager.default.fileExists(atPath: Paths.conformance.appendingPathComponent("match-cases.json").path))
        #expect(FileManager.default.fileExists(atPath: Paths.repoRoot.appendingPathComponent("backend/studienfinder/matching/engine.py").path))
        #expect(ConformanceRunner.locateDirectory(from: URL(fileURLWithPath: #filePath))?.standardizedFileURL.path
                == Paths.conformance.standardizedFileURL.path)
    }

    @Test("match-cases.json: Status, Kohorte, Begründungen, fehlende Angaben, nächstes Zentrum")
    func matchCases() throws {
        let report = try run { try ConformanceRunner.runMatchCases($0, &$1) }
        expectAllPassed(report)
        #expect(report.total >= 1600)
    }

    @Test("ranking-cases.json: Reihenfolge nach rank()")
    func rankingCases() throws {
        let report = try run { try ConformanceRunner.runRankingCases($0, &$1) }
        expectAllPassed(report)
    }

    @Test("criterion-cases.json: Kriterienauswertungen der pytest-Suite")
    func criterionCases() throws {
        let report = try run { try ConformanceRunner.runCriterionCases($0, &$1) }
        expectAllPassed(report)
    }

    @Test("unit-cases.json: ICD, Stadium, Varianten, ATC, Einheiten, Kleene, Datum, Bereiche")
    func unitCases() throws {
        let report = try run { try ConformanceRunner.runUnitCases($0, &$1) }
        expectAllPassed(report)
        #expect(report.categories.count == 13)
    }

    @Test("Gesamtlauf wie core-cli conformance")
    func fullRun() throws {
        let report = try ConformanceRunner.run(directory: Paths.conformance)
        #expect(report.allPassed, "\(report.summary())")
    }
}
