//  TrialCardModelTests.swift
//  StudienfinderTests
//
//  Fabrik `TrialCardModel(trial:match:)` (Bauplan 6.0, 6.3, 12.1): Fuß-Varianten, Ort über `PlaceLine.text`, kein „%“,
//  kein „Punkte“; `match == nil` → kein Status, „Wird ausgewertet …“, kein Ort; VoiceOver-Text mit Kennung und bei
//  KI-Kurztext „Kurztext von KI erstellt“. Künstliche Auswertungen und das fiktive Beispiel P1.

import Foundation
import Testing
import StudienfinderCore
import Catalog
@testable import Studienfinder

@MainActor
@Suite("TrialCardModel-Fabrik")
final class TrialCardModelTests {
    private typealias F = DiscoverFixtures
    private let directory: URL

    init() {
        directory = FileManager.default.temporaryDirectory
            .appending(path: "TrialCardModelTests-\(UUID().uuidString)", directoryHint: .isDirectory)
    }

    deinit {
        try? FileManager.default.removeItem(at: directory)
    }

    private let open = F.criterion("o1", summary: "Offenes Kriterium")
    private let met = F.criterion("m1", summary: "Erfülltes Kriterium")
    private let failed = F.criterion("f1", summary: "ECOG 0 oder 1")

    private func trial(acronym: String? = "TESTSTUDIE", shortTitle: String? = "Kurztitel der Studie") -> TrialEntry {
        TrialEntry(
            nctId: "NCT00000001", title: "Registry title", acronym: acronym,
            sitesDe: [Site(facility: "Klinik", city: "Testort", status: "RECRUITING")],
            displayTexts: shortTitle.map { DisplayTexts(shortTitleDe: $0, origin: "ai_generated") }
        )
    }

    @Test("Fuß „Möglicherweise passend“: offen, Singular, teils nicht prüfbar, keine offen, nicht prüfbar")
    func possibleFooters() {
        let six = F.match(.possiblyEligible, (1...6).map { F.result(F.criterion("o\($0)", summary: "S\($0)"), .unknown) })
        #expect(TrialCardModel.footer(for: six) == .openCount(6, partial: false))
        #expect(TrialCardModel.footer(for: six).text == "6 Kriterien offen")

        let one = F.match(.possiblyEligible, [F.result(open, .unknown), F.result(met, .true)])
        #expect(TrialCardModel.footer(for: one).text == "1 Kriterium offen")

        let partial = F.match(.possiblyEligible, [F.result(open, .unknown), F.result(met, .true)],
                              relevanceNote: "Einige Regeln konnten nicht gelesen werden.")
        #expect(TrialCardModel.footer(for: partial) == .openCount(1, partial: true))
        #expect(TrialCardModel.footer(for: partial).text == "1 Kriterium offen, teils nicht prüfbar")

        let none = F.match(.eligible, [F.result(met, .true)])
        #expect(TrialCardModel.footer(for: none) == .noneOpen)
        #expect(TrialCardModel.footer(for: none).text == "Keine Kriterien offen")

        let notCheckable = F.match(.possiblyEligible, [])
        #expect(TrialCardModel.footer(for: notCheckable) == .notCheckable)
        #expect(TrialCardModel.footer(for: notCheckable).text == "Nicht automatisch prüfbar")
    }

    @Test("Fuß der anderen Abschnitte: Kurzgrund in Sie-Form")
    func reasonFooters() {
        let unlikely = F.match(.notEligible, [F.result(failed, .false)])
        #expect(TrialCardModel.footer(for: unlikely) == .reason("Einschlusskriterium laut Ihren Angaben nicht erfüllt: ECOG 0 oder 1"))
        let otherArea = F.match(.areaMismatch, [F.result(met, .true)])
        #expect(TrialCardModel.footer(for: otherArea) == .reason("Gehört laut Register zu einem anderen Krankheitsbereich."))
    }

    @Test("Kein „%“, kein „Punkte“, nie „0 von 0“ in Fuß und VoiceOver-Text")
    func noScores() {
        let matches = [
            F.match(.possiblyEligible, [F.result(open, .unknown)]),
            F.match(.possiblyEligible, [F.result(open, .unknown)], relevanceNote: "teilweise"),
            F.match(.eligible, [F.result(met, .true)]),
            F.match(.possiblyEligible, []),
            F.match(.notEligible, [F.result(failed, .false)]),
            F.match(.diagnosisMismatch, []),
            F.match(.areaMismatch, []),
        ]
        for match in matches {
            let card = TrialCardModel(trial: trial(), match: match)
            for text in [card.footer.text, card.accessibilitySuffix] {
                #expect(!text.contains("%"))
                #expect(!text.contains("Punkt"))
                #expect(!text.contains("0 von 0"))
            }
        }
    }

    @Test("Ort über PlaceLine.text; im Fuß nur bei „Möglicherweise passend“")
    func placeUsesPlaceLine() {
        let entry = trial()
        let nearest = F.match(.possiblyEligible, [F.result(open, .unknown)],
                              nearest: NearestSite(facility: "Klinik", city: "Stuttgart", km: 288))
        let card = TrialCardModel(trial: entry, match: nearest)
        #expect(card.place == PlaceLine.text(trial: entry, match: nearest))
        #expect(card.place == "Stuttgart · ca.\u{00A0}288\u{00A0}km")
        #expect(card.accessibilitySuffix.contains("Stuttgart, ca.\u{00A0}288\u{00A0}km"))

        let withoutHome = F.match(.possiblyEligible, [F.result(open, .unknown)])
        #expect(TrialCardModel(trial: entry, match: withoutHome).place == "1 Zentrum in Deutschland")

        let unlikely = TrialCardModel(trial: entry, match: F.match(.notEligible, [F.result(failed, .false)]))
        #expect(!unlikely.accessibilitySuffix.contains("Zentrum"))
    }

    @Test("Ohne Auswertung: kein Status, „Wird ausgewertet …“, kein Ort")
    func evaluating() {
        let card = TrialCardModel(trial: trial(), match: nil)
        #expect(card.section == nil)
        #expect(card.footer == .evaluating)
        #expect(card.place == nil)
        #expect(card.accessibilitySuffix == "TESTSTUDIE. Wird ausgewertet … Kurztext von KI erstellt.")
    }

    @Test("Titel, Kennung und KI-Merkmal aus TrialDisplay; englischer Rückfall ohne KI-Merkmal")
    func titleAndIdentifier() {
        let ai = TrialCardModel(trial: trial(), match: F.match(.eligible, [F.result(met, .true)]))
        #expect(ai.title == "Kurztitel der Studie")
        #expect(!ai.titleIsEnglish)
        #expect(ai.isAIText)
        #expect(ai.identifier == "TESTSTUDIE")
        #expect(ai.identifierLine == "TESTSTUDIE · NCT00000001")
        #expect(ai.section == .possible)
        #expect(ai.accessibilitySuffix.hasPrefix("TESTSTUDIE."))
        #expect(ai.accessibilitySuffix.hasSuffix("Kurztext von KI erstellt."))

        let english = TrialCardModel(trial: trial(acronym: nil, shortTitle: nil), match: F.match(.eligible, []))
        #expect(english.title == "Registry title")
        #expect(english.titleIsEnglish)
        #expect(!english.isAIText)
        #expect(english.identifier == "NCT00000001")
        #expect(english.identifierLine == "NCT00000001")
        #expect(!english.accessibilitySuffix.contains("KI"))

        let withoutTrial = TrialCardModel(trial: nil, match: F.match(.eligible, []))
        #expect(withoutTrial.nctId == "NCT00000001")
        #expect(withoutTrial.title == "Registry title")
        #expect(withoutTrial.titleIsEnglish)
        #expect(withoutTrial.topic == .allgemein)
    }

    @Test("COPERNICUS bei P1: deutscher Kurztitel mit KI-Merkmal, 6 Kriterien offen, Stuttgart · ca. 288 km")
    func copernicusP1() async throws {
        let model = try await F.exampleModel(in: directory)
        let trial = try #require(model.trial(for: F.copernicus))
        let match = try #require(model.match(for: F.copernicus))
        let card = TrialCardModel(trial: trial, match: match)
        #expect(card.isAIText)
        #expect(!card.titleIsEnglish)
        #expect(card.title == TrialDisplay.title(trial).text)
        #expect(card.identifier == "COPERNICUS")
        #expect(card.identifierLine == "COPERNICUS · \(F.copernicus)")
        #expect(card.topic == .lunge)
        #expect(card.section == .possible)
        #expect(card.footer == .openCount(6, partial: false))
        #expect(card.place == "Stuttgart · ca.\u{00A0}288\u{00A0}km")
        #expect(card.accessibilitySuffix
            == "COPERNICUS. Möglicherweise passend. 6 Kriterien offen. Stuttgart, ca.\u{00A0}288\u{00A0}km. Kurztext von KI erstellt.")
    }

    @Test("P1: jede Karte der Abschnitte „Wahrscheinlich nicht passend“ und „Anderer Krankheitsbereich“ hat einen Grund")
    func everyUnlikelyCardHasReason() async throws {
        let model = try await F.exampleModel(in: directory)
        let sections = model.sections
        try #require(!sections.unlikely.isEmpty && !sections.otherArea.isEmpty)
        for match in sections.unlikely + sections.otherArea {
            let card = TrialCardModel(trial: model.trial(for: match.nctId), match: match)
            guard case .reason(let reason) = card.footer else {
                Issue.record("Kein Grund bei \(match.nctId)")
                continue
            }
            #expect(!reason.isEmpty)
            #expect(!reason.contains("Ausschluss laut"))
        }
    }
}
