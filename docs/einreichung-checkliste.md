# Checkliste bis zur Einreichung bei Apple

Stand 05.12.2026. ✅ erledigt (Code/Entwurf im Repo) · ⬜ offen · 👤 nur durch dich möglich

## A. Rechtsträger und Konten (👤, zuerst starten – dauert am längsten)

- ⬜ 👤 Rechtsträger gründen (UG/GmbH) – Apple erwartet bei Gesundheits-Apps eine juristische Person (5.1.1(ix)).
- ⬜ 👤 D-U-N-S-Nummer beantragen (kostenlos, ≈ 1 Woche) → Apple Developer Program als **Organization** (99 USD/Jahr).
- ⬜ 👤 Domain, Website, E-Mail auf der Domain. Danach die Platzhalter ersetzen: Bundle-ID (`de.studienfinder.app`), `[domain]`, `[support@domain]` in App, Store-Texten und Website.
- ⬜ 👤 Markenrecherche „Studienfinder“ (DPMA, EUIPO).
- ⬜ 👤 Hosting: Object Storage + EU-CDN mit AV-Vertrag, Zugriffs-Logs aus bzw. IP-Kürzung (Voraussetzung für „Keine Daten erfasst“).

## B. Regulatorik und Recht

- ✅ Zweckbestimmung (Entwurf): `docs/regulatorik/zweckbestimmung.md` → ⬜ 👤 freigeben.
- ✅ BfArM-Statusanfrage (Entwurf): `docs/regulatorik/bfarm-statusanfrage-entwurf.md` → ⬜ 👤 absenden (≈ 3 Monate).
- ✅ Datenschutzerklärung (Entwurf), Impressum (Vorlage): `docs/store/` → ⬜ 👤 anwaltliche Durchsicht (MDR, HWG, DSGVO, Impressum).
- ⬜ 👤 Verzeichnis der Verarbeitungstätigkeiten, freiwillige DSFA (Vorlagen kann ich vorbereiten).
- ⬜ 👤 Lizenzbedingungen BfArM (ICD-10-GM, ATC-GM) akzeptieren, falls die App deren Daten ausliefert (v1: nur Codes und eigene Laientexte).

## C. Daten und Qualität

- ✅ Regelformat v0.2, Prompt v2, Migration, Engine-Tests (Python).
- ⬜ Prompt v2 an den 25 Studien testen (≈ 3–6 $) – **deine Freigabe nötig**.
- ⬜ Vollbestand per Batch API (≈ 260–300 $) – **deine Freigabe nötig**.
- ⬜ 👤 Ärztin/Arzt für das Qualitäts-Gate (≈ 80 Studien, Diagnose- und Therapieregeln); bis dahin bleibt die Herabstufung ungeprüfter „nein“-Urteile aktiv.
- ✅ Veröffentlichungsformat: signiertes Manifest, Pakete, NOTICE (`studienfinder publish`).
- ⬜ 👤 Produktions-Signierschlüssel offline erzeugen; öffentlichen Schlüssel in `CatalogConfiguration` eintragen (der Entwicklungsschlüssel darf nicht in den Store-Build).

## D. App

- ⬜ Swift-Engine mit Konformitätssuite (läuft).
- ⬜ App-Screens, Speicherung, Katalog, Barrierefreiheit (läuft).
- ⬜ 👤 Xcode auf 27.1 aktualisieren (iPhone-Duo-Optimierung; installiert ist 27.0).
- ⬜ 👤 In Xcode: Team setzen (Signing & Capabilities), Bundle-ID an die Domain anpassen.
- ⬜ App-Icon final (derzeit generierter Entwurf).
- ⬜ CDN-Adresse (`baseURL`) eintragen, sobald das Hosting steht; bis dahin nur Start-Snapshot.

## E. App Store Connect (👤 mit deinem Account)

- ✅ Texte, Altersfreigabe, Datenschutz-Etikett, Export-Compliance, Review Notes: `docs/store/app-store-connect.md`, `docs/store/review-notes.txt`.
- ⬜ 👤 App anlegen, Texte eintragen, DSA-Händlerangaben, Medizinprodukt-Erklärung „Nein“.
- ⬜ Screenshots mit fiktiven Profilen (6,9"; Duo ab April 2027).
- ⬜ 👤 Optional: „Meet with Apple“ – App-Review-Beratung vor der Ersteinreichung.
- ⬜ 👤 Archiv hochladen (Xcode › Product › Archive › Distribute), TestFlight intern.
- ⬜ 👤 Externe TestFlight-Beta (Patientenorganisation, 2–3 Studienzentren).
- ⬜ 👤 Zur Prüfung einreichen.
