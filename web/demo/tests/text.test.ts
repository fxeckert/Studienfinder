//  Übernimmt die Fälle aus ios/StudienfinderTests/Trial/EngineTextFormatterTests.swift und prüft, was die Seite daraus macht.
import assert from "node:assert/strict";
import { test } from "node:test";
import { explain, germanReason, missingText } from "../tools/present/text.ts";

const same = (cases: [engine: string, shown: string][]) => cases.forEach(([engine, shown]) => assert.equal(germanReason(engine), shown));

test("Vergleichszeichen, Dezimalkomma, Einheiten und Normgrenzen wie in der App", () =>
  same([
    ["Alter 61 Jahre, gefordert ≥ 18 Jahre", "Alter 61 Jahre, gefordert mindestens 18 Jahre"],
    ["Alter 61 Jahre, gefordert ≤ 75 Jahre", "Alter 61 Jahre, gefordert höchstens 75 Jahre"],
    ["Alter 61 Jahre, gefordert > 18 Jahre", "Alter 61 Jahre, gefordert über 18 Jahre"],
    ["Alter 17 Jahre, gefordert < 18 Jahre", "Alter 17 Jahre, gefordert unter 18 Jahre"],
    ["Alter 61 Jahre, gefordert 18–75 Jahre", "Alter 61 Jahre, gefordert 18–75 Jahre"],
    ["Hämoglobin: 12.5 g/dL, gefordert ≥ 9 g/dL", "Hämoglobin: 12,5 g/dl, gefordert mindestens 9 g/dl"],
    ["ALT: 40 U/L = 1.00×ONG, gefordert ≤ 2.5 × ONG", "ALT: 40 U/l, das ist das 1,00-Fache der oberen Normgrenze, gefordert höchstens das 2,5-Fache der oberen Normgrenze"],
    ["Bilirubin: 3 mg/dL = 3.00×ONG, gefordert 1–2 × ONG", "Bilirubin: 3 mg/dl, das ist das 3,00-Fache der oberen Normgrenze, gefordert das 1- bis 2-Fache der oberen Normgrenze"],
    ["Neutrophile: 2 G/L = 1.25×UNG, gefordert ≥ 1 × UNG", "Neutrophile: 2 G/L, das ist das 1,25-Fache der unteren Normgrenze, gefordert mindestens das 1-Fache der unteren Normgrenze"],
    ["Hämoglobin: letzter Wert vom 2025-01-10 ist veraltet", "Hämoglobin: letzter Wert vom 10. Januar 2025 ist veraltet"],
    ["ECOG 1 ≈ Karnofsky 70–80, gefordert ≥ 70", "ECOG 1 entspricht etwa Karnofsky 70–80, gefordert mindestens 70"],
    ["PD-L1: Einheit % ≠ TPS", "PD-L1: Einheit % ungleich TPS"],
  ]));

test("Datum mit Punkten, Kennungen, Versionen und Zitate bleiben", () =>
  same(
    ["Stand: 04.12.2026", "NCT06667076", "Version 2.1.3", "Bedingung „RECIST 1.1“ nicht erfüllt", "Bedingung „≥ 2 Vortherapien“ offen", "Diagnose seit 2026-13-40"]
      .map((text) => [text, text]),
  ));

const egfr = { kind: "biomarker", label: "EGFR exon 19 deletion or exon 21 L858R mutation", marker: "EGFR" };

test("Biomarker: Name des Merkmals statt englischer Bezeichnung", () => {
  const shown = (reason: string, exclusion = false) => explain(`${egfr.label}: ${reason}`, egfr, exclusion, 61).text;
  assert.equal(shown("mutated (exon 19 deletion)"), "EGFR: Mutation nachgewiesen (Exon-19-Deletion).");
  assert.equal(shown("nicht getestet/keine Angabe"), "EGFR: nicht getestet oder nicht angegeben.");
  assert.equal(shown("Befund „wildtype“, gefordert „mutated“"), "EGFR: Befund „keine Mutation (Wildtyp)“, gefordert „Mutation nachgewiesen“.");
  assert.equal(shown("Befund „wildtype“, gefordert „mutated“", true), "EGFR: Befund „keine Mutation (Wildtyp)“; ausgeschlossen: „Mutation nachgewiesen“.");
  assert.equal(shown("Variante exon 20 insertion, gefordert exon 19 deletion"), "EGFR: Variante Exon-20-Insertion, gefordert Exon-19-Deletion.");
});

test("Der englische Name der Bedingung steht getrennt vom Satz", () => {
  assert.deepEqual(explain("„HIV infection“: nicht im Profil (Erkrankungen als vollständig bestätigt)", {}, true, 61), {
    name: "HIV infection", text: "Kommt in den Angaben nicht vor.", absent: true,
  });
  assert.deepEqual(explain("NICHT[„Brain metastases“: laut Profil ausgeschlossen]", {}, false, 61), {
    name: "Brain metastases", text: "In den Angaben ausdrücklich verneint.", absent: true,
  });
});

test("Alter: vollendete Jahre statt des gerundeten Werts der Engine", () =>
  assert.equal(explain("Alter 62 Jahre, gefordert ≥ 18 Jahre", {}, false, 61).text, "61 Jahre alt, gefordert mindestens 18 Jahre."));

test("Nierenwert eGFR und Tumormerkmal EGFR bleiben unterscheidbar", () => {
  assert.match(explain("eGFR: 82 mL/min/{1.73_m2}, gefordert < 30 mL/min/{1.73_m2}", {}, true, 61).text, /^eGFR: 82 ml\/min\/1,73 m²; ausgeschlossen: unter 30/);
  assert.equal(missingText(["eGFR (< 30 mL/min/{1.73_m2})", "Biomarker EGFR"]), "Es fehlt: Befund zu EGFR und Nierenwert eGFR.");
});

test("Fehlende Angaben werden zu einem Satz", () => {
  assert.equal(missingText(["Biomarker ALK"]), "Es fehlt: Befund zu ALK.");
  assert.equal(missingText(["Biomarker PD-L1", "Biomarker PD-L1 (Detailbefund)"]), "Es fehlt: Befund zu PD-L1.");
  assert.equal(missingText(["Kreatinin-Clearance (< 50 mL/min)", "QTc-Zeit (> 480 ms)"]), "Es fehlt: Kreatinin-Clearance und QTc-Zeit.");
  assert.equal(missingText([]), "Es fehlt eine Angabe.");
});
