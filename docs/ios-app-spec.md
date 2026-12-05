# Studienfinder iOS-App v1 – verbindliche Bauspezifikation

Grundlage: `docs/app-aufbau.md` (Architektur, Recht, Apple-Vorgaben). Dieses Dokument legt fest, **was gebaut wird, in welcher Datei und mit welcher Schnittstelle**, damit mehrere Entwickler parallel arbeiten können.

## 0. Rahmen

- Swift 6, strikte Nebenläufigkeit (null Warnungen), SwiftUI, iOS 18, nur iPhone, Hoch- und Querformat, adaptive Layouts (keine festen Bildschirmgrößen; das iPhone Duo mit großem Innenbildschirm muss sauber aussehen).
- Keine Drittanbieter-Abhängigkeiten. Kein HealthKit, kein iCloud, keine Analytics, kein Tracking, keine Standortberechtigung, keine Push-Mitteilungen.
- Sprache der Oberfläche: Deutsch, „Sie“, klar und ruhig. Texte direkt im Code (String Catalog wird automatisch erzeugt); zentrale Formulierungen in `DesignSystem/Wording.swift`.
- Projekt: `ios/Studienfinder.xcodeproj` (Ordner-synchronisiert: Dateien unter `ios/Studienfinder/` und `ios/StudienfinderUITests/` gehören automatisch zum Ziel, die Projektdatei muss nicht angefasst werden). Bundle-ID `de.studienfinder.app` (Platzhalter bis zur Domain).
- Pakete: `ios/StudienfinderKit` (Matching-Engine `StudienfinderCore`, Schnittstelle siehe Konformitäts-Port), `ios/StudienfinderAppKit` (Ziele `Catalog`, `ProfileStore`, `ContactComposer`, testbar mit `swift test` auf macOS).
- Alle Beispielprofile sind **fiktiv**. Keine echten Patientendaten, nirgends.

## 1. Formulierungsleitfaden (verbindlich, gilt für jeden Text)

Die App ist ein Informationswerkzeug, kein Medizinprodukt. Zweckbestimmung: „Vorauswahl öffentlich registrierter klinischer Studien anhand selbst eingegebener Angaben. Ob eine Teilnahme möglich und sinnvoll ist, entscheiden allein das Studienzentrum und Ihre Ärztin oder Ihr Arzt.“

- Nie: „Sie sind geeignet“, „passt zu Ihnen“, „empfohlen“, „beste Studie“, „Heilung“, „wirksam“, „Chance“, „neue Therapie für Sie“, Prozentwerte zur Eignung, Ranglisten-Sprache („Top 3“).
- Statusnamen genau so: „Möglicherweise passend“, „Wahrscheinlich nicht passend“ (mit Grund), „Anderer Krankheitsbereich“; „Kriterium erfüllt / nicht erfüllt / offen“ nur auf Kriterienebene und immer mit Begründung.
- Jede Ergebnis- und Detailseite trägt sichtbar: Datenstand („Stand: 04.12.2026“), „Von KI aufbereitet – maßgeblich ist der Originaltext“ und „Die Eignung prüft nur das Studienzentrum“.
- Status nie nur über Farbe: immer Symbol + Text (Barrierefreiheit).
- Fehlerhinweis: „Diese Aufbereitung kann Fehler enthalten. Sprechen Sie mit Ihrer Ärztin oder Ihrem Arzt.“

## 2. Module und Dateien

| Bereich | Ort | Inhalt |
|---|---|---|
| App-Gerüst | `ios/Studienfinder/App/` | `StudienfinderApp.swift` (@main), `AppModel.swift`, `RootView.swift`, `PrivacyShield.swift` |
| Design | `ios/Studienfinder/DesignSystem/` | `Wording.swift` (alle festen Texte, Leitfaden), `StatusBadge.swift`, `Theme.swift` |
| Onboarding | `ios/Studienfinder/Features/Onboarding/` | Zweck, Grenzen, Arzt-Hinweis, Datenschutz/kein Backup, Wahl eigenes Profil oder fiktives Beispiel |
| Profil | `ios/Studienfinder/Features/Profile/` | Profilübersicht, Basisdaten, Wohnort (Ortsliste), geführte Formulare NSCLC/Mammakarzinom/ALS, Diagnosen-Checkliste, Pflicht-Ausschlussfragen, Biomarker, Therapien, Laborwerte, Leistungsstatus, Vollständigkeitsbestätigung |
| Ergebnisse | `ios/Studienfinder/Features/Results/` | Ergebnisliste in drei Abschnitten, Studiendetail (Kriterien-Ampel, Originaltext, Selbstauskunft-Checkliste, Angabe ergänzen), Zentren (Liste, Entfernung, Karte auf Wunsch), Kontakt-Vorlage |
| Einstellungen/Info | `ios/Studienfinder/Features/Settings/`, `Features/Info/` | Export/Import, Alle Daten löschen, App-Sperre, Datenstand/Aktualisieren, Methodik, Über die Daten, Quellen & Lizenzen, Impressum/Datenschutz-Platzhalter, Fehler melden |
| Ressourcen | `ios/Studienfinder/Resources/` | `Assets.xcassets` (AppIcon, AccentColor), `PrivacyInfo.xcprivacy`, `Snapshot/` (Start-Release: `manifest.json`, `manifest.sig`, `NOTICE.txt` und die Paketdateien unter ihrem Hash-Namen `<sha256>.json.gz` – flach, weil synchronisierte Ordner Ressourcen flach ins Bundle kopieren; der Loader sucht Bundle-Dateien über den letzten Pfadteil von `path`), `ExampleProfiles/` (fiktive Beispiele) |
| UI-Tests | `ios/StudienfinderUITests/` | Smoke-Test Onboarding → Beispielprofil → Ergebnisse → Detail; Screenshots |

## 3. Schnittstellen der AppKit-Ziele

### 3.1 `Catalog`

```swift
public struct Manifest: Codable, Sendable { /* Felder exakt wie backend/studienfinder/publish.py (snake_case) */
  public let format: String; public let manifestVersion: Int; public let sequence: Int
  public let generatedAt: String; public let expiresAt: String; public let dataAsOf: String
  public let ruleSchemaVersion: String; public let packFormatVersion: Int; public let minAppVersion: String
  public let appStatus: AppStatus; public let notices: [Notice]; public let suppressedTrials: [SuppressedTrial]
  public let trialCount: Int; public let packs: [PackRef]; public let places: PlacesRef; public let noticeFile: FileRef
  public let sources: [Source]; public let keyId: String }
public struct AppStatus: Codable, Sendable { public let mode: String /* normal | degraded | disabled */; public let messageDe: String }
public struct Notice: Codable, Sendable, Identifiable { id, severity, titleDe, bodyDe, validUntil? }
public struct SuppressedTrial: Codable, Sendable { nctId, reasonDe }
public struct Place: Codable, Sendable, Identifiable, Hashable { name, lat, lon, zips: [String]; id = name }

public struct CatalogSnapshot: Sendable {
  public let manifest: Manifest
  public let trials: [TrialEntry]          // ohne gesperrte Studien (suppressed_trials)
  public let suppressed: [SuppressedTrial]
  public let places: [Place]
  public let noticeText: String
  public let source: Source                // .bundled | .cached | .downloaded
  public var dataAsOf: CalendarDate?; public var isExpired: Bool (expires_at < jetzt)
}

public enum CatalogError: Error, Sendable { case signatureInvalid, hashMismatch(String), rollback(current: Int, offered: Int), unsupportedFormat(String), appTooOld(required: String), network(String), corrupt(String) }

public struct CatalogConfiguration: Sendable {
  public var baseURL: URL?                 // nil = nur Start-Snapshot (bis die Domain feststeht)
  public var trustedPublicKeys: [String: Data]   // key_id → Ed25519-Rohschlüssel (32 Byte)
  public var appVersion: String
  public static let development: CatalogConfiguration // Entwicklungsschlüssel siehe unten
}

public actor CatalogStore {
  public init(configuration: CatalogConfiguration, bundle: Bundle = .main, cacheDirectory: URL? = nil /* Standard: Library/Caches/Catalog */)
  public func loadInitial() async throws -> CatalogSnapshot   // neuester gültiger Stand aus Cache oder Bundle; prüft Signatur + Hashes
  public func refresh() async throws -> CatalogSnapshot?      // lädt Manifest vom CDN, nur höhere sequence, nur geänderte Pakete; nil = nichts Neues / kein baseURL
}
public enum Gzip { public static func decompress(_ data: Data) throws -> Data }  // Compression-Framework (Deflate) + gzip-Header/CRC32/ISIZE
public enum ManifestVerifier { public static func verify(manifest: Data, signatureBase64: String, keys: [String: Data]) throws -> Manifest }
```

Regeln: Signatur über die exakten Bytes von `manifest.json` (CryptoKit `Curve25519.Signing.PublicKey`). `sequence` muss größer sein als die des aktuell genutzten Stands (Rollback-Schutz; im Cache den höchsten akzeptierten Wert merken). Jede Paketdatei per SHA-256 prüfen. `min_app_version` > App-Version → `appTooOld`. Unbekanntes `format`/`manifest_version` → `unsupportedFormat`. Ein einzelnes defektes Paket darf nicht den ganzen Katalog verwerfen: Studien daraus fehlen, Fehler wird gemeldet. Netzwerk nur über `URLSession` mit `ephemeral`-Konfiguration, ohne Cookies, ohne Nutzer-/Profildaten in Anfragen.

Entwicklungsschlüssel (nur für Entwicklung/TestFlight; vor dem Store-Release durch den Produktionsschlüssel ersetzen): `key_id = cffc6e50eb114e7a`, öffentlicher Schlüssel Base64 `lUazFXr+yMhamz5EC0yYwfRKYrFeRwLdwhVfIjxBgVU=`.

### 3.2 `ProfileStore`

```swift
public protocol KeyStore: Sendable { func loadKey() throws -> Data?; func saveKey(_ key: Data) throws; func deleteKey() throws }
public struct KeychainKeyStore: KeyStore { public init(service: String = "de.studienfinder.profile-key") }
  // kSecClassGenericPassword, kSecAttrAccessibleWhenUnlockedThisDeviceOnly, kSecAttrSynchronizable = false
public final class InMemoryKeyStore: KeyStore, @unchecked Sendable { public init() }   // für Tests

public actor ProfileStore {
  public init(directory: URL? = nil /* Standard: Application Support/Profile */, keyStore: any KeyStore = KeychainKeyStore())
  public func load() throws -> StoredState?          // nil = noch kein Profil
  public func save(_ state: StoredState) throws      // AES-GCM, atomar, FileProtectionType.complete, isExcludedFromBackup = true bei JEDEM Speichern
  public func deleteAll() throws                     // Datei löschen + Schlüssel löschen
  public func exportEncrypted() throws -> (file: Data, recoveryCode: String)  // eigener Zufallsschlüssel, Code = 26 Zeichen Base32 in 4er-Gruppen
  public func importEncrypted(_ file: Data, recoveryCode: String) throws -> StoredState
  public static func cleanUpOrphanedKeyIfFirstLaunch(defaults: UserDefaults, keyStore: any KeyStore) // nach Neuinstallation verwaisten Keychain-Schlüssel entfernen
}
public struct StoredState: Codable, Sendable, Equatable {
  public var profile: Profile
  public var isExample: Bool
  public var selfAssessment: [String: [String: Bool]]   // nctId → criterionId → Antwort (Selbstauskunft-Checkliste)
  public var placeName: String?                         // gewählter Wohnort (Ortsliste)
  public var updatedAt: Date
}
public enum ProfileStoreError: Error { case corrupt, wrongRecoveryCode, unsupportedVersion }
```

Container-Format: `{"v":1,"nonce":..,"ciphertext":..,"tag":..}` oder CryptoKit `SealedBox.combined` mit Versionsbyte davor; Klartext = JSON von `StoredState` (Profil im snake_case-Format von `StudienfinderJSON`). Exportdatei-Endung `.studienfinder`.

### 3.3 `ContactComposer`

```swift
public enum ContactField: String, CaseIterable, Sendable { case age, sex, diagnosis, stage, biomarkers, priorTherapies, performanceStatus, openCriteria, place }
public struct ContactDraft: Sendable, Equatable { public var recipient: String?; public var subject: String; public var body: String }
public enum ContactComposer {
  public static let defaultFields: Set<ContactField>   // minimal: diagnosis, openCriteria
  public static func draft(trial: TrialEntry, match: TrialMatch, profile: Profile, placeName: String?, fields: Set<ContactField>, site: Site?) -> ContactDraft
  public static func mailtoURL(_ draft: ContactDraft) -> URL?
  public static func isLikelyOutsideEU(email: String) -> Bool  // Heuristik über TLD (.com/.us/… vs. EU-ccTLDs), nur für einen Hinweis
}
```

Text: höflich, sachlich, nennt NCT-Nummer und Titel, fragt nach Teilnahmemöglichkeit, listet nur die gewählten Felder, nennt offene Kriterien als Fragen, endet mit „Diese Nachricht wurde mit der App Studienfinder vorbereitet; die Angaben stammen von mir selbst.“ Keine Diagnosen-Codes im Text, nur Klartext. Der Nutzer sieht und bearbeitet den Text vor dem Senden; Versand über die Mail-App (`mailto:` bzw. `MFMailComposeViewController` falls verfügbar).

## 4. App-Gerüst (`AppModel`)

```swift
@MainActor @Observable final class AppModel {
  var phase: Phase                       // .loading, .onboarding, .ready, .disabled(message), .failed(message)
  var state: StoredState?                // Profil + Selbstauskunft
  var catalog: CatalogSnapshot?
  var matches: [TrialMatch]              // gerankt (MatchingEngine.rank)
  var refDate: CalendarDate              // heute
  var place: Place?                      // aus catalog.places per state.placeName
  func start() async                     // Katalog + Profil laden, Phase setzen
  func completeOnboarding(useExample: Bool) async
  func update(_ mutate: (inout Profile) -> Void) async   // ändert Profil, speichert, rechnet neu
  func setPlace(_ place: Place?) async
  func setSelfAssessment(nctId: String, criterionId: String, answer: Bool?) async
  func refreshCatalog() async            // Pull-to-refresh in Einstellungen
  func deleteAllData() async             // ProfileStore.deleteAll, zurück zum Onboarding
  func match(for nctId: String) -> TrialMatch?; func trial(for nctId: String) -> TrialEntry?
  var sections: (possible: [TrialMatch], unlikely: [TrialMatch], otherArea: [TrialMatch])
}
```

Das Profil-`home` wird aus dem gewählten Ort gesetzt (`Home(city:lat:lon)`), damit die Engine die Entfernung zum nächsten Zentrum berechnet. Die Engine läuft im Hintergrund (`Task.detached` mit `Sendable`-Werten), die UI bleibt flüssig. Gesperrte Studien (`suppressed_trials`) erscheinen nicht in den Ergebnissen, aber in „Über die Daten“ mit Grund.

## 5. Screens (Kurzfassung, Details in `docs/app-aufbau.md` 3.3)

1. **Onboarding** (4 Seiten + Wahl): Zweck; Grenzen (nur ClinicalTrials.gov, Datenstand, KI-Aufbereitung mit Fehlerquote aus Stufe 1: rund 2 % der Kriterien mit schwerem Fehler – deshalb „wahrscheinlich nicht passend“ sichtbar statt versteckt); Arzt-Hinweis; Datenschutz („Ihr Profil bleibt auf diesem iPhone, verschlüsselt. Es gibt kein automatisches Backup. Sichern Sie es bei Bedarf über Export.“); Wahl „Eigenes Profil anlegen“ / „Fiktives Beispielprofil ansehen“ (drei Beispiele: Lungenkrebs/EGFR, Brustkrebs/HR+, ALS – aus `backend/fixtures/patients`, klar als FIKTIV markiert). Bestätigung „Ich habe verstanden“ vor dem Start.
2. **Profil**: Abschnitte mit Vollständigkeitsanzeige; geführte Formulare pro Indikation (NSCLC: Histologie, Stadium, metastasiert/Hirnmetastasen, EGFR/ALK/ROS1/KRAS/PD-L1, Vortherapien als Linien; Mammakarzinom: HR/HER2 inkl. HER2-low, Stadium, BRCA, Vortherapien CDK4/6, endokrin, Chemo; ALS: Beginn, ALSFRS-R, Riluzol/Edaravon, PEG/Beatmung); allgemeiner Pfad über eine kuratierte Diagnosenliste mit eigenen laienverständlichen Namen und ICD-10-GM-Codes (keine BfArM-Texte kopieren); Pflichtfragen Hirnmetastasen, HIV, Hepatitis B/C, Schwangerschaft/Stillzeit als Ja/Nein/Weiß nicht (Nein = verneinte Diagnose `verification: "refuted"`); Laborwerte mit Einheit und Datum; ECOG; Abschluss „Meine Diagnosen und Therapien sind vollständig“ (setzt `completeness`).
3. **Ergebnisse**: drei Abschnitte, Zähler, Zeile = Titel (Originalsprache), NCT-Nummer, Status mit Symbol, „x von y Kriterien erfüllt, z offen“, nächstes Zentrum mit km; leere Zustände; Hinweisbanner aus `notices`; Kopfzeile mit Datenstand und KI-Hinweis.
4. **Studiendetail**: Status + Begründung (`relevanceNote`, entscheidende Kriterien); Kohorte (Label aus Katalog); Kriterien gruppiert nach erfüllt/nicht erfüllt/offen mit `summaryDe`, aufklappbar Originaltext (Englisch, „Originaltext aus dem Register“) und Begründungen der Bedingungen; „Angabe ergänzen“ für `missing` → springt ins passende Profilformular; Selbstauskunft-Checkliste (`patientQuestionDe`) mit Ja/Nein/Weiß nicht, nur lokal gespeichert; Abschnitt Quelle: NCT-Nummer, „Last Update Posted“, Abrufdatum, Link „Im Register öffnen“ (Safari, `https://clinicaltrials.gov/study/<NCT>`); Kurzbeschreibung (Englisch) einklappbar.
5. **Zentren**: rekrutierende deutsche Zentren sortiert nach Entfernung (wenn Wohnort gewählt), Kontakte (Telefon/Mail als Links), Karte (MapKit) erst nach Tippen auf „Karte anzeigen“ (Hinweis: Kartenkacheln lädt Apple).
6. **Kontakt-Vorlage**: Feldauswahl (Standard minimal), editierbare Vorschau, Senden über Mail-App, Hinweis bei Adressen außerhalb der EU.
7. **Einstellungen**: Export (Share Sheet, Wiederherstellungscode groß anzeigen, Hinweis: ohne Code nicht lesbar), Import (Dateiauswahl + Code), Alle Daten löschen (Bestätigung), App-Sperre (Face ID/Code über LocalAuthentication, Standard aus), Datenstand, „Daten aktualisieren“ (nur wenn `baseURL` gesetzt, sonst Hinweis „Aktualisierung folgt mit dem nächsten App-Update“), Warnung wenn kein Gerätecode gesetzt (`LAContext.canEvaluatePolicy(.deviceOwnerAuthentication)`).
8. **Info**: Methodik und Qualitätszahlen (Stufe 1: 25 Studien, 394 Kriterien, 81,5 % korrekt, 2,0 % schwere Fehler, κ 0,65; Regeln ungeprüft → „nein“ bei Diagnose/Vortherapie nur „offen“); Über die Daten (Änderungen gegenüber dem Register, gesperrte Studien); Quellen & Lizenzen (`NOTICE.txt` aus dem Katalog); Impressum und Datenschutzerklärung als klar markierte Platzhalter (`[Rechtsträger eintragen]`); Fehler melden (Mail-Vorlage ohne Profildaten an Platzhalteradresse `[support@domain]`).

## 6. Härtung und Datenschutz

- `PrivacyShield`: bei `scenePhase != .active` den Inhalt mit einer neutralen Fläche verdecken (App-Umschalter-Bild).
- Keine Studien-IDs oder Gesundheitsdaten in `UserDefaults`, `@SceneStorage`, `NSUserActivity`, Spotlight, Handoff, Logs (`os.Logger` nur mit `.private` für Inhalte, besser gar nicht). `UserDefaults` nur für Flags (Onboarding gesehen, App-Sperre an).
- Drittanbieter-Tastaturen blockieren (`UIApplicationDelegate.application(_:shouldAllowExtensionPointIdentifier:)` → `.keyboard` = false) über `@UIApplicationDelegateAdaptor`.
- Kopieren nur über `UIPasteboard.general.setItems(_:options: [.localOnly: true, .expirationDate: …])` (falls Kopierfunktion angeboten wird).
- App-Sperre: beim Wechsel in den Vordergrund erneut entsperren.
- `PrivacyInfo.xcprivacy`: `NSPrivacyTracking` false, keine Tracking-Domains, `NSPrivacyCollectedDataTypes` leer, Required-Reason-APIs: UserDefaults `CA92.1`, File Timestamp `C617.1`, Disk Space `E174.1` (nur deklarieren, was genutzt wird).

## 7. Barrierefreiheit (Pflicht, ALS-Zielgruppe)

Dynamic Type bis zu den Accessibility-Größen ohne abgeschnittene Texte; VoiceOver-Labels für alle Symbole und Status; Trefferflächen ≥ 44 pt; keine reinen Wischgesten; Kontrast AA; Sprachsteuerung (sichtbare Beschriftungen = Labels); Reduce Motion respektieren.

## 8. Tests

- `swift test` in beiden Paketen (Catalog: Signatur gültig/manipuliert/fremder Schlüssel, Rollback, Hash-Fehler, defektes Paket, gzip; ProfileStore: Roundtrip, falscher Code, Löschen, Backup-Flag, Dateischutz-Attribut wo prüfbar; ContactComposer: Feldauswahl, keine nicht gewählten Daten im Text, mailto-Kodierung).
- UI-Smoke-Test im Simulator (iPhone 17 Pro): Onboarding → Beispielprofil Lungenkrebs → Ergebnisliste zeigt Abschnitte → Detail öffnet → Zurück.
