# Web-Demo

Der Studienfinder im Browser, mit drei erfundenen Menschen und echten Studien: <https://fxeckert.github.io/Studienfinder/>

| Ordner | Inhalt |
|---|---|
| `engine/` | Swift-Engine der App als WebAssembly-Modul, `build.sh` zum Bauen, `engine.js` zum Laden, `check/` für die gemeinsamen Testfälle im Browser |
| `demo/` | Die Seite: TypeScript, React, Vite |

Die Ergebnisse berechnet die Engine beim Bauen, mit den Beispielprofilen der App und einem festen Stichtag. Jede Seite ist
fertiges HTML; JavaScript kommt nur auf den Beispielseiten und zum Nachrechnen dazu. Die Demo nimmt keine eigenen Angaben
entgegen, speichert nichts und lädt nichts von fremden Servern.

## Lokal starten

Nötig sind Node 24 oder neuer und das Modul der Engine, hier aus dem letzten Durchgang der Action „Web“:

```sh
gh run download --repo fxeckert/Studienfinder --name modul --dir web/demo/module
cd web/demo
npm ci
npm run build && npm run preview
```

| Befehl in `web/demo` | Zweck |
|---|---|
| `npm run dev` | Entwicklungsserver |
| `npm test` | Texte und Daten prüfen (nach `npm run build` oder `npm run compute`) |
| `npm run check -- chrome` | Fertige Seite im installierten Chrome prüfen: Barrierefreiheit, Bedienung, schmale Fenster, Datenschutz |
| `node ../engine/check/check.mjs module chrome` | Gemeinsame Testfälle aus `conformance/` im Browser |
| `node tools/images.ts chrome` | Symbole und Vorschaubild neu erzeugen |

Ohne `chrome` laufen die Prüfungen in Chromium, Firefox und WebKit (einmalig `npx playwright install`).

## Daten

`demo/data/trials.json` schreibt `demo/tools/refresh_trials.py`: Regeln und Kurzfassungen aus `backend/data/structured`, alles
andere frisch aus ClinicalTrials.gov. Studien, die keine Teilnehmenden mehr suchen, deren Kriterien sich geändert haben oder
deren Auswertung einen bekannten Fehler hat, fallen heraus; die Seite „So funktioniert es“ nennt sie mit Grund. Namen,
Telefonnummern und E-Mail-Adressen von Ansprechpersonen werden nicht übernommen. Studientitel bleiben englisch, bis die
deutschen Kurztitel durchgesehen sind (`docs/ui-weg-bauplan.md`, E5).

## Veröffentlichen

[`.github/workflows/web.yml`](../.github/workflows/web.yml) baut und prüft jede Änderung und veröffentlicht von `main` auf
GitHub Pages, außerdem jeden Montag mit frischen Registerdaten. Schlägt etwas fehl, bleibt der letzte Stand online.
