//  PathReachabilityTests.swift
//  StudienfinderTests
//
//  Tabelle 5.9 „Kein Feld wird unerreichbar“, Zeile für Zeile: Jede Zeile hat ihre Frage(n) im Katalog und ihren
//  Detail-Editor unter „Alle Angaben“; Felder ohne Frage bleiben bei Antworten unverändert erhalten.

import Foundation
import Testing
import StudienfinderCore
import ProfileStore
@testable import Studienfinder

@MainActor
@Suite("Mein Weg: Kein Feld wird unerreichbar (5.9)")
final class PathReachabilityTests {
    private let environment = PathTestEnvironment("PathReachabilityTests")

    deinit {
        environment.cleanUp()
    }

    /// Zeile der Tabelle: Profilfeld → Fragen → Detail-Editor (Abschnitt in „Alle Angaben“).
    struct Row: Sendable, CustomTestStringConvertible {
        let field: String
        let questions: [String]
        let editors: [ProfileSection]
        var testDescription: String { field }
    }

    nonisolated static let rows: [Row] = [
        Row(field: "birthDate", questions: ["about.birth"], editors: [.basics]),
        Row(field: "sex", questions: ["about.sex"], editors: [.basics]),
        Row(field: "reproductive.pregnant/.breastfeeding", questions: ["about.pregnancy"], editors: [.exclusions]),
        Row(field: "reproductive.childbearingPotential/.postmenopausal", questions: ["about.childbearing"],
            editors: [.reproductive]),
        Row(field: "Grunderkrankung", questions: ["disease.primary"], editors: [.diagnosis]),
        Row(field: "histology", questions: ["disease.lungType", "disease.histology"], editors: [.diagnosis]),
        Row(field: "stages", questions: ["findings.stage"], editors: [.diagnosis]),
        Row(field: "onsetDate", questions: ["disease.onset"], editors: [.diagnosis]),
        Row(field: "disease_status (verwaltet)", questions: [
            "disease.course", "disease.hemaResponse", "findings.metastatic", "findings.locallyAdvanced",
            "findings.unresectable", "findings.measurable", "findings.progressive",
        ], editors: [.diagnosis]),
        Row(field: "Metastasen-Orte", questions: ["findings.sites"], editors: [.diagnosis]),
        Row(field: "Hirnmetastasen", questions: ["findings.brain"], editors: [.exclusions, .diagnosis]),
        Row(field: "HIV, Hepatitis B/C", questions: ["disease.infections"], editors: [.exclusions]),
        Row(field: "PEG, Tracheostoma, Beatmung", questions: ["disease.alsAids"], editors: [.diagnosis]),
        Row(field: "weitere Erkrankungen", questions: ["disease.otherConditions"], editors: [.otherConditions]),
        Row(field: "geführte Biomarker", questions: PathQuestionCatalog.allGuidedMarkers.map {
            PathQuestionCatalog.markerQuestionID($0.marker)
        }, editors: [.biomarkers]),
        Row(field: "freie Biomarker", questions: [], editors: [.biomarkers]),
        Row(field: "Laborwerte", questions: ["findings.labs"], editors: [.labs]),
        Row(field: "ECOG", questions: ["findings.ecog"], editors: [.performance]),
        Row(field: "ALSFRS-R", questions: ["findings.alsfrs"], editors: [.diagnosis]),
        Row(field: "Therapien", questions: ["therapies.list"], editors: [.therapies]),
        Row(field: "Riluzol/Edaravon", questions: ["therapies.alsMeds"], editors: [.therapies]),
        Row(field: "Begleitmedikation", questions: ["therapies.comedication"], editors: [.therapies]),
        Row(field: "completeness", questions: ["disease.conditionsComplete", "therapies.complete"],
            editors: [.completeness]),
        Row(field: "home + placeName", questions: ["home.place"], editors: [.home]),
    ]

    @Test("Frage im Katalog und Detail-Editor unter „Alle Angaben“", arguments: rows)
    func row(_ row: Row) throws {
        let overviewSections = Set(ProfileOverviewGroup.allCases.flatMap(\.sections))
        for editor in row.editors {
            #expect(overviewSections.contains(editor), "\(row.field): \(editor) fehlt unter „Alle Angaben“")
        }
        for id in row.questions {
            let question = try question(id)
            #expect(row.editors.contains(question.editorSection),
                    "\(row.field): \(id) verweist auf \(question.editorSection)")
        }
    }

    @Test("Jede Frage des Katalogs gehört zu einer Zeile der Tabelle")
    func everyQuestionHasARow() {
        let covered = Set(Self.rows.flatMap(\.questions))
        let catalog = PathQuestionCatalog.ordered.map(\.id)
        // Weichen schreiben nur den Flow-Zustand (5.4).
        let gates: Set<String> = ["findings.molecularTested", "findings.geneTested", "therapies.treated"]
        #expect(catalog.filter { !covered.contains($0) && !gates.contains($0) }.isEmpty,
                "Ohne Zeile: \(catalog.filter { !covered.contains($0) && !gates.contains($0) })")
    }

    @Test("Felder ohne Frage bleiben erhalten: freie Status-Schlüssel, Karnofsky, freie Biomarker, Teildatum, fremdes Geschlecht")
    func fieldsWithoutQuestionSurvive() async throws {
        var profile = try await environment.exampleProfile("P1")
        let index = try #require(ProfileICD.primaryIndex(in: profile))
        profile.conditions[index].diseaseStatus?["advanced"] = true
        profile.conditions[index].diseaseStatus?["symptomatic"] = false
        profile.scores.append(ProfileScore(scale: "KARNOFSKY", value: 80, date: "2026-11-01"))
        profile.biomarkers.append(ProfileBiomarker(marker: "MET", result: "amplified", variant: nil, value: nil, unit: nil))
        let context = pathContext(profile)

        let metastaticNo = applying(try question("findings.metastatic").write(choice(PathOption.no), context), to: profile)
        let status = try #require(pathContext(metastaticNo).primary?.diseaseStatus)
        #expect(status["advanced"] == true)
        #expect(status["symptomatic"] == false)

        let ecog = applying(try question("findings.ecog").write(choice("ecog2"), context), to: profile)
        #expect(ecog.scores.contains { $0.scale == "KARNOFSKY" && $0.value == 80 })

        let egfr = applying(try question("findings.marker.EGFR").write(choice(PathOption.unknown), context), to: profile)
        #expect(egfr.biomarkers.contains { $0.marker == "MET" && $0.result == "amplified" })
        #expect(!egfr.biomarkers.contains { $0.marker == "EGFR" })

        var partial = Profile(id: "test")
        partial.birthDate = "1965"
        partial.sex = "diverse"
        let partialContext = pathContext(partial)
        let birth = try question("about.birth")
        let sex = try question("about.sex")
        #expect(birth.preselection(partialContext).choice == PathOption.saved, "Teildatum als gespeicherte Karte")
        #expect(sex.preselection(partialContext).choice == PathOption.saved, "Fremder Wert als gespeicherte Karte")
        #expect(applying(birth.write(birth.preselection(partialContext), partialContext), to: partial) == partial)
        #expect(applying(sex.write(sex.preselection(partialContext), partialContext), to: partial) == partial)
    }

    @Test("Beginn der Erkrankung: bei ALS gefragt, bei Lunge und Brust nicht (dort nur im Detail-Editor)")
    func onsetForOtherDiseases() async throws {
        let onset = try question("disease.onset")
        #expect(!onset.isApplicable(pathContext(try await environment.exampleProfile("P1"))))
        #expect(!onset.isApplicable(pathContext(try await environment.exampleProfile("P2"))))
        #expect(onset.isApplicable(pathContext(try await environment.exampleProfile("P3"))))
    }
}
