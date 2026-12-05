# Konformitätssuite Python ↔ Swift

Erzeugt mit `cd backend && uv run studienfinder conformance` aus der Referenz-Engine (`backend/studienfinder/matching/engine.py`).
Die Swift-Engine (`ios/StudienfinderKit`, Ziel `StudienfinderCore`) muss **alle** Fälle exakt reproduzieren,
einschließlich der deutschen Begründungstexte. Das ist das Release-Gate (`core-cli conformance`).

| Datei | Inhalt |
|---|---|
| `trials.json` | 25 Studien mit Regelpaket v0.2, genau wie im Release-Paket (`rules` = Regelpaket) |
| `profiles/*.json` | 61 fiktive Profile: 3 Fixtures, 18 gezielte Varianten, 40 deterministisch zufällige |
| `match-cases.json` | 1.600 Fälle (Profil × Studie, für die 3 Fixtures zusätzlich ohne Herabstufung) |
| `ranking-cases.json` | Reihenfolge nach `rank()` pro Profil |
| `criterion-cases.json` | jede Kriterienauswertung der pytest-Suite (Profil, Kriterium, Ergebnis) |
| `unit-cases.json` | Einzelfunktionen: ICD-Hierarchie, Stadien, Varianten, ATC-Klassen, Einheiten, Kleene-Logik |

Stichtag aller Fälle: 2026-12-04. Wahrheitswerte als `"true"`, `"false"`, `"unknown"`.
Alle Profile sind fiktiv; es gibt keine echten Patientendaten in diesem Repository.
