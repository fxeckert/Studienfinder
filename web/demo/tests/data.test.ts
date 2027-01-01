//  Prüft die Daten, die veröffentlicht werden. Braucht vorher: npm run compute
import assert from "node:assert/strict";
import fs from "node:fs";
import path from "node:path";
import { test } from "node:test";
import { ageOf, examples } from "../src/examples.ts";
import { distance, longDate, tidy } from "../src/format.ts";
import type { Result, Trial } from "../src/model.ts";

const root = path.resolve(import.meta.dirname, "..");
const read = (file: string) => fs.readFileSync(path.join(root, file), "utf8");
const catalog = JSON.parse(read("data/trials.json")) as { trials: { nct_id: string; overall_status: string; rules: { criteria: unknown[] } }[]; fehlen: { nct_id: string }[] };
const trials = JSON.parse(read("src/generated/trials.json")) as Record<string, Trial>;
const results = examples.map((example) => ({ example, result: JSON.parse(read(`src/generated/${example.slug}.json`)) as Result }));

test("Keine Kontaktdaten im Datenbestand", () => {
  const text = read("data/trials.json");
  // match statt doesNotMatch: Im Fehlerfall steht sonst die ganze Datei im Protokoll.
  assert.equal(text.match(/[\w.+-]+@[\w-]+\.\w+/)?.[0], undefined, "E-Mail-Adresse");
  assert.equal(text.match(/"\w*(contact|official|phone|email)\w*"/i)?.[0], undefined, "Kontaktfeld");
  assert.equal(text.match(/(\+49|\b0\d{2,5}[ /-]\d{4,})/)?.[0], undefined, "Telefonnummer");
});

test("Nur Studien, die Teilnehmende suchen, und keine zurückgehaltene", () => {
  for (const trial of catalog.trials) assert.equal(trial.overall_status, "RECRUITING", trial.nct_id);
  for (const { nct_id } of catalog.fehlen) assert.ok(!trials[nct_id], nct_id);
});

test("Jedes Beispiel bewertet jede Studie und jedes Kriterium mit einer Begründung", () => {
  for (const { example, result } of results) {
    assert.deepEqual(result.matches.map((m) => m.id).sort(), Object.keys(trials).sort(), example.slug);
    for (const match of result.matches) {
      for (const c of match.criteria) {
        assert.ok(trials[match.id]!.criteria[c.id], `${match.id} ${c.id}`);
        assert.match(c.reason, /\S.*\.$/, `${match.id} ${c.id}`);
        assert.equal(c.open !== null, c.outcome === "open", `${match.id} ${c.id}`);
      }
      if (match.section === "unlikely") assert.ok(match.reason, `${match.id} ohne Grund`);
      if (match.section === "possible") assert.ok(!match.criteria.some((c) => c.outcome === "notMet"), match.id);
    }
  }
});

test("Kein Rohtext der Engine auf der Seite", () => {
  for (const { result } of results)
    for (const c of result.matches.flatMap((m) => m.criteria))
      for (const text of [c.reason, ...c.details.map((d) => d.text)])
        assert.doesNotMatch(text, /[≤≥≈≠]|Profil|NICHT\[|ULN|LLN|\bONG\b|\bUNG\b|\[|_|\d\.\d|\bIhre?[mnrs]?\b/, text);
});

test("Alter und Anzeige", () => {
  assert.deepEqual(examples.map(ageOf), [61, 54, 58]);
  assert.equal(longDate("2027-01-01"), "1. Januar 2027");
  assert.equal(longDate("2026-10"), "Oktober 2026");
  assert.equal(distance(0), "unter 5 km");
  assert.equal(distance(288), "ca. 288 km");
  assert.equal(tidy("PD-L1: 10 %, 24. November, Frau A."), "PD-L1: 10\u00a0%, 24.\u00a0November, Frau\u00a0A.");
});
