//  ResultSectionTitleTests.swift
//  StudienfinderTests
//
//  Statusnamen und neutrale Darstellung (Bauplan 2.4, 12.1, Leitplanken): Die Titel sind wörtlich
//  `Wording.Status.*`, die gezeichneten Symbole sind für alle drei Abschnitte gleich gewichtet, ohne Ampel.

import SwiftUI
import Testing
import StudienfinderCore
@testable import Studienfinder

@MainActor
@Suite("ResultSection: Statusnamen und neutrale Symbole")
struct ResultSectionTitleTests {
    @Test("Titel = Wording.Status, wörtlich")
    func titles() {
        #expect(ResultSection.possible.title == Wording.Status.possible)
        #expect(ResultSection.unlikely.title == Wording.Status.unlikely)
        #expect(ResultSection.otherArea.title == Wording.Status.otherArea)
        #expect(Wording.Status.possible == "Möglicherweise passend")
        #expect(Wording.Status.unlikely == "Wahrscheinlich nicht passend")
        #expect(Wording.Status.otherArea == "Anderer Krankheitsbereich")
    }

    @Test("Engine-Status → Abschnitt")
    func mapping() {
        #expect(ResultSection(.eligible) == .possible)
        #expect(ResultSection(.possiblyEligible) == .possible)
        #expect(ResultSection(.notEligible) == .unlikely)
        #expect(ResultSection(.diagnosisMismatch) == .unlikely)
        #expect(ResultSection(.areaMismatch) == .otherArea)
    }

    @Test("Neutrale Symbole statt Haken/Kreuz")
    func neutralSymbols() {
        #expect(ResultSection.possible.symbolKind == .lens)
        #expect(ResultSection.unlikely.symbolKind == .minus)
        #expect(ResultSection.otherArea.symbolKind == .map)
    }

    @Test("Kriterien: Kachelsymbol je Ergebnis (Haken, Minus, Fragezeichen am Dokument)")
    func neutralCriterionSymbols() {
        #expect(CriterionBadge.tileKind(for: .true) == .met)
        #expect(CriterionBadge.tileKind(for: .false) == .notMet)
        #expect(CriterionBadge.tileKind(for: .unknown) == .open)
    }

    @Test("Erklärung „Wahrscheinlich nicht passend“ nennt die Grunderkrankung")
    func unlikelyExplanation() {
        #expect(Wording.Status.unlikelyExplanation.contains("Grunderkrankung"))
        #expect(ResultSection.unlikely.explanation == Wording.Status.unlikelyExplanation)
    }

    @Test("Komponententexte: Abschnittskopf und Status-Chip")
    func componentTexts() {
        #expect(Wording.Components.sectionHeader(ResultSection.possible.title, count: 3)
            == "Möglicherweise passend, 3 Studien")
        #expect(Wording.Components.sectionHeader(ResultSection.unlikely.title, count: 1)
            == "Wahrscheinlich nicht passend, 1 Studie")
        #expect(Wording.Components.status(ResultSection.otherArea.title) == "Status: Anderer Krankheitsbereich")
    }
}
