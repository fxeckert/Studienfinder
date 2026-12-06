//  PlaceLineTextTests.swift
//  StudienfinderTests
//
//  Ortszeile `PlaceLine.text(trial:match:)` (Bauplan 2.4, 12.1): COPERNICUS mit dem fiktiven Beispiel P1
//  „Stuttgart · ca. 288 km“; ohne Wohnort die Zahl der rekrutierenden Zentren (Singular und Plural); ohne Zentrum
//  „Kein rekrutierendes Zentrum in Deutschland“; ohne Auswertung (`match == nil`). Dazu der Ort im VoiceOver-Label
//  der Karte. Nur fiktive Beispielprofile.

import Foundation
import Testing
import StudienfinderCore
import Catalog
@testable import Studienfinder

@MainActor
@Suite("PlaceLine.text")
final class PlaceLineTextTests {
    private let directory: URL
    private static let copernicus = "NCT06667076"

    init() {
        directory = FileManager.default.temporaryDirectory
            .appending(path: "PlaceLineTextTests-\(UUID().uuidString)", directoryHint: .isDirectory)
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

    private func site(_ status: String) -> Site {
        Site(facility: "Klinik", city: "Testort", status: status)
    }

    @Test("COPERNICUS bei P1: „Stuttgart · ca. 288 km“")
    func copernicusP1() async throws {
        let model = try await exampleModel()
        let trial = try #require(model.trial(for: Self.copernicus))
        let match = try #require(model.match(for: Self.copernicus))
        #expect(PlaceLine.text(trial: trial, match: match) == "Stuttgart · ca.\u{00A0}288\u{00A0}km")
    }

    @Test("Ohne Wohnort: Zahl der rekrutierenden Zentren in Deutschland")
    func withoutHome() async throws {
        let model = try await exampleModel()
        var trial = try #require(model.trial(for: Self.copernicus))
        let match = TrialMatch(nctId: trial.nctId, title: "", status: .possiblyEligible, cohort: nil, results: [])

        trial.sitesDe = [site("RECRUITING"), site("RECRUITING"), site("NOT_YET_RECRUITING"), site("RECRUITING")]
        #expect(PlaceLine.text(trial: trial, match: match) == "3 Zentren in Deutschland")

        trial.sitesDe = [site("RECRUITING"), site("COMPLETED")]
        #expect(PlaceLine.text(trial: trial, match: match) == "1 Zentrum in Deutschland")

        trial.sitesDe = [site("NOT_YET_RECRUITING")]
        #expect(PlaceLine.text(trial: trial, match: match) == "Kein rekrutierendes Zentrum in Deutschland")

        trial.sitesDe = []
        #expect(PlaceLine.text(trial: trial, match: match) == "Kein rekrutierendes Zentrum in Deutschland")
    }

    @Test("Ohne Auswertung (match == nil) zählt der Katalogeintrag; ohne beides kein Zentrum")
    func withoutMatch() async throws {
        let model = try await exampleModel()
        var trial = try #require(model.trial(for: Self.copernicus))
        let recruiting = trial.sitesDe.filter(RuleCodes.isRecruiting).count
        try #require(recruiting > 1)
        #expect(PlaceLine.text(trial: trial, match: nil) == "\(recruiting) Zentren in Deutschland")
        trial.sitesDe = [site("RECRUITING")]
        #expect(PlaceLine.text(trial: trial, match: nil) == "1 Zentrum in Deutschland")
        #expect(PlaceLine.text(trial: nil, match: nil) == "Kein rekrutierendes Zentrum in Deutschland")
    }

    @Test("Nächstes Zentrum ohne Ortsnamen: nur die Entfernung; unter 1 km")
    func nearestSiteEdgeCases() {
        let near = TrialMatch(nctId: "NCT0", title: "", status: .eligible, cohort: nil, results: [],
                              nearestSite: NearestSite(facility: "Klinik", city: "Köln", km: 0))
        #expect(PlaceLine.text(trial: nil, match: near) == "Köln · unter\u{00A0}1\u{00A0}km")
        let noCity = TrialMatch(nctId: "NCT0", title: "", status: .eligible, cohort: nil, results: [],
                                nearestSite: NearestSite(facility: "Klinik", city: " ", km: 12))
        #expect(PlaceLine.text(trial: nil, match: noCity) == "ca.\u{00A0}12\u{00A0}km")
    }

    @Test("VoiceOver-Label der Karte: Ort mit Komma, KI-Hinweis, kein Prozent, keine Punkte")
    func cardAccessibilityText() {
        let model = TrialCardModel(
            nctId: Self.copernicus, topic: .lunge, title: "Amivantamab-Kombinationen bei EGFR-Lungenkrebs",
            titleIsEnglish: false, identifier: "COPERNICUS", identifierLine: "COPERNICUS · \(Self.copernicus)",
            isAIText: true, section: .possible, footer: .openCount(6, partial: false), place: "Stuttgart · ca. 288 km"
        )
        #expect(model.accessibilitySuffix
            == "COPERNICUS. Möglicherweise passend. 6 Kriterien offen. Stuttgart, ca. 288 km. Kurztext von KI erstellt.")
        #expect(!model.accessibilitySuffix.contains("%"))
        #expect(!model.accessibilitySuffix.contains("Punkt"))

        let evaluating = TrialCardModel(
            nctId: Self.copernicus, topic: .lunge, title: "COPERNICUS", titleIsEnglish: true,
            identifier: "COPERNICUS", identifierLine: "COPERNICUS", isAIText: false, section: nil,
            footer: .evaluating, place: nil
        )
        #expect(evaluating.accessibilitySuffix == "COPERNICUS. Wird ausgewertet …")
        #expect(TrialCardModel.Footer.openCount(1, partial: true).text == "1 Kriterium offen, teils nicht prüfbar")
        #expect(TrialCardModel.Footer.noneOpen.text == "Keine Kriterien offen")
        #expect(TrialCardModel.Footer.notCheckable.text == "Nicht automatisch prüfbar")
    }
}
