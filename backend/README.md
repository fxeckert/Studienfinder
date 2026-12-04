# Backend – Datenpipeline (Prototyp Stufe 1)

Voraussetzung: [uv](https://docs.astral.sh/uv/) (installiert Python-Abhängigkeiten automatisch).

```bash
cd backend
uv sync
uv run studienfinder ingest      # ClinicalTrials.gov: rekrutierend + Standort DE → data/studienfinder.sqlite
uv run studienfinder stats       # Kennzahlen (Status pro Zentrum, Registernummern, Dubletten-Kandidaten)
uv run studienfinder sample      # geschichtete Stichprobe (25 Studien, fester Seed) → data/sample/
uv run studienfinder structure   # Kriterien per Claude strukturieren → data/structured/   (API-Key nötig)
uv run studienfinder evaluate    # Qualitätsmetriken, Kostenhochrechnung, Prüfbögen, Summe der manuellen Prüfung → data/evaluation/
uv run studienfinder match -v    # Matching-Demo mit fiktiven Testpatienten (fixtures/patients/)
uv run pytest                    # Tests der Matching-Logik
```

**Zugang zur Claude API:** am einfachsten einmalig `ant auth login` (Browser-Anmeldung an der Claude Console,
kein Key nötig). Alternativ `backend/.env` anlegen (Vorlage `.env.example`) mit `ANTHROPIC_API_KEY=...`; die Datei
ist git-ignoriert. Bitte nicht global in `~/.zshrc` exportieren – Claude Code würde sonst selbst diesen Key nutzen.

## Aufbau

| Modul | Aufgabe |
|---|---|
| `studienfinder/ingest/ctgov.py` | Download (Rohdaten mit Datum), Normalisierung, Status pro deutschem Zentrum |
| `studienfinder/ids.py` | Registernummern (NCT, EU CT, EudraCT, DRKS, UTN) formatbasiert erkennen → Dedup-Index |
| `studienfinder/store.py` | SQLite-Ablage (Schema PostgreSQL-kompatibel) |
| `studienfinder/rules_schema.py` | Regelformat v0.1.0 → `schema/criteria-rules.schema.json` + Validierung; union-freies LLM-Transportformat + Umwandlung |
| `studienfinder/terminology.py` | Analyt-Katalog (LOINC/UCUM, Umrechnung), Therapieklassen/ATC, Biomarker, ECOG↔KPS |
| `studienfinder/structuring/` | System-Prompt und Claude-Aufruf (Structured Outputs, Prompt Caching, Fallback) |
| `studienfinder/matching/engine.py` | Referenz-Engine (dreiwertige Logik) – Vorlage für die Swift-Implementierung |
| `studienfinder/evaluation/quality.py` | Wortgetreue, Abdeckung, Code-Plausibilität, Kosten; Summe der manuellen Prüfung |
| `studienfinder/evaluation/review_sheets.py` | Prüfbögen (Quelltext + Regeln) für die manuelle Prüfung nach `data/evaluation/manual-review-rubric.md` |

Im Repo versioniert sind Stichprobe, strukturierte Ergebnisse und Auswertungen (`data/sample`, `data/structured`,
`data/evaluation`); Rohdaten und Datenbank sind per `uv run studienfinder ingest` reproduzierbar.
