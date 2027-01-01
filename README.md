# Studienfinder

Patienten in Deutschland – vor allem in der Onkologie und bei seltenen Erkrankungen – finden passende,
**rekrutierende** klinische Studien. Das Patientenprofil verlässt nie das Gerät: Das Backend übersetzt die
öffentlichen Ein- und Ausschlusskriterien einmal per LLM in prüfbare Regeln, der Abgleich läuft auf dem iPhone.

| Ordner | Inhalt |
|---|---|
| `docs/architektur.md` | Architektur-Entwurf (Datenquellen, Dedup, Regelformat, Profil, Matching, Stack, Regulatorik) |
| `docs/stufe-1-bericht.md` | Ergebnisbericht Stufe 1 (Qualität der Strukturierung, Kosten, Risiken, Vorschlag Stufe 2) |
| `schema/` | Regelformat als JSON-Schema (gemeinsam für Backend und App) |
| `backend/` | Datenpipeline (Python): Ingest, LLM-Strukturierung, Matching-Referenzimplementierung |
| `ios/` | SwiftUI-App (ab Stufe 2) |
| `web/` | [Web-Demo](https://fxeckert.github.io/Studienfinder/) mit drei erfundenen Beispielen, gerechnet mit der Engine der App |

Schnellstart: siehe [`backend/README.md`](backend/README.md).
