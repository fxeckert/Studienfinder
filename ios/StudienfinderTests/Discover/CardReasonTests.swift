//  CardReasonTests.swift
//  StudienfinderTests
//
//  Kurzgrund der Studienkarte (Bauplan 6.3, 12.1): jede Zeile der Tabelle in Sie- und Ich-Form; `summaryDe` wörtlich;
//  kein „Ausschluss laut“, kein „Ihren“/„Ihrer“ in der Ich-Form, keine Prozente. Künstliche Kriterien.

import Testing
import StudienfinderCore
@testable import Studienfinder

@Suite("CardReason")
struct CardReasonTests {
    private typealias F = DiscoverFixtures

    private let diagnosis = F.criterion("d1", category: "primary_diagnosis", summary: "Nicht-kleinzelliges Lungenkarzinom")
    private let inclusion = F.criterion("i1", summary: "ECOG 0 oder 1")
    private let exclusion = F.criterion("e1", type: "exclusion", summary: "Frühere Therapie mit Osimertinib")
    private let other = F.criterion("i2", summary: "Messbare Erkrankung")

    private func texts(_ match: TrialMatch) -> (you: String?, me: String?) {
        let criteria = match.results.map(CriterionPresentation.init)
        return (CardReason.text(match: match, criteria: criteria, perspective: .you),
                CardReason.text(match: match, criteria: criteria, perspective: .me))
    }

    @Test("Grunderkrankung passt nicht, mit Diagnose-Kriterium")
    func diagnosisWithCriterion() {
        let match = F.match(.diagnosisMismatch, [F.result(inclusion, .true), F.result(diagnosis, .false)])
        let (you, me) = texts(match)
        #expect(you == "Sucht „Nicht-kleinzelliges Lungenkarzinom“ – passt laut Ihren Angaben wahrscheinlich nicht zu Ihrer Grunderkrankung.")
        #expect(me == "Sucht „Nicht-kleinzelliges Lungenkarzinom“ – passt laut meinen Angaben wahrscheinlich nicht zu meiner Grunderkrankung.")
    }

    @Test("Grunderkrankung passt nicht: verneinter Kern eines offenen Diagnose-Kriteriums zählt")
    func diagnosisCoreRefuted() {
        let match = F.match(.diagnosisMismatch, [F.result(diagnosis, .unknown, cause: .notFormalizable, core: .false)])
        #expect(texts(match).you?.hasPrefix("Sucht „Nicht-kleinzelliges Lungenkarzinom“") == true)
    }

    @Test("Grunderkrankung passt nicht, ohne Kriterium")
    func diagnosisWithoutCriterion() {
        let match = F.match(.diagnosisMismatch, [F.result(inclusion, .true)])
        let (you, me) = texts(match)
        #expect(you == "Die Grunderkrankung passt laut Ihren Angaben wahrscheinlich nicht.")
        #expect(me == "Die Grunderkrankung passt laut meinen Angaben wahrscheinlich nicht.")
    }

    @Test("Nicht passend, erstes nicht erfülltes Kriterium ist ein Einschluss")
    func inclusionNotMet() {
        let match = F.match(.notEligible, [F.result(other, .true), F.result(inclusion, .false)])
        let (you, me) = texts(match)
        #expect(you == "Einschlusskriterium laut Ihren Angaben nicht erfüllt: ECOG 0 oder 1")
        #expect(me == "Einschlusskriterium laut meinen Angaben nicht erfüllt: ECOG 0 oder 1")
    }

    @Test("Nicht passend, Ausschluss trifft zu (nie „Ausschluss“ allein)")
    func exclusionApplies() {
        let match = F.match(.notEligible, [F.result(exclusion, .false), F.result(other, .unknown)])
        let (you, me) = texts(match)
        #expect(you == "Ausschlusskriterium trifft laut Ihren Angaben zu: Frühere Therapie mit Osimertinib")
        #expect(me == "Ausschlusskriterium trifft laut meinen Angaben zu: Frühere Therapie mit Osimertinib")
    }

    @Test("Mehrere nicht erfüllte Kriterien: „ (+n weitere)“")
    func severalNotMet() {
        let match = F.match(.notEligible, [F.result(inclusion, .false), F.result(exclusion, .false), F.result(other, .false)])
        let (you, me) = texts(match)
        #expect(you == "Einschlusskriterium laut Ihren Angaben nicht erfüllt: ECOG 0 oder 1 (+2 weitere)")
        #expect(me == "Einschlusskriterium laut meinen Angaben nicht erfüllt: ECOG 0 oder 1 (+2 weitere)")
        let two = F.match(.notEligible, [F.result(exclusion, .false), F.result(other, .false)])
        #expect(texts(two).you == "Ausschlusskriterium trifft laut Ihren Angaben zu: Frühere Therapie mit Osimertinib (+1 weitere)")
    }

    @Test("Anderer Krankheitsbereich: in beiden Formen gleich")
    func otherArea() {
        let match = F.match(.areaMismatch, [F.result(inclusion, .true)])
        let (you, me) = texts(match)
        #expect(you == "Gehört laut Register zu einem anderen Krankheitsbereich.")
        #expect(me == you)
    }

    @Test("Möglicherweise passend: kein Kurzgrund")
    func possibleHasNoReason() {
        #expect(texts(F.match(.eligible, [F.result(inclusion, .true)])).you == nil)
        #expect(texts(F.match(.possiblyEligible, [F.result(inclusion, .unknown)])).me == nil)
    }

    @Test("Kein „Ausschluss laut“, kein Prozent; Ich-Form ohne „Ihren“/„Ihrer“")
    func forbiddenWording() {
        let matches = [
            F.match(.diagnosisMismatch, [F.result(diagnosis, .false)]),
            F.match(.diagnosisMismatch, []),
            F.match(.notEligible, [F.result(inclusion, .false)]),
            F.match(.notEligible, [F.result(exclusion, .false), F.result(inclusion, .false)]),
            F.match(.notEligible, []),
            F.match(.areaMismatch, []),
        ]
        for match in matches {
            let (you, me) = texts(match)
            #expect(you != nil, "Kein Kurzgrund für \(match.status)")
            #expect(me != nil, "Kein Kurzgrund (Ich-Form) für \(match.status)")
            for text in [you, me].compactMap(\.self) {
                #expect(!text.contains("Ausschluss laut"))
                #expect(!text.contains("%"))
                #expect(!text.contains("Punkte"))
            }
            if let meText = me {
                #expect(!meText.contains("Ihren"))
                #expect(!meText.contains("Ihrer"))
                #expect(!meText.contains(" Sie "))
            }
        }
    }
}
