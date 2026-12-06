//  OpenCriteriaSummariesTests.swift
//  StudienfinderTests
//
//  Kurztexte der offenen Kriterien für „Fragen fürs Arztgespräch“ (`OpenCriteriaSummaries`, Bauplan 6.7). Der Typ baut
//  die Auswahl von `ContactComposer.openCriterionQuestions` lokal nach (ContactComposer.swift gehört P0). Geprüft wird,
//  dass beide für jede Auswertung der fiktiven Beispielprofile P1–P3 übereinstimmen – gleiche Kriterien, gleiche
//  Reihenfolge, gleiche Zahl –, dazu Formalien, Schlusspunkte und Dubletten an künstlichen Kriterien.

import Foundation
import Testing
import StudienfinderCore
import ContactComposer
@testable import Studienfinder

@MainActor
@Suite("OpenCriteriaSummaries")
final class OpenCriteriaSummariesTests {
    private typealias F = DiscoverFixtures
    private let directory: URL

    init() {
        directory = FileManager.default.temporaryDirectory
            .appending(path: "OpenCriteriaSummariesTests-\(UUID().uuidString)", directoryHint: .isDirectory)
    }

    deinit {
        try? FileManager.default.removeItem(at: directory)
    }

    /// Die Fragen der Kontakt-Vorlage, aus den Kurztexten zusammengesetzt (Wortlaut aus ContactComposer.swift).
    private func questions(_ summaries: OpenCriteriaSummaries) -> [String] {
        summaries.inclusion.map { "Ist das Einschlusskriterium „\($0)“ bei mir erfüllt?" }
            + summaries.exclusion.map { "Trifft das Ausschlusskriterium „\($0)“ auf mich zu?" }
    }

    @Test("Stimmt für jede Auswertung von P1–P3 mit openCriterionQuestions überein (Kriterien, Reihenfolge, Zahl)",
          arguments: ["P1-nsclc-egfr", "P2-mamma-hr-pos", "P3-als"])
    func matchesContactComposer(exampleID: String) async throws {
        let model = try await startedExample(exampleID)
        var withQuestions = 0
        for match in model.matches {
            let summaries = OpenCriteriaSummaries(match)
            let expected = ContactComposer.openCriterionQuestions(match)
            #expect(questions(summaries) == expected, "\(match.nctId)")
            #expect(summaries.count == expected.count, "\(match.nctId)")
            #expect(summaries.isEmpty == expected.isEmpty, "\(match.nctId)")
            if !expected.isEmpty { withQuestions += 1 }
        }
        #expect(withQuestions > 0, "Keine Auswertung mit offenen Kriterien für \(exampleID)")
    }

    @Test("Ohne Formalien und Schlusspunkt, Dubletten einmal (auch über Ein- und Ausschluss), Einschluss zuerst")
    func cleansAndDeduplicates() {
        let results = [
            F.result(F.criterion("e1", type: "exclusion", summary: "Aktive Infektion."), .unknown),
            F.result(F.criterion("i1", summary: "  Messbarer Tumorherd..  "), .unknown),
            F.result(F.criterion("i2", category: "consent_compliance", summary: "Einwilligung"), .unknown),
            F.result(F.criterion("i3", summary: "Messbarer Tumorherd"), .unknown),
            F.result(F.criterion("i4", summary: "Erfüllt"), .true),
            F.result(F.criterion("i5", summary: " . "), .unknown),
            F.result(F.criterion("e2", type: "exclusion", summary: "Messbarer Tumorherd"), .unknown),
            F.result(F.criterion("e3", type: "exclusion", summary: "Nicht zutreffend"), .false),
        ]
        let match = F.match(.possiblyEligible, results)
        let summaries = OpenCriteriaSummaries(match)
        #expect(summaries.inclusion == ["Messbarer Tumorherd"])
        #expect(summaries.exclusion == ["Aktive Infektion"])
        #expect(questions(summaries) == ContactComposer.openCriterionQuestions(match))
    }

    @Test("Ohne offene Kriterien leer")
    func emptyWithoutOpenCriteria() {
        let match = F.match(.possiblyEligible, [F.result(F.criterion("i1", summary: "Erfüllt"), .true)])
        let summaries = OpenCriteriaSummaries(match)
        #expect(summaries.isEmpty)
        #expect(summaries.count == 0)
    }

    private func startedExample(_ id: String) async throws -> AppModel {
        try await F.exampleModel(id, in: directory)
    }
}
