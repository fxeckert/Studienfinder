//  TrialCriteriaSplitTests.swift
//  StudienfinderTests
//
//  Aufteilung der offenen Kriterien (Bauplan 6.5, 12.1): Mit dem fiktiven Beispiel P1 ergeben COPERNICUS 2/4,
//  HARMONi-7 9/3 und ELEMENT 18/7 („Können Sie beantworten“ / „Klärt das Studienzentrum“). Jedes offene Kriterium
//  zählt genau einmal; ein Kriterium mit fehlender Angabe und Frage steht in beiden Listen und zählt einmal; Notizen
//  ändern die Zahlen nicht. Nur fiktive Beispielprofile und erfundene Kriterien.

import Foundation
import Testing
import StudienfinderCore
import Catalog
@testable import Studienfinder

@MainActor
@Suite("TrialCriteriaSplit")
final class TrialCriteriaSplitTests {
    private let directory: URL

    init() {
        directory = FileManager.default.temporaryDirectory
            .appending(path: "TrialCriteriaSplitTests-\(UUID().uuidString)", directoryHint: .isDirectory)
    }

    deinit {
        try? FileManager.default.removeItem(at: directory)
    }

    private func exampleModel(_ id: String = "P1-nsclc-egfr") async throws -> AppModel {
        let model = AppModel.makeForTesting(directory: directory.appending(path: UUID().uuidString))
        await model.start()
        try #require(model.catalog != nil, "Start-Snapshot lädt nicht")
        let example = try #require(model.examples.first { $0.id == id })
        await model.completeOnboarding(example: example)
        try #require(model.isExampleProfile)
        return model
    }

    private func split(_ model: AppModel, _ nctId: String) throws -> (TrialCriteriaSplit, open: Int) {
        let match = try #require(model.match(for: nctId), "Keine Auswertung für \(nctId)")
        let criteria = match.results.map(CriterionPresentation.init)
        return (TrialCriteriaSplit(criteria: criteria), criteria.filter { $0.met == .unknown }.count)
    }

    @Test("P1: COPERNICUS 2/4, HARMONi-7 9/3, ELEMENT 18/7", arguments: [
        ("NCT06667076", 2, 4),
        ("NCT06767514", 9, 3),
        ("NCT06201234", 18, 7),
    ])
    func exampleNumbers(nctId: String, answerable: Int, center: Int) async throws {
        let model = try await exampleModel()
        let (split, open) = try split(model, nctId)
        #expect(split.answerableCount == answerable)
        #expect(split.centerCount == center)
        #expect(split.answerableCount + split.centerCount == open)
    }

    @Test("Invariante: beantwortbar + Zentrum == offene Kriterien, für jede Studie von P1, P2 und P3")
    func invariantForAllTrials() async throws {
        for id in ["P1-nsclc-egfr", "P2-mamma-hr-pos", "P3-als"] {
            let model = try await exampleModel(id)
            try #require(!model.matches.isEmpty, "Keine Auswertung für \(id)")
            for match in model.matches {
                let criteria = match.results.map(CriterionPresentation.init)
                let split = TrialCriteriaSplit(criteria: criteria)
                let open = criteria.filter { $0.met == .unknown }
                #expect(split.answerableCount + split.centerCount == open.count, "\(id) \(match.nctId)")
                // Keine Überschneidung zwischen beiden Seiten, keine erfüllten oder nicht erfüllten Kriterien.
                let answerableIDs = Set(split.profileCriteria.map(\.id)).union(split.noteCriteria.map(\.id))
                #expect(answerableIDs.isDisjoint(with: split.centerCriteria.map(\.id)), "\(id) \(match.nctId)")
                #expect(answerableIDs.union(split.centerCriteria.map(\.id)) == Set(open.map(\.id)), "\(id) \(match.nctId)")
            }
        }
    }

    @Test("Fehlende Angabe und Frage: in beiden Listen, zählt einmal")
    func missingInfoWithQuestionCountsOnce() {
        let criteria = [
            open("A", .missingInfo, missing: ["ECOG"], question: "Können Sie sich selbst versorgen?"),
            open("B", .missingInfo, missing: ["ECOG", "Hämoglobin"]),
            open("C", .notFormalizable, question: "Sind Sie schwanger?"),
            open("D", .notFormalizable),
            open("E", .unreviewed),
            CriterionPresentation(CriterionResult(criterion: criterion("F"), met: .true, unknownCause: nil)),
            CriterionPresentation(CriterionResult(criterion: criterion("G"), met: .false, unknownCause: nil)),
        ]
        let split = TrialCriteriaSplit(criteria: criteria)
        #expect(split.profileCriteria.map(\.id) == ["A", "B"])
        #expect(split.noteCriteria.map(\.id) == ["A", "C"])
        #expect(split.centerCriteria.map(\.id) == ["D", "E"])
        #expect(split.answerableCount == 3)
        #expect(split.centerCount == 2)
        #expect(split.answerableCount + split.centerCount == 5)
        #expect(split.missingLabels == ["ECOG", "Hämoglobin"])
    }

    @Test("Notizen ändern die Zahlen nicht")
    func notesDoNotChangeNumbers() async throws {
        let model = try await exampleModel()
        let nctId = "NCT06667076"
        let (before, _) = try split(model, nctId)
        let noteCriterion = try #require(before.noteCriteria.first, "COPERNICUS hat bei P1 eine Frage")

        for note in [SelfAssessmentNote.yes, .no, .unknown] {
            await model.setSelfAssessmentNote(nctId: nctId, criterionId: noteCriterion.id, note: note)
            #expect(model.selfAssessmentNote(nctId: nctId, criterionId: noteCriterion.id) == note)
            let (after, _) = try split(model, nctId)
            #expect(after.answerableCount == before.answerableCount)
            #expect(after.centerCount == before.centerCount)
            #expect(after.noteCriteria.map(\.id) == before.noteCriteria.map(\.id))
        }
        await model.setSelfAssessmentNote(nctId: nctId, criterionId: noteCriterion.id, note: nil)
        #expect(model.selfAssessmentNote(nctId: nctId, criterionId: noteCriterion.id) == nil)
    }

    // MARK: Erfundene Kriterien

    private func criterion(_ id: String, question: String? = nil) -> Criterion {
        Criterion(id: id, type: "inclusion", summaryDe: "Kriterium \(id)", patientQuestionDe: question)
    }

    private func open(_ id: String, _ cause: UnknownCause, missing: [String] = [], question: String? = nil)
        -> CriterionPresentation
    {
        let conditions = missing.map { CondResult(value: .unknown, reason: "fehlt", missing: $0) }
        return CriterionPresentation(CriterionResult(
            criterion: criterion(id, question: question), met: .unknown, unknownCause: cause, conditions: conditions))
    }
}
