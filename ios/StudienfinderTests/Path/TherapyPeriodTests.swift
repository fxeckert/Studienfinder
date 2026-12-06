//  TherapyPeriodTests.swift
//  StudienfinderTests
//
//  Schritt „Wann?“ im Hinzufügen-Ablauf (Korrekturrunde): Das Profil kennt kein „beendet, Ende unbekannt“, ohne
//  Enddatum wertet die Engine eine Behandlung als laufend. Der Ablauf speichert das nie still, sondern fragt nach
//  (`TherapyAddFlow.periodDecision`). Dazu der Listentext, der „läuft noch“ sichtbar macht.

import Foundation
import Testing
import StudienfinderCore
import ProfileStore
@testable import Studienfinder

@Suite("Behandlung hinzufügen: Zeitraum")
struct TherapyPeriodTests {
    private func line(ongoing: Bool, start: String? = nil, end: String? = nil) -> ProfileTherapyLine {
        var line = ProfileTherapyLine()
        line.toggleClass("chemotherapy")
        line.startDate = start
        line.setOngoing(ongoing)
        if !ongoing { line.endDate = end }
        return line
    }

    @Test("Weiter ohne „Läuft noch“ und ohne Ende fragt nach; mit Ende oder „Läuft noch“ geht es weiter")
    func continueDecision() {
        #expect(TherapyAddFlow.periodDecision(skipping: false, line: line(ongoing: false)) == .askOngoing)
        #expect(TherapyAddFlow.periodDecision(skipping: false, line: line(ongoing: false, start: "2025-03")) == .askOngoing)
        #expect(TherapyAddFlow.periodDecision(skipping: false, line: line(ongoing: false, end: "2025-09")) == .advance)
        #expect(TherapyAddFlow.periodDecision(skipping: false, line: line(ongoing: true)) == .advance)
    }

    @Test("Überspringen fragt nach, außer „Läuft noch“ ist gewählt; ein Ende allein genügt beim Überspringen nicht")
    func skipDecision() {
        #expect(TherapyAddFlow.periodDecision(skipping: true, line: line(ongoing: false)) == .askOngoing)
        // Überspringen verwirft die Daten: ohne „Läuft noch“ bliebe kein Ende übrig, also Rückfrage.
        #expect(TherapyAddFlow.periodDecision(skipping: true, line: line(ongoing: false, end: "2025-09")) == .askOngoing)
        #expect(TherapyAddFlow.periodDecision(skipping: true, line: line(ongoing: true, start: "2025-03")) == .advance)
    }

    @Test("Unentschiedenes Ende: weder „Läuft noch“ noch Enddatum")
    func undecidedEnd() {
        #expect(line(ongoing: false).hasUndecidedEnd)
        #expect(!line(ongoing: false, end: "2025-09").hasUndecidedEnd)
        #expect(!line(ongoing: true).hasUndecidedEnd)
        // Neue Zeile: noch nichts entschieden
        #expect(ProfileTherapyLine().hasUndecidedEnd)
    }

    @Test("Ohne Enddatum gespeichert gilt die Behandlung beim erneuten Laden als laufend; der Listentext sagt das")
    func roundTripShowsOngoing() {
        let saved = line(ongoing: false, start: "2025-03").makeTherapy()
        #expect(saved.endDate == nil)
        let reloaded = ProfileTherapyLine(therapy: saved)
        #expect(reloaded.isOngoing)
        #expect(reloaded.periodText == "seit 03/2025")
        #expect(line(ongoing: true).periodText == "läuft noch, Beginn unbekannt")
        #expect(line(ongoing: false, start: "2025-03", end: "2025-09").periodText == "03/2025 – 09/2025")
        #expect(line(ongoing: false, end: "2025-09").periodText == "Beginn unbekannt – 09/2025")
    }
}
