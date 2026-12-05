import Foundation
import StudienfinderCore
import Testing

@testable import ContactComposer

/// Bauplan 12.1 (P4): Die Kontakt-Vorlage geht an ein echtes Studienzentrum. Sie nennt die Studie nur über
/// Registertitel, Akronym und NCT-Nummer, nie über die KI-erstellten deutschen Kurztexte (`display_texts`).
/// Fiktive Testdaten, keine echten Patientendaten, keine echte Studie.
@Suite("Kontakt-Vorlage ohne KI-Kurztexte")
struct DisplayTextsNotInDraftTests {
    private static let shortTitle = "Erfundener Kurztitel zu Wirkstoff X bei Lungenkrebs"
    private static let oneLiner = "Erfundener Einzeiler: prüft Wirkstoff X zusätzlich zur Standardtherapie."

    private static func trial(site: Site) -> TrialEntry {
        TrialEntry(
            nctId: "NCT09999998", title: "A Fictional Study of Drug X in EGFR-mutated NSCLC", acronym: "FICTION-2",
            centralContacts: [Contact(email: "central@sponsor-example.com")], sitesDe: [site],
            displayTexts: DisplayTexts(
                shortTitleDe: shortTitle, oneLinerDe: oneLiner, origin: "ai_generated", reviewStatus: "unreviewed"))
    }

    private static let site = Site(
        facility: "Universitätsklinikum Beispielstadt", city: "Beispielstadt", status: "RECRUITING",
        contacts: [Contact(name: "Studienteam", role: "CONTACT", email: "studie@uniklinik-beispiel.de")])

    private static func match() -> TrialMatch {
        let results = [
            CriterionResult(
                criterion: Criterion(id: "I1", type: "inclusion", summaryDe: "Messbare Erkrankung nach RECIST 1.1"),
                met: .unknown, unknownCause: .missingInfo),
            CriterionResult(
                criterion: Criterion(id: "E1", type: "exclusion", summaryDe: "Aktive Hirnmetastasen"),
                met: .unknown, unknownCause: .notFormalizable),
        ]
        return TrialMatch(
            nctId: "NCT09999998", title: "A Fictional Study of Drug X in EGFR-mutated NSCLC",
            status: .possiblyEligible, cohort: nil, results: results)
    }

    @Test("Betreff und Text enthalten weder shortTitleDe noch oneLinerDe – bei jeder Feldauswahl und jedem Empfänger",
          arguments: [Set<ContactField>(), ContactComposer.defaultFields, Set(ContactField.allCases)])
    func displayTextsNeverInDraft(fields: Set<ContactField>) throws {
        let profile = try StudienfinderJSON.decodeProfile(from: Data(Fixtures.fictionalProfileJSON.utf8))
        for site in [Self.site, nil] {
            let draft = ContactComposer.draft(
                trial: Self.trial(site: Self.site), match: Self.match(), profile: profile, placeName: "Köln",
                fields: fields, site: site, refDate: CalendarDate(year: 2026, month: 12, day: 5))
            for text in [draft.subject, draft.body] {
                #expect(!text.contains(Self.shortTitle))
                #expect(!text.contains(Self.oneLiner))
                #expect(!text.contains("Erfundener"))
            }
            // Die Studie bleibt eindeutig benannt: Registertitel bzw. Akronym und NCT-Nummer.
            #expect(draft.subject.contains("NCT09999998") || draft.body.contains("NCT09999998"))
        }
    }
}
