//  DecisiveTextTests.swift
//  StudienfinderTests
//
//  Wortlaute der entscheidenden Gründe im Kopf der Studie (Bauplan 6.3 Perspektive „Sie“, 6.4, 12.1). Verglichen
//  wird mit Literalen, nicht mit `CardReason` (P3), damit P4 allein grün wird. Dazu die Teilgruppe: Auflösung der ID
//  über `trial.rules.cohorts`, deutsch aus `descriptionDe`, sonst das englische Label aus dem Register.
//  Nur erfundene Kriterien und Studien.

import Foundation
import Testing
import StudienfinderCore
@testable import Studienfinder

@Suite("decisiveText und Teilgruppe")
struct DecisiveTextTests {
    private func criterion(_ id: String, _ type: String, _ summary: String, category: String = "other",
                           question: String? = nil) -> Criterion {
        Criterion(id: id, type: type, summaryDe: summary, category: category, patientQuestionDe: question)
    }

    private func result(_ criterion: Criterion, _ met: TV, core: TV? = nil) -> CriterionResult {
        CriterionResult(criterion: criterion, met: met, unknownCause: met == .unknown ? .notFormalizable : nil, core: core)
    }

    @Test("Einschluss nicht erfüllt: Wortlaut aus 6.3")
    func inclusion() {
        let presentation = CriterionPresentation(result(criterion("I1", "inclusion", "ECOG 0 oder 1"), .false))
        #expect(presentation.decisiveText == "Einschlusskriterium laut Ihren Angaben nicht erfüllt: ECOG 0 oder 1")
    }

    @Test("Ausschluss trifft zu: Wortlaut aus 6.3, nie „Ausschluss“ allein")
    func exclusion() {
        let presentation = CriterionPresentation(result(criterion("E1", "exclusion", "Aktive Hirnmetastasen"), .false))
        #expect(presentation.decisiveText == "Ausschlusskriterium trifft laut Ihren Angaben zu: Aktive Hirnmetastasen")
        #expect(!presentation.decisiveText.contains("Ausschluss laut"))
        #expect(!presentation.decisiveText.hasPrefix("Ausschluss:"))
    }

    @Test("Leere Zusammenfassung: Originaltext statt leerer Stelle")
    func emptySummaryFallsBackToOriginal() {
        let criterion = Criterion(id: "I2", type: "inclusion", originalText: "Age >= 18 years", summaryDe: "  ")
        let presentation = CriterionPresentation(result(criterion, .false))
        #expect(presentation.decisiveText == "Einschlusskriterium laut Ihren Angaben nicht erfüllt: Age >= 18 years")
    }

    @Test("Kopf der Studie: „Wahrscheinlich nicht passend“ nennt jedes nicht erfüllte Kriterium im Wortlaut")
    func decisiveReasonsNotEligible() {
        let results = [
            result(criterion("S1", "inclusion", "Alter ab 18 Jahren"), .true),
            result(criterion("I1", "inclusion", "ECOG 0 oder 1"), .false),
            result(criterion("E1", "exclusion", "Aktive Hirnmetastasen"), .false),
        ]
        let match = TrialMatch(nctId: "NCT09999999", title: "Fictional", status: .notEligible, cohort: nil, results: results)
        let lines = DecisiveReasons.lines(for: match, criteria: results.map(CriterionPresentation.init))
        #expect(lines == [
            "Einschlusskriterium laut Ihren Angaben nicht erfüllt: ECOG 0 oder 1",
            "Ausschlusskriterium trifft laut Ihren Angaben zu: Aktive Hirnmetastasen",
        ])
        #expect(lines.allSatisfy { !$0.contains("Ausschluss laut") })
    }

    @Test("Kopf der Studie: Grunderkrankung passt nicht")
    func decisiveReasonsDiagnosisMismatch() {
        let diagnosis = criterion("D1", "inclusion", "Nicht-kleinzelliges Lungenkarzinom", category: "primary_diagnosis")
        let results = [result(diagnosis, .false)]
        let match = TrialMatch(
            nctId: "NCT09999999", title: "Fictional", status: .diagnosisMismatch, cohort: nil, results: results)
        let lines = DecisiveReasons.lines(for: match, criteria: results.map(CriterionPresentation.init))
        #expect(lines.first == "Die Grunderkrankung passt laut Ihren Angaben wahrscheinlich nicht.")
        #expect(lines.contains("Einschlusskriterium laut Ihren Angaben nicht erfüllt: Nicht-kleinzelliges Lungenkarzinom"))
    }

    // MARK: Teilgruppe

    private func trial(cohorts: [Cohort]) -> TrialEntry {
        TrialEntry(nctId: "NCT09999999", title: "Fictional", rules: RuleSet(cohorts: cohorts))
    }

    private func match(cohort: String?) -> TrialMatch {
        TrialMatch(nctId: "NCT09999999", title: "Fictional", status: .possiblyEligible, cohort: cohort, results: [])
    }

    @Test("Teilgruppe: ID wird über die Kohorten der Studie aufgelöst, deutsch aus descriptionDe")
    func cohortResolvesGerman() throws {
        let trial = trial(cohorts: [
            Cohort(id: "A", label: "Cohort A: EGFR exon 19", descriptionDe: "Teilgruppe A: EGFR Exon 19"),
            Cohort(id: "B", label: "Cohort B: EGFR L858R", descriptionDe: "Teilgruppe B: EGFR L858R"),
        ])
        let cohort = try #require(CohortDisplay(match: match(cohort: "B"), trial: trial))
        #expect(cohort.text == "Teilgruppe B: EGFR L858R")
        #expect(!cohort.isEnglish)
    }

    @Test("Teilgruppe: descriptionDe leer → englisches Label aus dem Register")
    func cohortFallsBackToEnglishLabel() throws {
        let trial = trial(cohorts: [Cohort(id: "A", label: "Cohort A: EGFR exon 19", descriptionDe: " ")])
        let cohort = try #require(CohortDisplay(match: match(cohort: "A"), trial: trial))
        #expect(cohort.text == "Cohort A: EGFR exon 19")
        #expect(cohort.isEnglish)
    }

    @Test("Teilgruppe: keine ID, unbekannte ID oder leere Texte → keine Zeile, nie die rohe ID")
    func cohortMissing() {
        let trial = trial(cohorts: [Cohort(id: "A", label: "", descriptionDe: "")])
        #expect(CohortDisplay(match: match(cohort: nil), trial: trial) == nil)
        #expect(CohortDisplay(match: match(cohort: "X"), trial: trial) == nil)
        #expect(CohortDisplay(match: match(cohort: "A"), trial: trial) == nil)
    }
}
