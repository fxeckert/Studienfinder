# Studienfinder iOS-App – Aufbau und Weg zur Einreichung (Entwurf v1)

Stand: 04.12.2026 · Abschnitte 3.3 und 3.5 aktualisiert am 06.12.2026 (UI-Umbau „Weg“, `docs/ui-weg-bauplan.md`)

Grundlage:
- Recherche durch vier Agenten mit je einem Gegenprüfer, bevorzugt aus Primärquellen. Die Rohdaten liegen in `docs/recherche/2026-12-04-app-store-recht-lizenzen-architektur.json`.
- Die Kernpunkte zu Apple und Anthropic habe ich selbst an den Originalseiten nachgeprüft.

Das ist keine Rechtsberatung. MDR, Heilmittelwerbegesetz (HWG), Rechtsform und Lizenzen sollten vor dem Start fachlich geprüft werden.

## 1. Grundsatz: kein Nutzer-Backend

Version 1 braucht **keine Konten und keinen Server, der Nutzer- oder Gerätezustand speichert**. Für die Einreichung ist das kein Nachteil:

- Demo-Zugangsdaten verlangt Apple nur bei Apps mit Login (2.1).
- Ohne Konten entfällt die Pflicht zur Kontolöschung (5.1.1(v)).

Einen Server mit Nutzerbezug würden nur Funktionen erzwingen, auf die v1 verzichtet:

| Funktion | Warum Server | v1-Lösung ohne Server |
|---|---|---|
| Echte Push-Mitteilungen | APNs adressiert Geräte nur über Tokens, die ein eigener Server speichert. Broadcast gibt es nur für Live Activities. | keine. Später optional eine lokale Erinnerung, ehrlich formuliert („Schauen Sie wieder rein“), nicht „neue Studie für Sie“. |
| Gerätewechsel, Sync | Ein eigener Server würde Gesundheitsdaten nach Art. 9 halten. iCloud ist für Gesundheitsdaten ausgeschlossen (Guideline 5.1.3(ii), DPLA 3.3.3 D). | verschlüsselter Export und Import mit Wiederherstellungscode, im Onboarding: „kein automatisches Backup“ |
| Feedback, Fehlermeldung | Formular braucht Endpunkt | „Fehler melden“ öffnet eine Mail-Vorlage ohne Profildaten |
| Nutzungsanalyse, Absturzberichte | eigenes SDK | nur Apple-Bordmittel: App Analytics, Xcode Organizer, beide mit Opt-in |

Ein freiwilliges, Ende-zu-Ende-verschlüsseltes Konto bleibt als spätere Option offen. Die Architektur verbaut das nicht.

## 2. Gesamtbild

```
Pipeline (Python, Hetzner DE)                       Object Storage + EU-CDN               iPhone
ClinicalTrials.gov → Normalisierung → Diff        ┌─────────────────────────────┐    ┌──────────────────────────────┐
→ LLM-Strukturierung (nur Änderungen)        ───▶ │ manifest.json (Ed25519-sig.)│──▶ │ Katalog-Sync (prüft Signatur)│
→ Gates: Schema, Swift-CLI, Eval-Set, Diff-Check  │ packs/<hash>.json.gz        │    │ StudienfinderCore (Matching) │
→ signieren → veröffentlichen                     │ terminology/…, NOTICE       │    │ Profil (AES-GCM, Keychain)   │
                                                  └─────────────────────────────┘    └──────────────────────────────┘
                                                  keine Nutzerdaten, Logs aus/IP gekürzt
```

**Manifest:** Darin stehen
- `sequence` und `expires_at` als Schutz gegen Rollback
- Pakete mit Hash
- `app_status` (Notabschaltung) und `min_app_version`
- `notices[]` (Hinweisbanner)
- `suppressed_trials[]` (Sperrliste für gemeldete Fehlregeln)
- Lizenz- und Versionsangaben

Der Signierschlüssel liegt offline. Für den Fall, dass er verloren geht, ist eine Rotation per App-Update geplant.

**Nach Guideline 2.5.2/2.5.19:**
- Regelpakete bleiben reine Daten nach festem Schema; ausgewertet werden sie nur von der fest einkompilierten Engine.
- Notabschaltung, Sperrliste und Banner sind in der App sichtbar und in den Review Notes beschrieben. Keine versteckten Funktionen.

## 3. Die App

### 3.1 Technik

- **Sprache und Plattform:** Swift 6, SwiftUI, Mindestversion iOS 18, nur iPhone. Auf dem iPad läuft die App im Kompatibilitätsmodus.
- **Build:** mit Xcode 27.1 und iOS-27.1-SDK.
  - Damit wird die App auf dem iPhone Duo optimiert dargestellt.
  - Ab April 2027 sind Duo-Screenshots Pflicht.
  - Das Layout muss adaptiv sein, statt mit Bildschirmgrößen zu rechnen.
  - Installiert ist hier derzeit Xcode 27.0, ein Update ist nötig.
- **Bewusst ausgeschlossen:** Drittanbieter-SDKs, HealthKit, OCR, FHIR, SNOMED CT, iCloud. Die Architektur sieht HealthKit, OCR und FHIR später vor.

### 3.2 Module (Swift-Pakete)

| Paket | Inhalt |
|---|---|
| `StudienfinderCore` | Port von `engine.py`, nur Foundation, Begründungen als Reason-Codes. Läuft auch unter Linux und wird als `core-cli` zum Gate in der Pipeline. **Empfehlung:** Nach bestandener Konformitätsprüfung ist Swift die einzige produktive Engine; Python bleibt nur als Testorakel. So entstehen keine stillen Abweichungen zwischen zwei Implementierungen. |
| `Catalog` | Manifest laden, Signatur und Hashes prüfen, Diff-Download, Cache in `Library/Caches`, Start-Snapshot im App-Bundle (Daten aktualisieren sich sofort beim ersten Start; „Stand vom …“ ist überall sichtbar) |
| `Terminology` | Alpha-ID-SE-Suche (Diagnose in Laiensprache), ICD-10-GM-Hierarchie, ATC-GM, LOINC-Anzeigenamen, PLZ-Schwerpunkte (GeoNames) |
| `ProfileStore` | Profil als AES-GCM-Container. Schlüssel im Keychain (`WhenUnlockedThisDeviceOnly`), Dateischutz *complete*, Backup-Ausschluss bei jedem Speichern. Export und Import, „Alle Daten löschen“ durch Löschen des Schlüssels. |
| `ContactComposer` | Kontakt-Vorlage: Feldauswahl (Standard minimal), editierbare Vorschau, Versand über die Mail-App, Hinweis bei Sponsor-Adressen außerhalb der EU |
| `Features` / `DesignSystem` | Screens, zentraler Formulierungsleitfaden (keine Eignungs- oder Wirksamkeitsaussagen), Barrierefreiheit |

### 3.3 Screens v1 (Stand nach dem UI-Umbau „Weg“, 06.12.2026)

Die App ist freundlich, fast spielerisch, mit wenig Text pro Screen und flachen Illustrationen – in den Grenzen der Zweckbestimmung und der Leitplanken (`docs/ui-leitplanken.md`). Einzelheiten: Bauplan `docs/ui-weg-bauplan.md`, Abschnitte 4–6; Schnittstellen: `docs/ios-app-spec.md`.

Vier Tabs: **Mein Weg**, **Entdecken**, **Merkliste**, **Info**. Die Einstellungen öffnen sich über das Zahnrad auf „Mein Weg“ oder über „Info“.

1. **Onboarding** (drei Seiten, nicht überspringbar):
   - Zweck („Studien finden – Schritt für Schritt“, „Die Eignung prüft nur das Studienzentrum“)
   - „Gut zu wissen“: Vorauswahl statt Empfehlung, kein Medizinprodukt, nur ClinicalTrials.gov, Datenstand, KI-Aufbereitung mit Fehlerquote (rund 2 % schwere Fehler, ohne Tippen sichtbar), Arzt-Hinweis unter „Mehr erfahren“
   - „Ihre Daten“: Datenschutz und kein Backup; Auswahl eigenes Profil oder fiktives Beispielprofil. Das Beispiel dient auch Apples Review.
2. **Mein Weg** (ersetzt die Formularliste als Einstieg):
   - fünf Stationen: Über Sie, Erkrankung, Befunde, Therapien, Wohnort; Zielknoten „Bereit fürs Arztgespräch“
   - eine Frage pro Screen mit großen Antwortkarten, „Weiß nicht“ gleichwertig, „Später weiter“ jederzeit; abgeleitete Antworten werden auf dem Screen genannt (z. B. Stadium IV → metastasiert)
   - Fortschritt nur fürs Ausfüllen („n von 5 Stationen“), nie für Ergebnisse
   - alle Profilfelder bleiben über Steckbrief und „Alle Angaben“ erreichbar: Basisdaten, Wohnort aus der Ortsliste statt Standortberechtigung, geführte Angaben für NSCLC, Mammakarzinom und ALS, allgemeiner Pfad über eine kuratierte Diagnosenliste, Pflicht-Ausschlussfragen (Hirnmetastasen, HIV/Hepatitis, Schwangerschaft) als verneinte Diagnosen, Bestätigung der Vollständigkeit
3. **Entdecken:** in Abschnitten mit neutralem Kopf (Symbol, Text, Zahl).
   - „Möglicherweise passend“
   - „Wahrscheinlich nicht passend“, **sichtbar und mit Grund**
   - „Anderer Krankheitsbereich“, eingeklappt
   - Karten mit Organ-Piktogramm, deutschem Kurztitel (KI-markiert), Kennung, „n Kriterien offen“ bzw. Grund, Ort, Merken; innerhalb der Abschnitte nach Entfernung sortiert (Entscheidung E1), keine Ampel, kein Score

   Ganz ausgeblendet wird nur über den MeSH-Bereich aus dem Register, also deterministisch. Die Fehlerrate der LLM-Regeln bei der Grunderkrankung lag in Stufe 1 bei 8 %. Deren „passt nicht“ wird deshalb gezeigt statt versteckt.
4. **Studie:**
   - Kurztitel und Einzeiler mit Merkmal „Kurztext von KI erstellt“, Originaltext einen Tipp entfernt
   - drei gleich gewichtete Kacheln offen / erfüllt / nicht erfüllt, jeweils mit Symbol und Text; dahinter jedes Kriterium mit Originaltext und Begründung
   - „Können Sie beantworten“ (fehlende Angaben springen in die passende Frage, Selbstauskunft-Notizen) und „Klärt das Studienzentrum“
   - „Mehr erfahren“: Quelle mit NCT-Nummer, „Zuletzt im Register aktualisiert“ und Abrufdatum, Registerlink in Safari
   - „Fürs Arztgespräch merken“ und „Kontakt aufnehmen“
5. **Zentren:** nächstes rekrutierendes Zentrum mit Entfernung in km, Liste, Karte (MapKit) nur auf Wunsch.
6. **Kontakt-Vorlage** (siehe `ContactComposer`; nur mit eigenem Profil).
7. **Merkliste und Arztgespräch:** gemerkte Studien, „Fragen fürs Arztgespräch“ aus den offenen Kriterien, „Liste teilen oder drucken“ (persönliche Angaben nur mit Schalter; im Beispiel gesperrt), Checkliste „Bereit fürs Arztgespräch“.
8. **Einstellungen:** Export/Import, Alle Daten löschen, App-Sperre (Face ID/Code), Datenstand und Aktualisieren, im Beispiel „Anderes Beispiel ansehen“.
9. **Info:**
   - Methodik und Qualitätszahlen
   - Über die Daten, mit allen Änderungen gegenüber dem Register
   - Quellen und Lizenzen
   - Impressum, Datenschutz
   - Fehler melden

Jede Ergebnis- und Detailseite zeigt ohne Tippen das volle Pflicht-Banner („Die Eignung prüft nur das Studienzentrum“, Datenstand, „Von KI aufbereitet – maßgeblich ist der Originaltext“). Jeder Screen mit Beispielprofil trägt die FIKTIV-Leiste.

### 3.4 Härtung auf dem Gerät

- Eingabe: Tastaturen von Drittanbietern blockieren. Kopieren nur mit `localOnly` und Ablaufzeit.
- Sichtbarkeit: Bild im App-Umschalter verdecken, kein Spotlight, kein Handoff. Studien-IDs nicht in UserDefaults oder in der Zustandswiederherstellung ablegen.
- Warnung, wenn kein Gerätecode gesetzt ist. Verwaiste Keychain-Schlüssel nach einer Neuinstallation aufräumen.

### 3.5 Tests

- Konformitätssuite Python ↔ Swift als Release-Gate.
- Differentialtests über den ganzen Katalog: Beispielprofile mit beiden Engines.
- Sicherheitstests: Dateischutz, Backup-Flag, Signatur, Rollback.
- UI-Tests, Barrierefreiheit: VoiceOver, Dynamic Type, Sprach- und Schaltersteuerung. Für die ALS-Zielgruppe ist Barrierefreiheit Pflicht.
- Screenshot-Tests nach der Liste im Bauplan 12.3, mit Accessibility-Audit je Screen; Beispielmodus-Tests (FIKTIV-Leiste auf jedem Screen mit Profil- oder Studieninhalt, kein Kontakt, kein Teilen).
- Von Hand vor jedem Release: VoiceOver-Durchgang und Import einer Sicherung mit Code-Eingabe (Bauplan 11.4 Nr. 2 und 6).

## 4. Qualitäts-Gate vor dem Start

In Stufe 1 lieferten 2,0 % der Kriterien ein falsches sicheres Ergebnis (95-%-KI ≈ 1–4 %). Bei der Grunderkrankung waren es 3/36, bei der Vortherapie 2/55. Vor dem Store-Start gilt deshalb:

1. Prompt v2 und Regelformat v0.2 (siehe Stufe-1-Bericht), danach der Vollbestand über die Batch API (≈ 260–300 $).
2. **Fachliche Prüfung** durch eine Ärztin oder einen Arzt an einer neuen Stichprobe von ≈ 80 Studien. Das ergibt ≥ 300 Kriterien zu Grunderkrankung und Vortherapie, genug, um dort eine Fehlerrate unter 1 % zu belegen.
3. Bis dahin werden ungeprüfte „nein“-Urteile aus vollständig formalisierten Diagnose- und Therapieregeln zu „offen“ herabgestuft.

**Anthropic-Nutzungsrichtlinie** (gültig ab 12.11.2026, nachgeprüft):
- „Healthcare access: determining eligibility for … a treatment, service, or care program“ zählt zu den Hochrisikobereichen.
- Dann gelten zwei Pflichten: Eine qualifizierte Person prüft vor der Auslieferung, und Betroffene erfahren, dass KI beteiligt war.
- Ausgenommen ist das Anwenden fester Regeln, bei denen das Modell nichts über die Person beurteilt.
- Unser LLM übersetzt nur Kriterien, die Entscheidung je Patient trifft die deterministische Engine. Vieles spricht also dafür, dass die Pflichten nicht greifen; ausdrücklich geregelt ist der Fall aber nicht.
- Wir erfüllen beide Pflichten trotzdem praktisch: fachliche Prüfung der Regeln (Punkt 2) und sichtbarer KI-Hinweis.

## 5. Was Apple verlangt

| Punkt | Inhalt | Quelle |
|---|---|---|
| **Juristische Person** | 5.1.1(ix): Gesundheits-Apps „should be submitted by a legal entity … and not by an individual developer“. Dazu gehören ein Organization-Account, eine D-U-N-S-Nummer (kostenlos, ≈ 1 Woche), eine Domain mit Website und eine E-Mail-Adresse auf dieser Domain. Einzelunternehmen zählen als Individual. 99 USD pro Jahr; eine Gebührenbefreiung gibt es nur für anerkannte Gemeinnützige, nicht für Ein-Personen-Firmen. | Guidelines, Stand 16.10.2026; developer.apple.com/programs/enroll |
| **Medizinprodukt-Erklärung** | Pflicht bei der Kategorie Medical bzw. Health & Fitness oder bei „häufig“ medizinischen Inhalten in der Altersfreigabe. „No“ ist nur vertretbar mit dokumentierter Zweckbestimmung. Ob „No“ öffentlich angezeigt wird, ist nicht bestätigt; „Yes“ wird angezeigt. | App Store Connect Help „Declare Regulated Medical Device Status“ |
| **1.4.1 Medizin-Apps** | Strengere Prüfung. Arzt-Hinweis, Methodik offenlegen, keine Treffsicherheitsversprechen. | Guidelines |
| **2.5.19 (neu)** | keine versteckten oder undokumentierten Funktionen | Guidelines |
| **Datenschutz** | Datenschutz-URL (Pflichtfeld) und in der App verlinkt. „Keine Daten erfasst“ geht nur, wenn das CDN IP-Adressen nicht über die Auslieferung hinaus speichert, also Logs aus oder sofort gekürzt (Abweichung von der Architektur: dort stehen 7 Tage). | 5.1.1(i), App Privacy Details |
| **Privacy Manifest** | `PrivacyInfo.xcprivacy`: kein Tracking; Required-Reason-APIs, z. B. UserDefaults CA92.1, Datei-Zeitstempel C617.1, Speicherplatz E174.1 | seit 01.05.2024 Upload-Bedingung |
| **Verschlüsselung** | `ITSAppUsesNonExemptEncryption = NO`, weil nur Betriebssystem-Krypto genutzt wird (CryptoKit, Keychain, HTTPS). Den eigenen Exportcontainer vorher prüfen. Kein SQLCipher oder OpenSSL. | Export Compliance |
| **Altersfreigabe** | Behandlungsinformationen häufig ⇒ voraussichtlich **16+** | neues Altersstufensystem seit 2025 |
| **DSA-Händlerstatus** | Als Firma Trader: Adresse, Telefon und E-Mail stehen öffentlich auf der Produktseite. Möglicherweise sind Zahlungskontodaten nötig. | App Store Connect Help DSA |
| **Weitere Pflichtangaben** | Support-URL mit Kontakt und Impressum, Copyright, Erklärung zu Rechten an Inhalten Dritter, Screenshots mit fiktiven Profilen, Review Notes (≤ 4000 Byte: Zweck, keine Nutzerdaten, Methodik, Beispielprofil, Notabschaltung) | 2.1, 2.3 |
| **Technik** | Upload mit Xcode 26+/iOS-26-SDK (Pflicht seit 28.04.2026). Duo-Screenshots ab April 2027. `NSFaceIDUsageDescription` für die App-Sperre. IPv6-fähig. | Upcoming Requirements, News 05.10.2026 |
| **Erst-Download** | Bei Downloads beim ersten Start Größe nennen und fragen. Ein Snapshot im Bundle vermeidet das. | 4.2.3 |
| **Kontakte von Studienpersonal** | nur im Kontext von Studie bzw. Zentrum, keine durchsuchbare Personenliste (5.1.1(viii)). Information nach Art. 14 DSGVO. CT.gov verbietet Marketingnutzung der Adressen. | Guidelines, CT.gov Terms |

**Empfehlung:** vor der Ersteinreichung eine App-Review-Beratung über „Meet with Apple“ buchen.

## 6. Recht (Deutschland/EU)

- **Rechtsträger:** Eine UG oder GmbH erfüllt Apples Erwartung (5.1.1(ix)). Sie liefert die Geschäftsadresse für Impressum und DSA, trennt die Haftung vom Privatvermögen und fällt unter die neue Produkthaftung (gilt ab 09.12.2026).
- **Impressum** nach § 5 DDG bzw. § 18 MStV in der App und auf der Website.
- **Datenschutzerklärung** mit diesen Punkten:
  - CDN-Abrufe
  - lokales Profil
  - Mail-App
  - MapKit
  - Registerlinks in die USA
  - Bitte, keine Gesundheitsdaten an den Support zu schicken

  Dazu AV-Verträge mit Hetzner und dem CDN, ein Verzeichnis der Verarbeitungstätigkeiten und eine freiwillige DSFA. Ein Consent-Banner ist nicht nötig (§ 25 Abs. 2 TDDDG).
- **MDR:** Die Zweckbestimmung „Informations- und Vermittlungsdienst“ schriftlich festhalten.
  - Store-Texte, UI und KI-Texte müssen dazu passen.
  - Eine **Statusentscheidung des BfArM** nach § 6 Abs. 2 MPDG beantragen: etwa 3 Monate, Gebühr laut Recherche einige hundert Euro.
  - Fiele die App doch unter die MDR, wäre sie Klasse IIa oder höher. Das ist für das Projekt nicht machbar.
- **HWG:** neutrale Wiedergabe. Keine Hervorhebung, keine bezahlte Platzierung, keine Werbewörter in KI-Zusammenfassungen („neu“, „vielversprechend“, „kostenlose Behandlung“).
- **EU AI Act:** Kein Hochrisiko, wenn die App kein Medizinprodukt ist. KI-erzeugte Texte kennzeichnen (Art. 50, gilt seit 02.08.2026). Die KI-Kompetenz nach Art. 4 kurz dokumentieren.
- **BFSG:** voraussichtlich nicht anwendbar (kostenlos, kein Vertragsschluss). Barrierefreiheit trotzdem als Pflichtziel.
- **Marke:** Recherche zum App-Namen bei DPMA und EUIPO vor dem Start.

## 7. Lizenzen der ausgelieferten Daten

| Quelle | v1 | Pflichten |
|---|---|---|
| ClinicalTrials.gov | ja | Quelle nennen, Verarbeitungsdatum deutlich zeigen, Daten aktuell halten, alle Änderungen vollständig beschreiben (Seite „Über die Daten“), keine NLM-/NIH-Logos und keine Andeutung einer Billigung |
| ICD-10-GM, Alpha-ID-SE (BfArM) | ja | Downloadbedingungen akzeptieren (durch den Betreiber), Quellenvermerk wörtlich, Inhalte unverändert, eigene Laientexte getrennt |
| ICD-O-3 (dt., BfArM) | **nein**, bis das BfArM schriftlich zustimmt | Zweck „Patienten-App“ ist nicht eindeutig gedeckt. Histologie im Profil vorerst über ein eigenes Enum. |
| ATC | ja, **nur amtliche ATC-GM** (BfArM/WIdO), nicht der WHO-Index | Quellenvermerk in jeder maschinenlesbaren Kopie |
| LOINC | ja | Lizenzhinweis, Code immer mit LOINC-Namen, keine eigenen Übersetzungen |
| Orphanet/ORPHAcodes | ja | CC BY 4.0 mit Version und Änderungshinweis, KI-Hinweis von Orphanet |
| MeSH | ja, nur eigene deutsche Bereichsnamen | Quellenangabe NLM |
| SNOMED CT | **nein** | Die Affiliate-Lizenz verlangt Register und EULA und kollidiert mit anonymem, weltweitem Download |
| PLZ-Schwerpunkte | GeoNames (CC BY 4.0) | Attribution, Änderung („auf PLZ-Schwerpunkte reduziert“). Keine amtlichen Post-Daten, kein Geocoding über Apple in den Katalog. |
| Apple MapKit | ja | Rechtshinweise der Karte sichtbar lassen |

Neben dem Manifest liegt eine `NOTICE`-Datei auf dem CDN mit allen Vermerken und Versionen. Die App zeigt dieselben Angaben unter „Quellen & Lizenzen“. CC-BY-Daten werden zusätzlich frei und unverschlüsselt angeboten, wegen der DRM-Klausel.

## 8. Wer macht was

**Du (geht nicht ohne dich):**
- Rechtsträger wählen bzw. gründen.
- Apple-Organization-Account und D-U-N-S-Nummer beantragen.
- Domain, Website und E-Mail-Adresse auf der Domain einrichten.
- Hosting-Verträge mit AV-Vertrag abschließen.
- Lizenzbedingungen von BfArM und LOINC akzeptieren.
- BfArM-Antrag stellen (ich bereite ihn vor).
- Eine medizinische Fachkraft für das Qualitäts-Gate gewinnen.
- Kurze anwaltliche Durchsicht (MDR, HWG, Datenschutzerklärung, Impressum).
- Batch-Kosten freigeben.
- Upload und Einreichung mit deinem Account.

**Ich (Code und Entwürfe):**
- Regelformat v0.2 und Prompt v2
- Swift-Engine mit Konformitätssuite
- App komplett: UI, Speicherung, Katalog-Sync, Barrierefreiheit
- Veröffentlichungs-Pipeline mit Signatur, Notabschaltung und NOTICE
- Vollbestand und Eval
- Entwürfe für Website, Impressum, Datenschutzerklärung und Store-Texte
- Screenshots mit fiktiven Profilen, Review Notes
- Unterlagen für den BfArM-Antrag
- TestFlight-Build

**Reihenfolge** (das BfArM braucht am längsten und sollte deshalb früh starten):

1. Regelformat v0.2 und Prompt v2 festschreiben. Das muss vor dem Swift-Port passieren.
2. `StudienfinderCore` in Swift mit Konformitätssuite und `core-cli`.
3. App mit den 25 bereits strukturierten Studien, bis zur TestFlight-Reife.
4. Veröffentlichungs-Backend: signiertes Manifest, CDN, NOTICE.
5. Vollbestand per Batch, danach das Qualitäts-Gate mit Fachprüfung.
6. Store-Paket und Website. Parallel: Rechtsträger, Account, BfArM.
7. Externe TestFlight-Beta (Patientenorganisation, 2–3 Studienzentren), danach die Einreichung.

## 9. Offen oder nicht verifiziert

- Ob Apple bei einer frisch gegründeten UG nachfragt, ob sie Gesundheitsleistungen „anbietet“. In den Foren gibt es dazu Berichte, aber keine offizielle Aussage.
- Ob die Medizinprodukt-Angabe „No“ öffentlich angezeigt wird.
- Zahlungskontodaten für Trader bei einer Gratis-App.
- Export-Compliance des eigenen Exportcontainers.
- Genaue Gebühr der BfArM-Statusentscheidung.
- Logging-Optionen des CDN, z. B. bei Bunny.
- BGAppRefreshTask nach einem Zwangsbeenden: Laut Apple DTS startet die App erst wieder im Hintergrund, nachdem der Nutzer sie selbst geöffnet hat.
