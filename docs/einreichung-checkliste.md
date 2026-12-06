# Checkliste bis zur Einreichung bei Apple

Stand 06.12.2026 (nach dem UI-Umbau „Weg“). ✅ erledigt (Code/Entwurf im Repo) · ⬜ offen · 👤 nur durch dich möglich

## A. Rechtsträger und Konten (👤, zuerst starten – dauert am längsten)

- ⬜ 👤 Rechtsträger gründen (UG/GmbH) – Apple erwartet bei Gesundheits-Apps eine juristische Person (5.1.1(ix)).
- ⬜ 👤 D-U-N-S-Nummer beantragen (kostenlos, ≈ 1 Woche) → Apple Developer Program als **Organization** (99 USD/Jahr).
- ⬜ 👤 Domain, Website, E-Mail auf der Domain. Danach die Platzhalter ersetzen: Bundle-ID (`de.studienfinder.app`), `[domain]`, `[support@domain]` in App, Store-Texten und Website.
- ⬜ 👤 Markenrecherche „Studienfinder“ (DPMA, EUIPO).
- ⬜ 👤 Hosting: Object Storage + EU-CDN mit AV-Vertrag, Zugriffs-Logs aus bzw. IP-Kürzung (Voraussetzung für „Keine Daten erfasst“).

## B. Regulatorik und Recht

- ✅ Zweckbestimmung (Entwurf 0.2, ergänzt um KI-Kurztexte, Fragenfluss, Merkliste, Fragen fürs Arztgespräch, Teilen/Drucken und Reihenfolge nach Entfernung): `docs/regulatorik/zweckbestimmung.md` → ⬜ 👤 durch den Rechtsträger freigeben.
- ✅ BfArM-Statusanfrage (Entwurf, Funktionsbeschreibung und Anlage 2 auf dem Stand des Umbaus): `docs/regulatorik/bfarm-statusanfrage-entwurf.md` → ⬜ 👤 durch den Rechtsträger freigeben und absenden (≈ 3 Monate).
- ✅ Datenschutzerklärung (Entwurf), Impressum (Vorlage): `docs/store/` → ⬜ 👤 anwaltliche Durchsicht (MDR, HWG, DSGVO, Impressum).
- ⬜ 👤 Verzeichnis der Verarbeitungstätigkeiten, freiwillige DSFA (Vorlagen kann ich vorbereiten).
- ⬜ 👤 Lizenzbedingungen BfArM (ICD-10-GM, ATC-GM) akzeptieren, falls die App deren Daten ausliefert (v1: nur Codes und eigene Laientexte).

## C. Daten und Qualität

- ✅ Regelformat v0.2, Prompt v2, Migration, Engine-Tests (Python).
- ⬜ Prompt v2 an den 25 Studien testen (≈ 3–6 $) – **deine Freigabe nötig**.
- ⬜ Vollbestand per Batch API (≈ 260–300 $) – **deine Freigabe nötig**.
- ⬜ 👤 Ärztin/Arzt für das Qualitäts-Gate (≈ 80 Studien, Diagnose- und Therapieregeln); bis dahin bleibt die Herabstufung ungeprüfter „nein“-Urteile aktiv.
- ✅ Veröffentlichungsformat: signiertes Manifest, Pakete, NOTICE (`studienfinder publish`, Optionen in `backend/README.md`).
- ✅ Deutsche Kurztitel und Einzeiler für die 25 Studien des Start-Snapshots (KI-erstellt, `backend/data/display/texts_de.json`, `studienfinder texts check` ohne Befund, Agenten-Gegenprüfung in `backend/data/display/REVIEW.md`).
- ⬜ 👤 **Release-Tor:** Menschliche Durchsicht aller 25 Kurztexte gegen das Register durch eine benannte Person, festgehalten in `backend/data/display/REVIEW.md` (Name, Datum, je NCT „unverändert“ oder „geändert: …“; Bauplan 8.5 Nr. 4, Entscheidung E5 a). Ohne sie kein Store-Release mit Kurztexten; bei Änderungen danach `texts check` und Snapshot neu erzeugen.
- ✅ Zentrumsnamen mit Umlauten („Universität“ statt „Universitaet“; kuratierte Wortliste in `backend/studienfinder/places.py`), Start-Snapshot und Test-Fixture neu erzeugt.
- ⬜ Alters- und Geschlechtskriterien aus den Registerfeldern (S1/S2) tragen in den vorhandenen Regelpaketen noch den Platzhalter „Registry: …“. Neu strukturierte Studien bekommen „Minimum Age: …; Maximum Age: …“ bzw. „Sex: …“. Die App muss diese Kriterien über ID und Kategorie als „Angabe aus den Registerfeldern“ zeigen statt als Originaltext (Korrektur in der App offen).
- ⬜ 👤 Produktions-Signierschlüssel offline erzeugen; öffentlichen Schlüssel in `CatalogConfiguration` eintragen (der Entwicklungsschlüssel darf nicht in den Store-Build).

## D. App

- ✅ Swift-Engine (`ios/StudienfinderKit`): 100 % Konformität zur Python-Referenz (14.599 Fälle), adversarial geprüft.
- ✅ App-Screens, verschlüsselte Speicherung, Katalog, Kontakt-Vorlage, Barrierefreiheit; adversarial geprüft (Datenschutz, Formulierungen, App-Store-Regeln). Modul- und UI-Tests in `ios/StudienfinderTests` und `ios/StudienfinderUITests` (Abschnitt 8 in `docs/ios-app-spec.md`).
- ✅ UI-Umbau „Weg“ (`docs/ui-weg-bauplan.md`, Pakete P0–P4 und PI): vier Tabs (Mein Weg, Entdecken, Merkliste, Info), Fragenfluss, neutrale Kacheln statt Ampel, Merkliste mit Fragen fürs Arztgespräch, Screenshot- und Beispielmodus-Tests; Doku-Nachzug E6.
- ⬜ **Engine-Fix MAIN-IMAGE** vor den Store-Screenshots: NCT06302777 (Koronar-Register) steht beim Beispiel Lungenkrebs fälschlich unter „Möglicherweise passend“ (Bereichsfilter zählt jede aktive Begleiterkrankung; Python, Swift und `conformance/` gemeinsam; Bauplan 14.1 R1).
- ⬜ 👤 VoiceOver-Durchgang von Hand (Bauplan 11.4 Nr. 2): Onboarding → Weg starten → drei Fragen → Später weiter → Steckbrief → Entdecken → Studie → „Fürs Arztgespräch merken“ → Können Sie beantworten → Merkliste → Fragen fürs Arztgespräch → Teilen-Hinweis.
- ⬜ 👤 Import einer Sicherung mit Code-Eingabe von Hand testen, auch mit VoiceOver und Accessibility Inspector (beginnt im System-Dateidialog, daher kein UI-Test; Bauplan 11.4 Nr. 6).
- ✅ Test-Installation auf dem eigenen iPhone über das persönliche Team (Kennung `de.studienfinder.app.dev`, 7 Tage gültig; nur aus einer Kopie gebaut, Projektdatei unverändert).
- ✅ Ortsnamen deutsch und ohne Dubletten (Köln statt Cologne), Prüfung des Regelformats im Katalog, Archiv-Schutz gegen Entwicklungsschlüssel und Platzhalter (Test-Archive für TestFlight intern: `STUDIENFINDER_STORE_CHECK=WARN`).
- ⬜ PLZ-Suche für beliebige Orte: braucht eine PLZ-Tabelle (GeoNames, CC BY 4.0) – **deine Freigabe für den Download nötig**. Bis dahin: Orte der Studienzentren.
- ⬜ 👤 Xcode auf 27.1 aktualisieren (iPhone-Duo-Optimierung; installiert ist 27.0).
- ⬜ 👤 In Xcode: Team des Organisationskontos setzen (Signing & Capabilities), Bundle-ID an die Domain anpassen.
- ⬜ App-Icon final (derzeit generierter Entwurf).
- ⬜ CDN-Adresse (`baseURL`) eintragen, sobald das Hosting steht; bis dahin nur Start-Snapshot.
- ⬜ Direkt vor jedem Archiv: Start-Snapshot neu erzeugen (läuft 14 Tage nach Erzeugung ab) und die Fehlerquote im Onboarding/„Methodik“ („rund 2 % schwere Fehler“) an den aktuellen Qualitätsbericht anpassen.

## E. App Store Connect (👤 mit deinem Account)

- ✅ Texte, Altersfreigabe, Datenschutz-Etikett, Export-Compliance, Review Notes: `docs/store/app-store-connect.md`, `docs/store/review-notes.txt`.
- ⬜ 👤 App anlegen, Texte eintragen, DSA-Händlerangaben, Medizinprodukt-Erklärung „Nein“.
- ⬜ Screenshots mit fiktiven Profilen (6,9"; Duo ab April 2027), Reihenfolge in `docs/store/app-store-connect.md` Abschnitt 8. Entwürfe aus dem Simulator liegen in `docs/screenshots/ui-weg/` (6,3"); für den Store erst nach dem Engine-Fix MAIN-IMAGE und der Durchsicht der Kurztexte mit finalem Katalog neu aufnehmen.
- ⬜ 👤 Optional: „Meet with Apple“ – App-Review-Beratung vor der Ersteinreichung.
- ⬜ 👤 Archiv hochladen (Xcode › Product › Archive › Distribute), TestFlight intern.
- ⬜ 👤 Externe TestFlight-Beta (Patientenorganisation, 2–3 Studienzentren).
- ⬜ 👤 Zur Prüfung einreichen.
