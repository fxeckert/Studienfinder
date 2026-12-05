//  ResultSectionTitleTests.swift
//  StudienfinderTests
//
//  Statusnamen und neutrale Darstellung (Bauplan 2.4, 12.1, Leitplanken): Die Titel sind wörtlich
//  `Wording.Status.*`, Symbole und Farbe sind für alle drei Abschnitte gleich gewichtet, ohne Ampel.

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
        #expect(ResultSection.possible.systemImage == "doc.text.magnifyingglass")
        #expect(ResultSection.unlikely.systemImage == "minus.circle")
        #expect(ResultSection.otherArea.systemImage == "map")
        for section in ResultSection.allCases {
            #expect(!section.systemImage.contains("checkmark"))
            #expect(!section.systemImage.contains("xmark"))
        }
        #expect(ResultSection.possible.symbolKind == .lens)
        #expect(ResultSection.unlikely.symbolKind == .minus)
        #expect(ResultSection.otherArea.symbolKind == .map)
    }

    @Test("Eine Farbe für alle Abschnitte (ink), auch in Theme.Colors")
    func neutralColor() {
        let ink = PaletteContrastTests.hex(Palette.ink, mode: .light)
        for section in ResultSection.allCases {
            #expect(PaletteContrastTests.hex(section.color, mode: .light) == ink)
            #expect(PaletteContrastTests.hex(section.color, mode: .dark) == PaletteContrastTests.hex(Palette.ink, mode: .dark))
        }
        for met in [TV.true, .false, .unknown] {
            #expect(PaletteContrastTests.hex(CriterionBadge.color(for: met), mode: .light) == ink)
            #expect(!CriterionBadge.systemImage(for: met).contains("xmark"))
        }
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
