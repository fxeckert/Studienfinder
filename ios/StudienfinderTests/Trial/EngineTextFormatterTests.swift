//  EngineTextFormatterTests.swift
//  StudienfinderTests
//
//  Deutsche Lesefassung der Engine-Begründungen (Befund 9): je Vorlage aus `Evaluator` ein Paar Engine-Text →
//  angezeigter Text, dazu Schutzfälle (Datum mit Punkten, Kennungen, Text in „…“). Biomarker mit deutschem Befund
//  statt englischem Label (Befund 6). Angewendet wird an genau einer Stelle (`ConditionLine.displayReason`); das prüft
//  der letzte Test über `CriterionPresentation`. Nur erfundene Werte.

import Foundation
import Testing
import StudienfinderCore
@testable import Studienfinder

@Suite("EngineTextFormatter")
struct EngineTextFormatterTests {
    @Test("Alter: Vergleichszeichen in Worten", arguments: [
        ("Alter 61 Jahre, gefordert ≥ 18 Jahre", "Alter 61 Jahre, gefordert mindestens 18 Jahre"),
        ("Alter 61 Jahre, gefordert ≤ 75 Jahre", "Alter 61 Jahre, gefordert höchstens 75 Jahre"),
        ("Alter 61 Jahre, gefordert > 18 Jahre", "Alter 61 Jahre, gefordert über 18 Jahre"),
        ("Alter 17 Jahre, gefordert < 18 Jahre", "Alter 17 Jahre, gefordert unter 18 Jahre"),
        ("Alter 61 Jahre, gefordert 18–75 Jahre", "Alter 61 Jahre, gefordert 18–75 Jahre"),
    ])
    func age(engine: String, display: String) {
        #expect(EngineTextFormatter.german(engine) == display)
    }

    @Test("Labor absolut: Dezimalkomma und Vergleich")
    func labAbsolute() {
        #expect(EngineTextFormatter.german("Hämoglobin: 12.5 g/dL, gefordert ≥ 9 g/dL")
            == "Hämoglobin: 12,5 g/dL, gefordert mindestens 9 g/dL")
        #expect(EngineTextFormatter.german("Kreatinin: 0.9 mg/dL, gefordert ≤ 1.5 mg/dL")
            == "Kreatinin: 0,9 mg/dL, gefordert höchstens 1,5 mg/dL")
    }

    @Test("Vielfaches der oberen Normgrenze (×ONG)")
    func upperNormLimit() {
        #expect(EngineTextFormatter.german("ALT: 40 U/L = 1.00×ONG, gefordert ≤ 2.5 × ONG")
            == "ALT: 40 U/L, das ist das 1,00-Fache der oberen Normgrenze, gefordert höchstens das 2,5-Fache der oberen Normgrenze")
        #expect(EngineTextFormatter.german("Bilirubin: 3 mg/dL = 3.00×ONG, gefordert 1–2 × ONG")
            == "Bilirubin: 3 mg/dL, das ist das 3,00-Fache der oberen Normgrenze, gefordert das 1- bis 2-Fache der oberen Normgrenze")
    }

    @Test("Vielfaches der unteren Normgrenze (×UNG)")
    func lowerNormLimit() {
        #expect(EngineTextFormatter.german("Neutrophile: 2 G/L = 1.25×UNG, gefordert ≥ 1 × UNG")
            == "Neutrophile: 2 G/L, das ist das 1,25-Fache der unteren Normgrenze, gefordert mindestens das 1-Fache der unteren Normgrenze")
    }

    @Test("Normgrenze fehlt")
    func missingNormLimit() {
        #expect(EngineTextFormatter.german("ALT: Normgrenze fehlt für Vergleich ≤ 3 × ONG")
            == "ALT: Normgrenze fehlt für Vergleich höchstens das 3-Fache der oberen Normgrenze")
    }

    @Test("Veralteter Wert: ISO-Datum ausgeschrieben")
    func outdated() {
        #expect(EngineTextFormatter.german("Hämoglobin: letzter Wert vom 2025-01-10 ist veraltet")
            == "Hämoglobin: letzter Wert vom 10. Januar 2025 ist veraltet")
        #expect(EngineTextFormatter.german("Stand 2026-12-04") == "Stand 4. Dezember 2026")
    }

    @Test("ECOG und Karnofsky")
    func scores() {
        #expect(EngineTextFormatter.german("ECOG 1 ≈ Karnofsky 70–80, gefordert ≥ 70")
            == "ECOG 1 entspricht etwa Karnofsky 70–80, gefordert mindestens 70")
        #expect(EngineTextFormatter.german("Karnofsky 80 ≈ ECOG 1, gefordert ≤ 1")
            == "Karnofsky 80 entspricht etwa ECOG 1, gefordert höchstens 1")
        #expect(EngineTextFormatter.german("ECOG 1, gefordert ≤ 1") == "ECOG 1, gefordert höchstens 1")
    }

    @Test("Einheit ungleich")
    func unitMismatch() {
        #expect(EngineTextFormatter.german("PD-L1: Einheit % ≠ TPS") == "PD-L1: Einheit % ungleich TPS")
    }

    @Test("Schutzfälle: Datum mit Punkten, Kennungen, Versionen und Text in „…“ bleiben")
    func guards() {
        for text in [
            "Stand: 04.12.2026",
            "NCT06667076",
            "Version 2.1.3",
            "Bedingung „RECIST 1.1“ nicht erfüllt",
            "Bedingung „≥ 2 Vortherapien“ offen",
            "Diagnose seit 2026-13-40",
            "Kein Wert im Profil",
        ] {
            #expect(EngineTextFormatter.german(text) == text, "\(text)")
        }
    }

    @Test("Kein Vergleichszeichen bleibt in einem Engine-Text der Vorlagen")
    func noSymbolsLeft() {
        let samples = [
            "Alter 61 Jahre, gefordert ≥ 18 Jahre",
            "ALT: 40 U/L = 1.00×ONG, gefordert ≤ 2.5 × ONG",
            "ECOG 1 ≈ Karnofsky 70–80, gefordert ≥ 70",
        ]
        for sample in samples {
            let display = EngineTextFormatter.german(sample)
            #expect(!display.contains(where: { "≤≥≈≠×".contains($0) }), "\(display)")
        }
    }
}

@Suite("BiomarkerReasonText")
struct BiomarkerReasonTextTests {
    private let egfr = Condition(
        kind: "biomarker", label: "EGFR exon 19 deletion or exon 21 L858R mutation", marker: "EGFR", result: "mutated",
        variant: "exon 19 deletion|exon 21 L858R")
    private let label = "EGFR exon 19 deletion or exon 21 L858R mutation"

    @Test("Erfüllt: Markername statt englischem Label, Befund und Variante deutsch")
    func met() {
        #expect(BiomarkerReasonText.german("\(label): mutated (exon 19 deletion)", condition: egfr)
            == "EGFR: Mutation nachgewiesen (Exon-19-Deletion)")
        #expect(BiomarkerReasonText.german("\(label): mutated", condition: egfr) == "EGFR: Mutation nachgewiesen")
    }

    @Test("Nicht getestet")
    func notTested() {
        #expect(BiomarkerReasonText.german("\(label): nicht getestet/keine Angabe", condition: egfr)
            == "EGFR: nicht getestet oder keine Angabe")
    }

    @Test("Befund passt nicht oder ist nicht vergleichbar")
    func mismatch() {
        #expect(BiomarkerReasonText.german("\(label): Befund „wildtype“, gefordert „mutated“", condition: egfr)
            == "EGFR: Befund „keine Mutation (Wildtyp)“, gefordert „Mutation nachgewiesen“")
        #expect(BiomarkerReasonText.german("\(label): Befund „other“ nicht eindeutig vergleichbar mit „mutated“",
                                           condition: egfr)
            == "EGFR: Befund „anderer Befund“ nicht eindeutig vergleichbar mit „Mutation nachgewiesen“")
    }

    @Test("Varianten")
    func variants() {
        #expect(BiomarkerReasonText.german("\(label): Variante nicht angegeben (gefordert exon 19 deletion)",
                                           condition: egfr)
            == "EGFR: Variante nicht angegeben (gefordert: Exon-19-Deletion)")
        #expect(BiomarkerReasonText.german("\(label): Variante exon 20 insertion, gefordert exon 19 deletion",
                                           condition: egfr)
            == "EGFR: Variante Exon-20-Insertion, gefordert Exon-19-Deletion")
    }

    @Test("Ohne Label: Markername der Engine; andere Bedingungsarten und Hormonrezeptor bleiben")
    func untouched() {
        let plain = Condition(kind: "biomarker", marker: "ALK", result: "positive")
        #expect(BiomarkerReasonText.german("ALK: positive", condition: plain) == "ALK: positiv")
        #expect(BiomarkerReasonText.german("Hormonrezeptor positiv (ER/PR)", condition: plain)
            == "Hormonrezeptor positiv (ER/PR)")
        let age = Condition(kind: "age", comparator: "ge", value: 18, unit: "years")
        #expect(BiomarkerReasonText.german("Alter 61 Jahre, gefordert ≥ 18 Jahre", condition: age)
            == "Alter 61 Jahre, gefordert ≥ 18 Jahre")
    }

    @Test("Eine Stelle: ConditionLine.text über CriterionPresentation ist deutsch, auch verneint")
    func appliedOnceInPresentation() {
        let criterion = Criterion(id: "I3", type: "inclusion", summaryDe: "EGFR-Mutation", category: "biomarker",
                                  conditions: [egfr])
        let result = CriterionResult(
            criterion: criterion, met: .true, unknownCause: nil,
            conditions: [CondResult(value: .true, reason: "\(label): mutated (exon 19 deletion)")])
        let presentation = CriterionPresentation(result)
        #expect(presentation.conditions.map(\.text) == ["EGFR: Mutation nachgewiesen (Exon-19-Deletion)"])
        #expect(presentation.reasonText == "EGFR: Mutation nachgewiesen (Exon-19-Deletion)")

        let negated = ConditionLine.displayReason(raw: "NICHT[Alter 61 Jahre, gefordert ≥ 70 Jahre]", condition: nil)
        #expect(negated == "Verneinte Bedingung – Alter 61 Jahre, gefordert mindestens 70 Jahre")
    }
}
