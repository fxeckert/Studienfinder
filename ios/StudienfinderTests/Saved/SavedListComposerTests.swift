//  SavedListComposerTests.swift
//  StudienfinderTests
//
//  Text von „Liste teilen oder drucken“ (Bauplan 6.7, 12.1). Standardtext ohne Einordnung, Kurzgrund, Entfernung,
//  Notizen und ohne Diagnose-, Orts- oder Biomarkerwert des Profils; mit Opt-in bei jeder Studie aus „Wahrscheinlich
//  nicht passend“/„Anderer Krankheitsbereich“ die Einordnung **mit** Grund in Ich-Form; ohne Auswertung keine
//  Einordnung; nicht mehr vorhandene Studie; kein Kontakt- oder Profiltext. Das fiktive Beispiel P1 liefert die
//  Profilwerte (Köln, Adenokarzinom, EGFR Exon-19-Deletion, …), die im Standardtext nicht vorkommen dürfen.

import Foundation
import Testing
import StudienfinderCore
import Catalog
import ContactComposer
@testable import Studienfinder

@MainActor
@Suite("SavedListComposer")
final class SavedListComposerTests {
    private typealias F = DiscoverFixtures
    private let directory: URL
    private static let goneID = "NCT09999999"

    init() {
        directory = FileManager.default.temporaryDirectory
            .appending(path: "SavedListComposerTests-\(UUID().uuidString)", directoryHint: .isDirectory)
    }

    deinit {
        try? FileManager.default.removeItem(at: directory)
    }

    /// P1 mit gemerkter COPERNICUS-Studie, je einer Studie aus „Wahrscheinlich nicht passend“ und „Anderer
    /// Krankheitsbereich“, einer nicht mehr vorhandenen Studie und einer Notiz zu COPERNICUS.
    private func preparedModel() async throws -> (model: AppModel, items: [SavedTrialItem], noteQuestion: String) {
        let model = try await F.exampleModel(in: directory)
        let sections = model.sections
        let unlikely = try #require(sections.unlikely.first?.nctId)
        let otherArea = try #require(sections.otherArea.first?.nctId)
        for id in [Self.goneID, otherArea, unlikely, F.copernicus] {
            await model.toggleSaved(id)
        }
        let copernicus = try #require(model.match(for: F.copernicus))
        let withQuestion = try #require(copernicus.results.first {
            ResultsFormat.nonEmpty($0.criterion.patientQuestionDe) != nil
        })
        await model.setSelfAssessmentNote(nctId: F.copernicus, criterionId: withQuestion.criterion.id, note: .yes)
        let items = model.savedItems
        try #require(items.map(\.nctId) == [F.copernicus, unlikely, otherArea, Self.goneID])
        return (model, items, try #require(withQuestion.criterion.patientQuestionDe))
    }

    private func text(_ model: AppModel, _ items: [SavedTrialItem], personal: Bool) -> String {
        SavedListComposer.text(items: items, dataAsOf: model.dataAsOf, includePersonal: personal) { nctId in
            items.first { $0.nctId == nctId }.map { SavedNotes.notes(model: model, item: $0) } ?? []
        }
    }

    @Test("Standardtext: Kopf in Ich-Form, Kennung, Register, Fragen – ohne Einordnung, Entfernung, Notizen, Profilwerte")
    func standardText() async throws {
        let (model, items, noteQuestion) = try await preparedModel()
        let text = text(model, items, personal: false)

        #expect(text.hasPrefix("Studien zum Besprechen – Vorauswahl aus der App Studienfinder (\(Wording.dataAsOf(model.dataAsOf)))"))
        #expect(text.contains("Die Auswahl beruht auf meinen eigenen Angaben und einer KI-Aufbereitung der Registertexte. Die Eignung prüft nur das Studienzentrum."))
        #expect(text.contains("1. COPERNICUS – \(F.copernicus)"))
        #expect(text.contains("Register: https://clinicaltrials.gov/study/\(F.copernicus)"))
        let copernicusTrial = try #require(model.trial(for: F.copernicus))
        #expect(text.contains("Kurztitel (von KI erstellt): \(TrialDisplay.title(copernicusTrial).text)"))
        #expect(text.contains("Originaltitel: \(copernicusTrial.title)"))
        let questions = ContactComposer.openCriterionQuestions(try #require(model.match(for: F.copernicus)))
        try #require(!questions.isEmpty)
        #expect(text.contains("Fragen:\n- \(questions[0])"))
        #expect(text.contains("4. \(Self.goneID) – nicht mehr im aktuellen Datenstand"))

        // Keine Einordnung, kein Grund, keine Entfernung, keine Notizen.
        for forbidden in ["Einordnung", Wording.Status.possible, Wording.Status.unlikely, Wording.Status.otherArea,
                          "laut meinen Angaben nicht erfüllt", "nächstes", " km", "Stuttgart", "Meine Notizen",
                          noteQuestion] {
            #expect(!text.contains(forbidden), "Standardtext enthält „\(forbidden)“")
        }
        // Keine Profilwerte des fiktiven Beispiels P1 (Ort, Geburtsjahr, Diagnose, Stadium, Biomarker, Labor).
        for value in ["Köln", "1965", "61 Jahre", "C34", "Oberlappen", "Adenokarzinom", "IVA", "M1b", "exon 19",
                      "Hypertonie", "Knochenmetastase", "12.4", "12,4"] {
            #expect(!text.contains(value), "Standardtext enthält den Profilwert „\(value)“")
        }
        // Ich-Form, keine Sie-Anrede.
        #expect(!text.contains("Ihren"))
        #expect(!text.contains("Ihrer"))
    }

    @Test("Mit Opt-in: Einordnung mit Grund in Ich-Form bei jeder Studie außerhalb von „Möglicherweise passend“")
    func personalText() async throws {
        let (model, items, noteQuestion) = try await preparedModel()
        let text = text(model, items, personal: true)
        let lines = text.components(separatedBy: "\n")
        let classification = lines.filter { $0.hasPrefix("Einordnung: ") }
        #expect(classification.count == 3, "Je ausgewertete Studie eine Einordnung")
        #expect(classification.contains("Einordnung: \(Wording.Status.possible)"))
        for status in [Wording.Status.unlikely, Wording.Status.otherArea] {
            let line = try #require(classification.first { $0.hasPrefix("Einordnung: \(status) – ") },
                                    "Einordnung „\(status)“ ohne Grund")
            let reason = line.dropFirst("Einordnung: \(status) – ".count)
            #expect(!reason.isEmpty)
            #expect(!line.contains("Ihren"))
            #expect(!line.contains("Ihrer"))
        }
        #expect(text.contains("Zentren in Deutschland: ") && text.contains("; nächstes: "))
        #expect(text.contains("Stuttgart (ca.\u{00A0}288\u{00A0}km)"))
        #expect(text.contains("Meine Notizen:\n- Ja – \(noteQuestion)"))
    }

    @Test("Ohne Auswertung: keine Einordnung und keine Fragen, auch mit Opt-in")
    func withoutMatch() async throws {
        let model = try await F.exampleModel(in: directory)
        let trial = try #require(model.trial(for: F.copernicus))
        let items = [SavedTrialItem(nctId: F.copernicus, trial: trial, match: nil)]
        let text = SavedListComposer.text(items: items, dataAsOf: model.dataAsOf, includePersonal: true) { _ in
            [(question: "Frage?", note: .no)]
        }
        #expect(!text.contains("Einordnung"))
        #expect(!text.contains("Fragen:"))
        #expect(!text.contains("nächstes"))
        #expect(text.contains("1. COPERNICUS – \(F.copernicus)"))
        #expect(text.contains("Meine Notizen:\n- Nein – Frage?"))
    }

    @Test("Kein Kontakt- oder Profiltext")
    func noContactOrProfileText() async throws {
        let (model, items, _) = try await preparedModel()
        for personal in [false, true] {
            let text = text(model, items, personal: personal)
            for forbidden in ["Sehr geehrte", "Einige Angaben zu mir", "freundlichen Grüßen", ContactComposer.closingSentence,
                              "Bei folgenden Kriterien konnte ich nicht", "Diagnose:", "Alter:", "Wohnort"] {
                #expect(!text.contains(forbidden), "Text enthält „\(forbidden)“")
            }
        }
    }

    @Test("Studie ohne Akronym und ohne KI-Kurztitel: nur NCT-Nummer, kein Kurztitel")
    func withoutAcronym() {
        let trial = TrialEntry(nctId: "NCT00000002", title: "Registry title only")
        let items = [SavedTrialItem(nctId: trial.nctId, trial: trial, match: nil)]
        let text = SavedListComposer.text(items: items, dataAsOf: nil, includePersonal: false) { _ in [] }
        #expect(text.contains("1. NCT00000002\nOriginaltitel: Registry title only"))
        #expect(!text.contains("Kurztitel"))
        #expect(text.contains("Zentren in Deutschland: 0 rekrutierend"))
        #expect(text.contains("(Stand: unbekannt)"))
    }
}
