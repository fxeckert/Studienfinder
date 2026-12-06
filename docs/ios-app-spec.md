# Studienfinder iOS-App v1 – verbindliche Bauspezifikation

Grundlage: `docs/app-aufbau.md` (Architektur, Recht, Apple-Vorgaben). Dieses Dokument legt fest, **was gebaut wird, in welcher Datei und mit welcher Schnittstelle**, damit mehrere Entwickler parallel arbeiten können.

Stand 06.12.2026, nach dem UI-Umbau Richtung B „Weg“ (Commit `16258b6`). Einzelheiten des Umbaus – Screens, Komponenten, Texte, IDs, Tests – stehen im Bauplan `docs/ui-weg-bauplan.md`; für die Gestaltung gelten die Leitplanken `docs/ui-leitplanken.md`. Wo dieses Dokument knapp ist, gilt der Bauplan.

## 0. Rahmen

- Swift 6, strikte Nebenläufigkeit (null Warnungen), SwiftUI, iOS 18, nur iPhone, Hoch- und Querformat, adaptive Layouts (keine festen Bildschirmgrößen; das iPhone Duo mit großem Innenbildschirm muss sauber aussehen).
- Keine Drittanbieter-Abhängigkeiten. Kein HealthKit, kein iCloud, keine Analytics, kein Tracking, keine Standortberechtigung, keine Push-Mitteilungen.
- Sprache der Oberfläche: Deutsch, „Sie“, klar und ruhig. Texte direkt im Code (String Catalog wird automatisch erzeugt); zentrale Formulierungen in `DesignSystem/Wording.swift`.
- Projekt: `ios/Studienfinder.xcodeproj` (Ordner-synchronisiert: Dateien unter `ios/Studienfinder/`, `ios/StudienfinderTests/` und `ios/StudienfinderUITests/` gehören automatisch zum jeweiligen Ziel, die Projektdatei muss nicht angefasst werden). Bundle-ID `de.studienfinder.app` (Platzhalter bis zur Domain).
- Pakete: `ios/StudienfinderKit` (Matching-Engine `StudienfinderCore`, Schnittstelle siehe Konformitäts-Port), `ios/StudienfinderAppKit` (Ziele `Catalog`, `ProfileStore`, `ContactComposer`, testbar mit `swift test` auf macOS).
- Alle Beispielprofile sind **fiktiv**. Keine echten Patientendaten, nirgends.

## 1. Formulierungsleitfaden (verbindlich, gilt für jeden Text)

Die App ist ein Informationswerkzeug, kein Medizinprodukt. Zweckbestimmung: „Vorauswahl öffentlich registrierter klinischer Studien anhand selbst eingegebener Angaben. Ob eine Teilnahme möglich und sinnvoll ist, entscheiden allein das Studienzentrum und Ihre Ärztin oder Ihr Arzt.“

- Nie: „Sie sind geeignet“, „passt zu Ihnen“, „empfohlen“, „beste Studie“, „Heilung“, „wirksam“, „Chance“, „neue Therapie für Sie“, Prozentwerte zur Eignung, Ranglisten-Sprache („Top 3“).
- Statusnamen genau so: „Möglicherweise passend“, „Wahrscheinlich nicht passend“ (mit Grund), „Anderer Krankheitsbereich“; „Kriterium erfüllt / nicht erfüllt / offen“ nur auf Kriterienebene und immer mit Begründung.
- Jede Ergebnis- und Detailseite trägt sichtbar: Datenstand („Stand: 04.12.2026“), „Von KI aufbereitet – maßgeblich ist der Originaltext“ und „Die Eignung prüft nur das Studienzentrum“.
- Status nie nur über Farbe: immer Symbol + Text (Barrierefreiheit).
- Fehlerhinweis: „Diese Aufbereitung kann Fehler enthalten. Sprechen Sie mit Ihrer Ärztin oder Ihrem Arzt.“
- Umsetzung der Hinweise aus Z. 20: Jede Ergebnis- und Detailseite zeigt ohne Tippen das volle Pflicht-Banner (`MandatoryNoticeBanner`): Titel „Die Eignung prüft nur das Studienzentrum“, Unterzeile „Stand: 04.12.2026 · Von KI aufbereitet – maßgeblich ist der Originaltext“. Eine Kurzform gibt es nicht. Ein Tipp auf das Banner öffnet „Wichtige Hinweise“ mit dem vollständigen Text (Vorauswahl statt Empfehlung, KI-Kurztexte, Fehlerhinweis, Datenquelle, „Kein Medizinprodukt, keine ärztliche Beratung. Im Notfall: 112.“).
- „Kriterium erfüllt / nicht erfüllt / offen“ erscheint als drei gleich gewichtete Kacheln mit Anzahl; die Kriterienliste dahinter zeigt je Kriterium die Begründung.
- Deutsche Kurztitel und Einzeiler sind KI-erstellt und immer gekennzeichnet: „Kurztext von KI erstellt“. Der Originaltext ist einen Tipp entfernt. Regeln für diese Texte: Bauplan 8.5.
- Gestaltung, Fortschritt und Beispielmodus regeln die Leitplanken (`docs/ui-leitplanken.md`): keine Scores, keine Prozente zur Eignung, keine Ampel, keine Punkte, Streaks oder Belohnungen; Fortschritt nur für das Ausfüllen; jeder Screen mit fiktivem Profil trägt die FIKTIV-Leiste. Umsetzung und Prüfung je Leitplanke: Bauplan Abschnitt 10.

## 2. Module und Dateien

| Bereich | Ort | Inhalt |
|---|---|---|
| App-Gerüst | `ios/Studienfinder/App/` | `StudienfinderApp.swift` (@main), `AppModel.swift`, `RootView.swift` (Tabs, Sheets), `SharedTypes.swift` (`AppTab`, `TrialRoute`, `PathRequest` u. a.), `LaunchArguments.swift` (nur Tests/Screenshots), `AppLock.swift`, `PrivacyShield.swift` |
| Design | `ios/Studienfinder/DesignSystem/` | `Wording.swift` (feste Texte, Leitfaden), `Tokens/` (Farben, Schrift, Bewegung, Tab-Leiste), `Components/` (u. a. `AnswerCard`, `TrialCard`, `CriteriaTiles`, `MandatoryNoticeBanner`, `StatusChip`, `StationRow`), `Illustrations/` (flache Illustrationen und Organ-Piktogramme als SwiftUI-Code), `Banner.swift`, `Theme.swift` |
| Onboarding | `ios/Studienfinder/Features/Onboarding/` | Drei Seiten: Start, „Gut zu wissen“ (Grenzen, Fehlerquote, kein Medizinprodukt), „Ihre Daten“ (Datenschutz, kein Backup, Wahl eigenes Profil oder fiktives Beispiel) |
| Mein Weg | `ios/Studienfinder/Features/Path/` | Weg mit fünf Stationen und Zielknoten, Fragenfluss (eine Frage pro Screen), Steckbrief je Station, Fragenkatalog (`Model/`) |
| Profil | `ios/Studienfinder/Features/Profile/` | „Alle Angaben“ und Detail-Editoren: Basisdaten, Wohnort (Ortsliste), Erkrankung (NSCLC/Mammakarzinom/ALS geführt, sonst Diagnosenliste), weitere Erkrankungen, Pflicht-Ausschlussfragen, Biomarker, Therapien, Laborwerte, Leistungsstatus, Vollständigkeitsbestätigung |
| Entdecken | `ios/Studienfinder/Features/Discover/` | Studienkarten in drei Abschnitten, Reihenfolge nach Entfernung (`DiscoverOrdering`), Kurzgrund (`CardReason`) |
| Studie | `ios/Studienfinder/Features/Trial/`, `Features/Results/` | Studie (`TrialDetailView`), Kacheln und Kriterienliste, Kriterium, „Können Sie beantworten“, „Klärt das Studienzentrum“, „Mehr erfahren“, Originaltext-Sheet, Zentren (Liste, Entfernung, Karte auf Wunsch), Kontakt-Vorlage |
| Merkliste, Bereit | `ios/Studienfinder/Features/Saved/`, `Features/Ready/` | Merkliste, „Fragen fürs Arztgespräch“, „Liste teilen oder drucken“; Checkliste „Bereit fürs Arztgespräch“ |
| Einstellungen/Info | `ios/Studienfinder/Features/Settings/`, `Features/Info/` | Export/Import, Alle Daten löschen, App-Sperre, Datenstand/Aktualisieren, anderes Beispiel; Methodik, Über die Daten, Quellen & Lizenzen, Impressum/Datenschutz-Platzhalter, Fehler melden |
| Ressourcen | `ios/Studienfinder/Resources/` | `Assets.xcassets` (AppIcon, AccentColor), `PrivacyInfo.xcprivacy`, `Snapshot/` (Start-Release: `manifest.json`, `manifest.sig`, `NOTICE.txt` und die Paketdateien unter ihrem Hash-Namen `<sha256>.json.gz` – flach, weil synchronisierte Ordner Ressourcen flach ins Bundle kopieren; der Loader sucht Bundle-Dateien über den letzten Pfadteil von `path`), `ExampleProfiles/` (fiktive Beispiele) |
| Modultests | `ios/StudienfinderTests/` | Testziel `StudienfinderTests` (Swift Testing, Host-App Studienfinder), Unterordner je Bereich: `App/`, `DesignSystem/`, `Path/`, `Discover/`, `Saved/`, `Ready/`, `Trial/` |
| UI-Tests | `ios/StudienfinderUITests/` | Smoke, Onboarding, Info/Einstellungen, Mein Weg, Entdecken/Merkliste, Studie, Beispielmodus, Screenshots (Liste: Bauplan 12.2/12.3); gemeinsame Hilfen in `UITestSupport.swift` |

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

Anzeige-Hilfen im selben Ziel: `TrialDisplay` (Kurztitel mit Rückfall auf den englischen Registertitel, Einzeiler ohne Rückfall, KI-Merkmal, Kennungszeile „COPERNICUS · NCT06667076“) und `TrialTopic` (Organ-Piktogramm je Studie, deterministisch aus den Katalogdaten). Das optionale Feld `display_texts` im Studieneintrag liest die Engine nicht.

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
  public var savedTrialIDs: [String]                    // Merkliste: zuletzt gemerkt zuerst, ohne Duplikate
  public var selfAssessmentUnknown: [String: [String]]  // Notiz „Weiß nicht“: nctId → Kriterium-IDs
  public var questionFlow: QuestionFlowState            // Fortschritt des Fragenflusses (beantwortete IDs, Weichen, Fortsetzpunkt)
}
public enum ProfileStoreError: Error { case corrupt, wrongRecoveryCode, unsupportedVersion }
```

Merkliste, „Weiß nicht“-Notizen und Fortschritt sind Gesundheits- bzw. Verhaltensdaten: Sie liegen verschlüsselt in `StoredState`, nie in `UserDefaults`, und gehören zu Export und Import. Die drei Felder werden tolerant gelesen: Fehlen sie oder haben sie einen falschen Typ, gilt der leere Standardwert, das Profil bleibt lesbar (kein Versionssprung; Bauplan 7.2).

Container-Format: `{"v":1,"nonce":..,"ciphertext":..,"tag":..}` oder CryptoKit `SealedBox.combined` mit Versionsbyte davor; Klartext = JSON von `StoredState` (Profil im snake_case-Format von `StudienfinderJSON`). Exportdatei-Endung `.studienfinder`.

### 3.3 `ContactComposer`

```swift
public enum ContactField: String, CaseIterable, Sendable { case age, sex, diagnosis, stage, biomarkers, priorTherapies, performanceStatus, openCriteria, place }
public struct ContactDraft: Sendable, Equatable { public var recipient: String?; public var subject: String; public var body: String }
public enum ContactComposer {
  public static let defaultFields: Set<ContactField>   // minimal: diagnosis, openCriteria
  public static func draft(trial: TrialEntry, match: TrialMatch, profile: Profile, placeName: String?, fields: Set<ContactField>, site: Site?) -> ContactDraft
  public static func recipient(trial: TrialEntry, site: Site?) -> String?
  public static func mailtoURL(_ draft: ContactDraft) -> URL?
  public static func isLikelyOutsideEU(email: String) -> Bool  // Heuristik über TLD (.com/.us/… vs. EU-ccTLDs), nur für einen Hinweis
  public static func openCriterionQuestions(_ match: TrialMatch) -> [String]  // offene Kriterien als Fragen; auch für „Fragen fürs Arztgespräch“
}
```

`openCriterionQuestions` ist öffentlich, damit „Fragen fürs Arztgespräch“ dieselben Fragen in derselben Formulierung zeigt wie die Kontakt-Vorlage. Die Vorlage enthält keine KI-Kurztexte: Einleitung mit dem Registertitel, Betreff nur NCT-Nummer und Akronym.

Text: höflich, sachlich, nennt NCT-Nummer und Titel, fragt nach Teilnahmemöglichkeit, listet nur die gewählten Felder, nennt offene Kriterien als Fragen, endet mit „Diese Nachricht wurde mit der App Studienfinder vorbereitet; die Angaben stammen von mir selbst.“ Keine Diagnosen-Codes im Text, nur Klartext. Der Nutzer sieht und bearbeitet den Text vor dem Senden; Versand über die Mail-App (`mailto:` bzw. `MFMailComposeViewController` falls verfügbar).

## 4. App-Gerüst (`AppModel`)

```swift
@MainActor @Observable final class AppModel {
  // Zustand (von außen nur lesbar)
  var phase: Phase                       // .loading, .onboarding, .ready, .disabled(message), .failed(message)
  var state: StoredState?                // Profil, Selbstauskunft, Merkliste, Notizen, Fragenfluss
  var catalog: CatalogSnapshot?
  var matches: [TrialMatch]              // gerankt (MatchingEngine.rank); die Anzeige sortiert selbst (DiscoverOrdering)
  var refDate: CalendarDate              // heute
  var place: Place?                      // aus catalog.places per state.placeName
  var isMatching: Bool; var examples: [ExampleProfile]; var profileUnreadable: Bool; var refreshState: CatalogRefreshState
  // UI-Koordination (lesen und schreiben)
  var selectedTab: AppTab                // .path, .discover, .saved, .info
  var pathRequest: PathRequest?          // Frage-Sheet von „Mein Weg“
  var isSettingsPresented: Bool; var profileFocus: String?; var pendingTrialRoute: TrialRoute?; var alertMessage: String?

  func start() async                     // Katalog + Profil laden, Phase und Start-Tab setzen
  func completeOnboarding(example: ExampleProfile?) async   // nil = eigenes Profil
  func useExample(_ example: ExampleProfile) async; func startOwnProfile() async
  func update(_ mutate: (inout Profile) -> Void) async      // Detail-Editoren: ändert Profil, speichert, rechnet neu
  func recordAnswer(questionID:gateAnswer:resumeAt:invalidating:mutate:) async  // ein „Weiter“ = eine Speicherung
  func recordPlaceAnswer(_:questionID:resumeAt:) async; func pauseQuestionFlow(resumeAt:) async  // „Später weiter“
  func openPath(_ target: PathRequest.Target, singleQuestion: Bool = false); func openProfile(focus: String?)
  func setPlace(_ place: Place?) async
  func setSelfAssessment(nctId:criterionId:answer:) async; func setSelfAssessmentNote(nctId:criterionId:note:) async
  func toggleSaved(_ nctId: String) async; func removeSaved(_ nctId: String) async
  func refreshCatalog() async            // Einstellungen, auch Pull-to-Refresh
  func deleteAllData() async -> Bool     // ProfileStore.deleteAll, zurück zum Onboarding
  func exportProfile() async throws -> ProfileExport; func importProfile(_ data: Data, recoveryCode: String) async throws
  func match(for nctId: String) -> TrialMatch?; func trial(for nctId: String) -> TrialEntry?
  var sections: (possible: [TrialMatch], unlikely: [TrialMatch], otherArea: [TrialMatch])
  var savedItems: [SavedTrialItem]; var questionFlow: QuestionFlowState; var hasPrimaryDisease: Bool
  var showsFictionalMarker: Bool         // Beispielprofil oder Test-Fixture: FIKTIV-Leiste
}
```

Das Profil-`home` wird aus dem gewählten Ort gesetzt (`Home(city:lat:lon)`), damit die Engine die Entfernung zum nächsten Zentrum berechnet. Die Engine läuft im Hintergrund (`Task.detached` mit `Sendable`-Werten), die UI bleibt flüssig. Gesperrte Studien (`suppressed_trials`) erscheinen nicht in den Ergebnissen, aber in „Über die Daten“ mit Grund. Im Beispielprofil schreibt der Fragenfluss nichts ins Profil; Merken ist dort erlaubt (nur lokal, beim Profilwechsel verworfen). Signaturen und Lebenszyklus der neuen Felder: Bauplan 4.7 und 7.3.

## 5. Screens (Kurzfassung, Details im Bauplan Abschnitte 4–6 und in `docs/app-aufbau.md` 3.3)

Vier Tabs: **Mein Weg**, **Entdecken**, **Merkliste**, **Info**. Die Einstellungen öffnet das Zahnrad auf „Mein Weg“ oder die Zeile „Einstellungen“ im Info-Tab. Nach dem Onboarding startet ein eigenes Profil auf „Mein Weg“, ein Beispiel auf „Entdecken“.

1. **Onboarding** (3 Seiten, nur über Knöpfe, „Ich habe verstanden“ vor dem Start): Start („Studien finden – Schritt für Schritt“); „Gut zu wissen“ mit Titel „Eine Vorauswahl – keine Empfehlung“, kein Medizinprodukt, Datenquelle und Datenstand sowie – ohne Tippen sichtbar – der Fehlerquote aus Stufe 1: rund 2 % der Kriterien mit schwerem Fehler, deshalb „Wahrscheinlich nicht passend“ sichtbar statt versteckt; „Ihre Daten“ (verschlüsselt auf diesem iPhone, kein Konto, kein automatisches Backup, Export in den Einstellungen) mit der Wahl „Eigenes Profil anlegen“ oder einem der drei fiktiven Beispiele (Lungenkrebs/EGFR, Brustkrebs/HR+, ALS – aus `backend/fixtures/patients`, klar als FIKTIV markiert) und „Sicherung wiederherstellen“.
2. **Mein Weg**: fünf Stationen (Über Sie, Erkrankung, Befunde, Therapien, Wohnort) mit „n von 5 Stationen“ und Zielknoten „Bereit fürs Arztgespräch“. Der Fragenfluss zeigt eine Frage pro Screen mit großen Antwortkarten; „Weiß nicht“ bzw. „Möchte ich nicht angeben“ ist gleich groß; „Später weiter“ jederzeit. Manche Antworten werden abgeleitet und auf dem Screen genannt (z. B. „Stadium IV heißt: Metastasen in anderen Körperteilen. Das wird übernommen.“). Steckbrief je Station mit allen Antworten und Links in die Detail-Editoren; „Alle Angaben“ erreicht jedes Profilfeld (Bauplan 5.9). Fortschritt gibt es nur für das Ausfüllen, nie für Ergebnisse.
3. **Entdecken**: Pflicht-Banner, Katalog-Banner, drei Abschnitte mit neutralem Kopf (Symbol, Text, Zahl): „Möglicherweise passend“, „Wahrscheinlich nicht passend“ (alle Karten sichtbar, mit Grund), „Anderer Krankheitsbereich“ (eingeklappt). Innerhalb jedes Abschnitts nach Entfernung zum nächsten rekrutierenden Zentrum, ohne Wohnort alphabetisch (Entscheidung E1; Erklärung über „Nach Entfernung sortiert“). Karte: Organ-Piktogramm, Kurztitel (KI-Merkmal), Kennung, „n Kriterien offen“ bzw. Kurzgrund, Ort, Merken. Keine Ampel, kein Score.
4. **Studie**: Kurztitel, Einzeiler, Kennungszeile „COPERNICUS · NCT06667076 · Kurztext von KI erstellt“ mit Link „Originaltext“; Status-Chip und Ort (→ Zentren); Pflicht-Banner; bei „Wahrscheinlich nicht passend“ und „Anderer Krankheitsbereich“ die Gründe; drei gleich gewichtete Kacheln offen/erfüllt/nicht erfüllt (→ Kriterienliste, Kriterium mit Originaltext und Begründungen); „Können Sie beantworten“ (fehlende Angaben → Frage im Weg, Selbstauskunft-Notiz Ja/Nein/Weiß nicht, nur lokal, ändert die Auswertung nicht); „Klärt das Studienzentrum“; „Mehr erfahren“ (Quelle, „Zuletzt im Register aktualisiert“, Registerlink in Safari, Kurzbeschreibung Englisch). Untere Leiste im eigenen Profil: „Fürs Arztgespräch merken“ / „Gemerkt“ und „Kontakt aufnehmen“; im Beispiel nur „Eigenes Profil anlegen“, Merken über das Lesezeichen.
5. **Zentren**: rekrutierende deutsche Zentren sortiert nach Entfernung (wenn Wohnort gewählt), Kontakte (Telefon/Mail als Links), Karte (MapKit) erst nach Tippen auf „Karte anzeigen“ (Hinweis: Kartenkacheln lädt Apple).
6. **Kontakt-Vorlage** (nur eigenes Profil): Zentrum wählen, Feldauswahl (Standard minimal), editierbare Vorschau, Senden über Mail-App, Hinweis bei Adressen außerhalb der EU.
7. **Merkliste**: gemerkte Studien in der Reihenfolge des Merkens (nie nach Status oder Zahlen); „Fragen fürs Arztgespräch“ aus den offenen Kriterien; „Liste teilen oder drucken“ mit Hinweis, dass der Text Rückschlüsse auf die Erkrankung zulässt, Einordnung, Entfernungen und Notizen nur mit Schalter (Standard aus); im Beispiel ist Teilen gesperrt (Entscheidung E3). **Bereit fürs Arztgespräch**: Checkliste ohne Pflicht; einen Haken bekommt nur die Weg-Zeile.
8. **Einstellungen**: Export (Share Sheet, Wiederherstellungscode groß anzeigen, Hinweis: ohne Code nicht lesbar), Import (Dateiauswahl + Code), Alle Daten löschen (Bestätigung), App-Sperre (Face ID/Code über LocalAuthentication, Standard aus), Datenstand, „Daten aktualisieren“ (auch Pull-to-Refresh; nur wenn `baseURL` gesetzt, sonst Hinweis „Aktualisierung folgt mit dem nächsten App-Update“), Warnung wenn kein Gerätecode gesetzt (`LAContext.canEvaluatePolicy(.deviceOwnerAuthentication)`); im Beispiel „Anderes Beispiel ansehen“ und „Eigenes Profil anlegen“.
9. **Info**: Pflicht-Banner; Methodik und Qualitätszahlen (Stufe 1: 25 Studien, 394 Kriterien, 81,5 % korrekt, 2,0 % schwere Fehler, κ 0,65; Regeln ungeprüft → „nein“ bei Diagnose/Vortherapie nur „offen“; Abschnitt „Reihenfolge“ nach E1); Über die Daten (Änderungen gegenüber dem Register, gesperrte Studien); Quellen & Lizenzen (`NOTICE.txt` aus dem Katalog); Impressum und Datenschutzerklärung als klar markierte Platzhalter (`[Rechtsträger eintragen]`); Fehler melden (Mail-Vorlage ohne Profildaten an Platzhalteradresse `[support@domain]`); Einstellungen.

**Beispielmodus** (überall): Jeder Screen mit Profil- oder Studieninhalt trägt genau eine FIKTIV-Leiste (`banner.exampleProfile`). Kein Fragenfluss, keine Kontakt-Vorlage, Teilen gesperrt; Merken und Notizen nur lokal, beim Profilwechsel verworfen (Bauplan 4.5).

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

- `swift test` in beiden Paketen (Catalog: Signatur gültig/manipuliert/fremder Schlüssel, Rollback, Hash-Fehler, defektes Paket, gzip, `TrialDisplay`, `TrialTopic`; ProfileStore: Roundtrip, falscher Code, Löschen, Backup-Flag, Dateischutz-Attribut wo prüfbar, tolerante Zusatzfelder; ContactComposer: Feldauswahl, keine nicht gewählten Daten im Text, keine KI-Kurztexte in der Vorlage, mailto-Kodierung). In StudienfinderKit zusätzlich Konformität zur Python-Referenz (`conformance/`).
- Modultests der App (`ios/StudienfinderTests/`, Liste: Bauplan 12.1): u. a. AppModel-Abläufe, Launch-Argumente, Kontraste aller Farbpaare, Fragenkatalog und Antwort-Schreiben, Fortschritt, Zuordnung fehlender Angaben zu Fragen, Kartenmodell und Kurzgrund, Reihenfolge, Teilen-Text ohne Profilwerte, Bereit-Checkliste, Aufteilung offener Kriterien.
- UI-Tests im Simulator (iPhone 17 Pro, Liste: Bauplan 12.2): Smoke, Onboarding, Info/Einstellungen, Mein Weg, Entdecken/Merkliste, Studie, FIKTIV-Leiste auf jedem Beispiel-Screen, Pflicht-Banner auf jeder Ergebnis- und Detailseite. Tabs wählen die Tests über `tab(_:in:)` aus `UITestSupport.swift`.
- Screenshots: `ScreenshotTests` (Bauplan 12.3), Ablage `docs/screenshots/ui-weg/`.
- Manuell vor jedem Release: VoiceOver-Durchgang (Bauplan 11.4) und Import mit Wiederherstellungscode (der System-Dateidialog ist per XCUITest nicht verlässlich bedienbar).
- Backend: `uv run --offline pytest` (u. a. Snapshot byte-identisch zur Test-Fixture, Kurztext-Lint).
