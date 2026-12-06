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
uv run studienfinder migrate     # Regelpakete und Testprofile auf das aktuelle Format heben
uv run studienfinder publish     # signiertes Release (Manifest, Pakete, Ortsliste, NOTICE) → dist/release/
uv run studienfinder texts check # deutsche Kurztexte prüfen (Lint, source_hash, Herkunft)
uv run studienfinder conformance # Konformitätsfälle für die Swift-Engine → ../conformance/
uv run pytest                    # Tests (Matching, Veröffentlichung, Kurztexte, Orte)
uv run ruff check .              # Lint (Dev-Abhängigkeit, Regeln in pyproject.toml)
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
| `studienfinder/places.py` | Orte (deutsche Namen, Koordinaten) und Zentrumsnamen; Umlaute nur über eine kuratierte Wortliste |
| `studienfinder/display_texts.py` | deutsche Kurztitel und Einzeiler: Format, `source_hash`, Lint (`FORBIDDEN_PATTERNS`), Gerüste |
| `studienfinder/publish.py` | Release-Format: signiertes Manifest (Ed25519), inhaltsadressierte Pakete, Ortsliste, NOTICE |
| `studienfinder/conformance.py` | Konformitätssuite Python ↔ Swift (`conformance/`) |

Im Repo versioniert sind Stichprobe, strukturierte Ergebnisse und Auswertungen (`data/sample`, `data/structured`,
`data/evaluation`); Rohdaten und Datenbank sind per `uv run studienfinder ingest` reproduzierbar.

## Release erzeugen (`publish`)

```bash
uv run studienfinder publish [--out DIR] [--key PEM] [--sequence N] [--generated-at ISO8601] \
    [--texts PATH | --no-texts] [--data-as-of JJJJ-MM-TT] [--shards 16]
```

| Option | Bedeutung |
|---|---|
| `--out` | Zielordner (Standard `dist/release`) |
| `--key` | privater Ed25519-Schlüssel als PEM (Standard: Entwicklungsschlüssel `secrets/dev-signing.key`) |
| `--sequence` | Release-Nummer (Standard: bisherige + 1; die App akzeptiert nur steigende Werte) |
| `--generated-at` | Erstellungszeitpunkt mit Zeitzone, z. B. `2026-12-04T23:58:47+00:00` (für reproduzierbare Fixtures) |
| `--texts` | deutsche Kurztexte (Standard `data/display/texts_de.json`); fehlt die Datei, ohne Kurztexte |
| `--no-texts` | ohne Kurztexte veröffentlichen; die App zeigt dann den Registertitel |
| `--data-as-of` | Datenstand (Standard: letzter Ingest-Lauf der Datenbank) |

Texte mit veraltetem `source_hash` oder Lint-Befund werden weggelassen und als Hinweis ausgegeben; das Release
bricht deshalb nicht ab.

**Achtung Schlüssel:** Fehlt die Schlüsseldatei, legt `publish` still einen **neuen** Schlüssel an, und die App
lehnt das Release ab. Vor dem Lauf prüfen, dass die Datei existiert (`test -f secrets/dev-signing.key`), und nach
dem Lauf, dass die Ausgabe „Schlüssel cffc6e50eb114e7a“ zeigt (`CatalogConfiguration.swift`). Den Inhalt von
`secrets/` nie ausgeben oder committen. Für den Store-Build gilt ein offline erzeugter Produktionsschlüssel.

## Deutsche Kurztexte (`texts`)

Quelle ist `data/display/texts_de.json` (Format und Regeln: `docs/ui-weg-bauplan.md` 8.2 und 8.5).

```bash
uv run studienfinder texts stub    # Gerüst mit aktuellem source_hash für jede Studie ohne Eintrag anlegen
uv run studienfinder texts check   # Lint, source_hash und Herkunft aller Einträge; Exit-Code ≠ 0 bei Befund
```

Beide Befehle nehmen `--texts PATH` für eine andere Datei. Leere Texte gelten als „fehlt“ und werden nicht
veröffentlicht. Vor einem Store-Release liest eine benannte Person alle Texte gegen das Register und hält das in
`data/display/REVIEW.md` fest (Release-Tor).

## Start-Snapshot erneuern

Der Start-Snapshot im App-Bundle und die Test-Fixture müssen byte-gleich sein (Ablauf: `docs/ui-weg-bauplan.md` 8.5
Schritt 5). Kurzform, aus `backend/`:

```bash
test -f secrets/dev-signing.key || echo "Schlüssel fehlt – abbrechen"
rm -rf dist/snapshot
uv run --offline studienfinder publish --out dist/snapshot --sequence 1 --generated-at 2026-12-04T23:58:47+00:00 \
    --texts data/display/texts_de.json --data-as-of 2026-12-04      # Ausgabe muss „Schlüssel cffc6e50eb114e7a“ zeigen
rm -rf ../ios/StudienfinderAppKit/Tests/CatalogTests/Fixtures/release
cp -R dist/snapshot ../ios/StudienfinderAppKit/Tests/CatalogTests/Fixtures/release
rm ../ios/Studienfinder/Resources/Snapshot/*.json.gz ../ios/Studienfinder/Resources/Snapshot/manifest.* ../ios/Studienfinder/Resources/Snapshot/NOTICE.txt
cp dist/snapshot/{manifest.json,manifest.sig,NOTICE.txt} dist/snapshot/packs/*.json.gz dist/snapshot/places/*.json.gz ../ios/Studienfinder/Resources/Snapshot/
uv run --offline studienfinder conformance
uv run --offline pytest; (cd ../ios/StudienfinderKit && swift test); (cd ../ios/StudienfinderAppKit && swift test)
```

Danach die Prüfsumme des Manifests in `data/display/REVIEW.md` nachtragen. Neue Paketnamen übernimmt Xcode über den
synchronisierten Ordner selbst.
