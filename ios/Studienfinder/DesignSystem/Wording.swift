//  Wording.swift
//  Studienfinder
//
//  All fixed texts of the app, following the binding wording guide (docs/ios-app-spec.md, section 1).
//
//  Leitfaden (gilt für jeden neuen Text):
//  • Nie: „Sie sind geeignet“, „passt zu Ihnen“, „empfohlen“, „beste Studie“, „Heilung“, „wirksam“, „Chance“,
//    „neue Therapie für Sie“, Prozentwerte zur Eignung, Ranglisten-Sprache („Top 3“).
//  • Statusnamen genau so: „Möglicherweise passend“, „Wahrscheinlich nicht passend“ (mit Grund),
//    „Anderer Krankheitsbereich“; „Kriterium erfüllt / nicht erfüllt / offen“ nur auf Kriterienebene, mit Begründung.
//  • Jede Ergebnis- und Detailseite zeigt Datenstand, KI-Hinweis und „Die Eignung prüft nur das Studienzentrum“
//    (fertig als `MandatoryNoticeBanner`; `DisclaimerFooter` nur auf Info und Methodik).
//  • Status nie nur über Farbe: immer Symbol + Text.
//  • Anrede „Sie“, klar und ruhig.

import Foundation
import StudienfinderCore

enum Wording {
    static let appName = "Studienfinder"

    /// Zweckbestimmung (intended purpose).
    static let purpose = "Vorauswahl öffentlich registrierter klinischer Studien anhand selbst eingegebener Angaben. Ob eine Teilnahme möglich und sinnvoll ist, entscheiden allein das Studienzentrum und Ihre Ärztin oder Ihr Arzt."

    // MARK: Mandatory disclaimers (every result and detail page)

    static let aiProcessed = "Von KI aufbereitet – maßgeblich ist der Originaltext"
    static let eligibilityOnlyByCenter = "Die Eignung prüft nur das Studienzentrum"
    static let errorHint = "Diese Aufbereitung kann Fehler enthalten. Sprechen Sie mit Ihrer Ärztin oder Ihrem Arzt."

    /// "Stand: 04.12.2026" (or "Stand: unbekannt").
    static func dataAsOf(_ date: CalendarDate?) -> String {
        "Stand: \(formatted(date))"
    }

    /// German date "04.12.2026" from a `CalendarDate`; "unbekannt" if nil.
    static func formatted(_ date: CalendarDate?) -> String {
        guard let date else { return "unbekannt" }
        return formattedISO(date.iso)
    }

    /// German date "04.12.2026" from an ISO string ("2026-12-04" or "2026-12-04T23:58:47+00:00").
    static func formattedISO(_ iso: String) -> String {
        let parts = iso.prefix(10).split(separator: "-")
        guard parts.count == 3 else { return iso }
        return "\(parts[2]).\(parts[1]).\(parts[0])"
    }

    // MARK: Status names (trial level)

    enum Status {
        static let possible = "Möglicherweise passend"
        static let unlikely = "Wahrscheinlich nicht passend"
        static let otherArea = "Anderer Krankheitsbereich"

        static let possibleExplanation = "Laut Ihren Angaben ist kein automatisch ausgewertetes Kriterium sicher nicht erfüllt. Offenes klärt das Studienzentrum."
        static let unlikelyExplanation = "Laut Ihren Angaben ist mindestens ein Kriterium nicht erfüllt oder die Grunderkrankung passt wahrscheinlich nicht. Die Aufbereitung kann irren – deshalb bleiben diese Studien sichtbar."
        static let otherAreaExplanation = "Gehört laut Register zu einem anderen Krankheitsbereich als Ihre Diagnosen."
    }

    // MARK: Criterion level

    enum Criterion {
        static let met = "Kriterium erfüllt"
        static let notMet = "Kriterium nicht erfüllt"
        static let open = "Kriterium offen"
        static let originalText = "Originaltext aus dem Register"
        static let addInformation = "Angabe ergänzen"

        /// "3 von 12 Kriterien erfüllt, 4 offen"
        static func summary(met: Int, total: Int, open: Int) -> String {
            let base = "\(met) von \(total) Kriterien erfüllt"
            return open > 0 ? "\(base), \(open) offen" : base
        }
    }

    // MARK: Onboarding

    enum Onboarding {
        // Texte von „Mehr erfahren“ auf der Seite „Gut zu wissen“ (OnboardingKnowPage).
        static let limitsSource = "Die Studien stammen nur aus dem öffentlichen Register ClinicalTrials.gov. Studien, die nur in anderen Registern stehen, fehlen."
        static func limitsDataAsOf(_ date: CalendarDate?) -> String {
            "Der Datenstand ist fest: \(Wording.dataAsOf(date)). Änderungen im Register erscheinen erst mit einem neuen Datenstand."
        }
        static let limitsAI = "Die Ein- und Ausschlusskriterien wurden mit KI in prüfbare Regeln übersetzt. In einer Prüfung hatten rund 2 % der Kriterien einen schweren Fehler."
        static let limitsVisible = "Deshalb versteckt die App Studien nicht, die „Wahrscheinlich nicht passend“ sind, sondern zeigt sie sichtbar mit Grund."
        static let doctorNote = "Die App ersetzt keine ärztliche Beratung. Im Notfall wählen Sie 112."

        static let restoreBackup = "Sicherung wiederherstellen"
        static let fictionalMarker = "FIKTIV"
        static let confirm = "Ich habe verstanden"
        static let confirmSummary = "Die App trifft nur eine Vorauswahl. Die Eignung prüft nur das Studienzentrum."
        static let next = "Weiter"
        static let back = "Zurück"

        static func step(_ index: Int, of total: Int) -> String {
            "Schritt \(index) von \(total)"
        }

        // Drei Seiten nach Bauplan 4.2 („Start“, „Gut zu wissen“, „Ihre Daten“).

        // Seite 1 „Start“
        static let startTitle = "Studien finden – Schritt für Schritt"
        static let startText = "Beantworten Sie kurze Fragen – die App gleicht Ihre Antworten mit den Kriterien von Studien in Deutschland ab."
        static let startChipOnDevice = "Bleibt auf diesem iPhone"
        static let startChipCenter = "Eignung prüft nur das Studienzentrum"
        static let startButton = "Los geht’s"
        static let startExampleFirst = "Erst ein fiktives Beispiel ansehen"

        // Seite 2 „Gut zu wissen“
        static let knowTitle = "Eine Vorauswahl – keine Empfehlung"
        static let knowText = "Ob eine Teilnahme möglich und sinnvoll ist, entscheiden allein das Studienzentrum und Ihre Ärztin oder Ihr Arzt."
        static let knowNoMedicalDevice = "Kein Medizinprodukt, keine ärztliche Beratung. Im Notfall: 112."
        /// „Studien aus ClinicalTrials.gov · Stand: 04.12.2026“
        static func knowSource(_ date: CalendarDate?) -> String {
            "Studien aus ClinicalTrials.gov · \(Wording.dataAsOf(date))"
        }
        /// Fehlerquote ohne Tippen sichtbar (Spec §5 Nr. 1); der Statusname steht wörtlich darin (Spec §1).
        static let knowAI = "Eine KI hat die Kriterien aufbereitet. In einer Prüfung hatten rund 2 % einen schweren Fehler – deshalb sehen Sie auch Studien, die „\(Wording.Status.unlikely)“ sind, mit Grund."
        static let knowMore = "Mehr erfahren"

        // Seite 3 „Ihre Daten“
        static let dataTitle = "Ihre Daten bleiben bei Ihnen"
        static let dataText = "Verschlüsselt auf diesem iPhone. Kein Konto, keine Werbung, keine Nutzungsanalyse – Ihre Angaben werden nicht übertragen."
        static let dataBackup = "Es gibt kein automatisches Backup. Sichern können Sie über „\(Wording.Settings.export)“ in den Einstellungen."
        static let beginTitle = "So beginnen Sie"
        static let ownOptionTitle = "Eigenes Profil anlegen"
        static let ownOptionDetail = "Sie beantworten kurze Fragen"
        /// „Beispiel: Lungenkrebs mit EGFR-Mutation“
        static func exampleOptionTitle(_ title: String) -> String {
            "Beispiel: \(title)"
        }
        static let exampleOptionDetail = "Erfundene Person – keine echten Patientendaten"
    }

    // MARK: Start own profile (StartOwnProfileButton, Bauplan 2.4)

    enum StartOwnProfile {
        static let title = "Eigenes Profil anlegen"
        static let confirmTitle = "Eigenes Profil anlegen?"
        static let message = "Das Beispielprofil wird geschlossen, gemerkte Studien und Notizen des Beispiels werden verworfen. Sie beginnen mit einem leeren Profil, das verschlüsselt nur auf diesem iPhone gespeichert wird."
        static let cancel = "Abbrechen"
    }

    // MARK: Mandatory notice (MandatoryNoticeBanner und MandatoryNoticeSheet, Bauplan 2.4 und 6.1)

    enum Notice {
        /// Titel des Pflicht-Banners auf jeder Ergebnis- und Detailseite.
        static let title = Wording.eligibilityOnlyByCenter
        /// „Stand: 04.12.2026 · Von KI aufbereitet – maßgeblich ist der Originaltext“
        static func subtitle(_ date: CalendarDate?) -> String {
            "\(Wording.dataAsOf(date)) · \(Wording.aiProcessed)"
        }
        /// VoiceOver: ein Element „{Titel}. {Unterzeile}“.
        static func accessibilityLabel(_ date: CalendarDate?) -> String {
            "\(title). \(subtitle(date))"
        }
        static let accessibilityHint = "Öffnet weitere Hinweise"

        static let sheetTitle = "Wichtige Hinweise"
        static let done = "Fertig"
        static let eligibility = "\(Wording.eligibilityOnlyByCenter). Die App zeigt eine Vorauswahl, keine Empfehlung."
        static let ai = "\(Wording.aiProcessed). Deutsche Kurztitel und Einzeiler hat ebenfalls eine KI erstellt."
        static let error = Wording.errorHint
        /// „Stand: 04.12.2026 · Studien aus ClinicalTrials.gov“
        static func source(_ date: CalendarDate?) -> String {
            "\(Wording.dataAsOf(date)) · Studien aus ClinicalTrials.gov"
        }
        static let noMedicalDevice = "Kein Medizinprodukt, keine ärztliche Beratung. Im Notfall: 112."
        static let methodology = "Wie die App vorgeht"
        static let reportProblem = "Fehler melden"
    }

    // MARK: Example profiles

    static let exampleBanner = "Fiktives Beispielprofil – keine echten Patientendaten"

    /// Texte der FIKTIV-Leiste und des `FictionalBadge` (Bauplan 2.4, 4.5).
    enum Example {
        static let fictionalBadge = "FIKTIV"
        /// „Frau A., 61, Lungenkrebs – keine echten Patientendaten“
        static func marker(personLine: String) -> String {
            "\(personLine) – keine echten Patientendaten"
        }
        /// Kurzform ab AX-Größen: „FIKTIV · Frau A.“
        static func markerShort(shortName: String) -> String {
            "\(fictionalBadge) · \(shortName)"
        }
        /// Fiktive Testdaten als eigenes Profil (DEBUG, `-uiTestingOwnFixture`).
        static let fixtureMarker = "Testdaten – keine echten Patientendaten"
        /// Kurzform der Fixture-Leiste ab AX-Größen: „FIKTIV“ + „Testdaten“ (VoiceOver liest weiter den vollen Text).
        static let fixtureMarkerShort = "Testdaten"
        /// VoiceOver des `FictionalBadge`: „Fiktives Beispielprofil – keine echten Patientendaten. Frau A., 61, Lungenkrebs“
        static func badgeAccessibilityLabel(personLine: String?) -> String {
            guard let personLine, !personLine.isEmpty else { return Wording.exampleBanner }
            return "\(Wording.exampleBanner). \(personLine)"
        }
    }

    // MARK: Settings

    enum Settings {
        static let title = "Einstellungen"
        static let done = "Fertig"

        static let backupSection = "Profil sichern"
        static let export = "Profil exportieren"
        static let importBackup = "Profil importieren"
        static let backupFooter = "Es gibt kein automatisches Backup. Die Sicherung ist verschlüsselt und nur mit dem Wiederherstellungscode lesbar."

        static let recoveryCodeTitle = "Ihr Wiederherstellungscode"
        static let recoveryCodeHint = "Notieren Sie diesen Code. Ohne ihn lässt sich die Sicherung nicht öffnen – auch nicht von uns. Bewahren Sie Code und Datei getrennt auf."
        static let shareFile = "Datei teilen …"
        static let saveToFiles = "In Dateien sichern"
        static let exportSaved = "Die Sicherung wurde gespeichert."

        static let importCodeTitle = "Wiederherstellungscode eingeben"
        static let importCodeHint = "Geben Sie den Code ein, der beim Export angezeigt wurde. Groß- und Kleinschreibung spielt keine Rolle."
        static let importConfirm = "Wiederherstellen"
        static let importReplaceWarning = "Ihr aktuelles Profil samt Merkliste, Notizen und Fortschritt auf diesem iPhone wird durch die Sicherung ersetzt."
        static let importSuccess = "Ihr Profil wurde wiederhergestellt."

        static let protectionSection = "Schutz"
        static let appLock = "App-Sperre"
        static let appLockFooter = "Beim Öffnen und bei jeder Rückkehr in die App fragt der Studienfinder nach Face ID, Touch ID oder Ihrem Gerätecode."
        static let appLockUnavailable = "Die App-Sperre braucht einen Gerätecode auf diesem iPhone."
        static let noPasscodeTitle = "Kein Gerätecode eingerichtet"
        static let noPasscodeBody = "Ohne Gerätecode ist Ihr verschlüsseltes Profil auf diesem iPhone deutlich schlechter geschützt. Richten Sie in den iPhone-Einstellungen unter „Face ID & Code“ einen Code ein."

        static let dataSection = "Studienkatalog"
        static let dataAsOfLabel = "Datenstand"
        static let releaseLabel = "Katalogversion"
        static let trialCountLabel = "Studien"
        static let sourceLabel = "Herkunft"
        static let validUntilLabel = "Gültig bis"
        static let refresh = "Daten aktualisieren"
        static let refreshUnavailable = "Aktualisierung folgt mit dem nächsten App-Update"
        static let refreshUpToDate = "Sie haben bereits den neuesten Datenstand."
        static let refreshUpdated = "Ein neuer Datenstand wurde geladen."
        static let expiredWarning = "Dieser Datenstand ist älter als vorgesehen. Einzelne Studien suchen möglicherweise keine Teilnehmenden mehr."
        static let incompleteTitle = "Katalog unvollständig"
        static func incompleteMessage(missingTrials: Int) -> String {
            missingTrials > 0
                ? "\(missingTrials) Studien konnten nicht geladen werden und fehlen in den Ergebnissen."
                : "Ein Teil des Studienkatalogs konnte nicht geladen werden."
        }

        static let sourceBundled = "Start-Datenstand aus der App"
        static let sourceCached = "Zuletzt geladener Datenstand"
        static let sourceDownloaded = "Neu geladener Datenstand"

        static let deleteAll = "Alle Daten löschen"
        static let deleteAllTitle = "Alle Daten löschen?"
        static let deleteAllMessage = "Ihr Profil, Ihre Merkliste, Ihre Notizen und Ihr Fortschritt werden von diesem iPhone gelöscht. Das lässt sich nicht rückgängig machen. Exportieren Sie Ihr Profil vorher, wenn Sie es behalten möchten."
        static let deleteAllFooter = "Löscht Ihr Profil, Merkliste, Notizen, Fortschritt und den Schlüssel. Danach beginnt die App von vorn."
    }

    // MARK: App lock

    enum Lock {
        static let title = "Studienfinder ist gesperrt"
        static let message = "Entsperren Sie die App, um Ihr Profil zu sehen."
        static let unlock = "Entsperren"
        static let reasonUnlock = "Entsperren Sie den Studienfinder, um Ihr Gesundheitsprofil zu sehen."
        static let reasonEnable = "Bestätigen Sie, dass die App-Sperre eingeschaltet werden soll."
        static let reasonDisable = "Bestätigen Sie, dass die App-Sperre ausgeschaltet werden soll."
        static let failed = "Entsperren hat nicht geklappt. Bitte versuchen Sie es erneut."
        static let disabledNoPasscodeTitle = "App-Sperre ausgeschaltet"
        static let disabledNoPasscode = "Auf diesem iPhone ist kein Gerätecode mehr eingerichtet. Ohne Gerätecode kann die App-Sperre nicht entsperren, deshalb ist sie jetzt aus. Richten Sie in den iPhone-Einstellungen unter „Face ID & Code“ wieder einen Code ein und schalten Sie die App-Sperre danach in den Einstellungen des Studienfinders wieder ein."
    }

    // MARK: App states

    enum App {
        static let loading = "Studienkatalog wird geladen …"
        static let disabledTitle = "Der Studienfinder ist vorübergehend nicht verfügbar"
        static let disabledDefault = "Wir haben ein Problem mit dem Studienkatalog festgestellt und die Ergebnisse vorübergehend abgeschaltet. Ihr Profil bleibt erhalten."
        static let disabledFooter = "Ihr Profil bleibt verschlüsselt auf diesem iPhone. In den Einstellungen können Sie es exportieren oder löschen."
        static let degradedDefault = "Einige Funktionen sind vorübergehend eingeschränkt."
        static let failedTitle = "Das hat nicht geklappt"
        static let retry = "Erneut versuchen"
        static let openSettings = "Einstellungen"
        static let alertTitle = "Hinweis"
        static let ok = "OK"
        static let noticesTitle = "Hinweise"
        static let details = "Details"
        /// VoiceOver-Label von „Details“ im Katalog-Banner.
        static let detailsAccessibilityLabel = "Alle Hinweise anzeigen"
        static let hideBanner = "Hinweise ausblenden"
        static let expiredBannerTitle = "Datenstand veraltet"
        /// Kurze Bannerzeile zum veralteten Datenstand, ohne Datum (das steht im Pflicht-Banner darüber); der volle
        /// Text mit Datum steht unter „Details“.
        static let expiredBannerShort = "Einige Studien suchen vielleicht keine Teilnehmenden mehr."
        /// Kurze Bannerzeile zum unvollständigen Katalog: „3 Studien fehlen in den Ergebnissen.“
        static func incompleteBannerShort(missingTrials: Int) -> String {
            switch missingTrials {
            case ...0: "Einige Studien fehlen in den Ergebnissen."
            case 1: "1 Studie fehlt in den Ergebnissen."
            default: "\(missingTrials) Studien fehlen in den Ergebnissen."
            }
        }
        static let degradedBannerTitle = "Eingeschränkter Betrieb"

        /// Entwarnung auf der Fehlerseite, wenn der Studienkatalog nicht geladen werden konnte (nie bei Profilfehlern).
        static let catalogFailedFooter = "Ihre Angaben auf diesem iPhone bleiben erhalten."
    }

    // MARK: Catalog errors (AppModel.describe, ohne Fachbegriffe; der technische Grund steht nur im Diagnose-Log)

    enum CatalogErrors {
        // Beim Start (Fehlerseite; darunter steht `App.catalogFailedFooter`). Nie zur Neuinstallation raten: Das
        // löscht das lokale Profil ohne Sicherung.
        static let notSafeAtStart = "Der Studienkatalog konnte nicht sicher geladen werden. Bitte aktualisieren Sie die App."
        static let unsupportedAtStart = "Dieser Studienkatalog passt nicht zu dieser App-Version. Bitte aktualisieren Sie die App."
        static func appTooOldAtStart(required: String) -> String {
            "Bitte aktualisieren Sie die App (mindestens Version \(required))."
        }
        static let unreachableAtStart = "Der Katalog-Server ist gerade nicht erreichbar. Bitte versuchen Sie es später erneut."

        // Bei der Aktualisierung (Einstellungen): Der bisherige Stand bleibt in Gebrauch.
        static let keepsCurrent = "Die App nutzt weiter den bisherigen Stand."
        static let notTaken = "Die neue Version des Studienkatalogs wurde nicht übernommen. \(keepsCurrent)"
        static let needsNewerApp = "Die neue Version des Studienkatalogs braucht eine neuere App-Version. \(keepsCurrent)"
        static func appTooOldOnRefresh(required: String) -> String {
            "Die neue Version des Studienkatalogs braucht mindestens App-Version \(required). \(keepsCurrent)"
        }
        static let unreachableOnRefresh = "Der Katalog-Server ist gerade nicht erreichbar. \(keepsCurrent) Bitte versuchen Sie es später erneut."
    }

    // MARK: Tabs

    enum Tabs {
        static let path = "Mein Weg"
        static let discover = "Entdecken"
        static let saved = "Merkliste"
        static let info = "Info"
    }

    // MARK: Components (Bauplan 2.4, VoiceOver-Muster 11.3)

    /// Feste Texte der Design-System-Komponenten. Inhalte (Titel, Fragen, Gründe) kommen als Parameter.
    enum Components {
        /// `PageDots`: „Seite 2 von 3“.
        static func page(_ index: Int, of total: Int) -> String {
            "Seite \(index) von \(total)"
        }

        // TriStateRow
        static let yes = "Ja"
        static let no = "Nein"
        static let unknown = "Weiß nicht"
        static let noteDeselectHint = "Erneut tippen entfernt die Notiz"

        // AnswerCard
        static let multipleChoiceHint = "Mehrfachauswahl"

        // StationRow
        /// VoiceOver-Label „Station Erkrankung“.
        static func station(_ title: String) -> String {
            "Station \(title)"
        }
        static let stationDone = "Erledigt"
        static let stationHere = "Sie sind hier"
        static let stationExample = "Beispiel"
        static let stationHint = "Öffnet den Steckbrief"
        /// „Noch 3 Fragen“, „Noch 1 Frage“.
        static func remainingQuestions(_ count: Int) -> String {
            count == 1 ? "Noch 1 Frage" : "Noch \(count) Fragen"
        }
        /// VoiceOver-Wert der aktuellen Station: „Sie sind hier, noch 3 Fragen“.
        static func stationHereValue(remaining count: Int) -> String {
            "\(stationHere), \(count == 1 ? "noch 1 Frage" : "noch \(count) Fragen")"
        }
        /// Statuszeile einer offenen oder gesperrten Station: „Offen · zuerst Erkrankung angeben“.
        static func stationOpen(_ detail: String) -> String {
            "Offen · \(detail)"
        }
        /// VoiceOver-Wert einer offenen oder gesperrten Station: „Offen, zuerst Erkrankung angeben“.
        static func stationOpenValue(_ detail: String) -> String {
            "Offen, \(detail)"
        }

        // QuestionProgressBar
        /// Sichtbares Label „Station Befunde · Frage 2 von 4“ (`current` 0-basiert wie in der Komponente).
        static func questionProgress(station: String, current: Int, total: Int) -> String {
            "Station \(station) · Frage \(current + 1) von \(total)"
        }
        /// VoiceOver „Station Befunde, Frage 2 von 4“.
        static func questionProgressAccessibility(station: String, current: Int, total: Int) -> String {
            "Station \(station), Frage \(current + 1) von \(total)"
        }

        // SectionHeader und StatusChip
        /// „Möglicherweise passend, 3 Studien“ bzw. „…, 1 Studie“.
        static func sectionHeader(_ title: String, count: Int) -> String {
            "\(title), \(count == 1 ? "1 Studie" : "\(count) Studien")"
        }
        /// „Erklärung zu Möglicherweise passend“.
        static func explanation(_ title: String) -> String {
            "Erklärung zu \(title)"
        }
        static let collapsed = "eingeklappt"
        static let expanded = "ausgeklappt"
        /// „Status: Möglicherweise passend“.
        static func status(_ title: String) -> String {
            "Status: \(title)"
        }

        // CriteriaTiles
        static let criteriaHeader = "Kriterien nach Ihren Angaben"
        static let tileOpen = "offen"
        static let tileMet = "erfüllt"
        static let tileNotMet = "nicht erfüllt"
        static let tileHint = "Zeigt diese Kriterien"
        /// „6 Kriterien offen“, „1 Kriterium offen“ (nie „Punkte“, A1).
        static func criteriaOpen(_ count: Int) -> String {
            count == 1 ? "1 Kriterium offen" : "\(count) Kriterien offen"
        }
        /// „5 Kriterien erfüllt“, „1 Kriterium erfüllt“.
        static func criteriaMet(_ count: Int) -> String {
            count == 1 ? "1 Kriterium erfüllt" : "\(count) Kriterien erfüllt"
        }
        /// „0 Kriterien nicht erfüllt“, „1 Kriterium nicht erfüllt“.
        static func criteriaNotMet(_ count: Int) -> String {
            count == 1 ? "1 Kriterium nicht erfüllt" : "\(count) Kriterien nicht erfüllt"
        }

        // ListRowLabel
        static let rowDone = "erledigt"

        // TrialCard und AITag
        static let evaluating = "Wird ausgewertet …"
        /// Zusatz zu „6 Kriterien offen“, wenn ein Teil nicht automatisch prüfbar ist (Bauplan 6.3).
        static let partlyNotCheckable = ", teils nicht prüfbar"
        /// Fuß ohne offene Kriterien bei voller Abdeckung (nie „0 von 0“).
        static let noneOpen = "Keine Kriterien offen"
        /// Fuß, wenn kein Kriterium automatisch prüfbar ist.
        static let notCheckable = "Nicht automatisch prüfbar"
        static let aiTag = "KI"
        /// Merken-Knopf der Karte: „COPERNICUS merken“.
        static func save(_ identifier: String) -> String {
            "\(identifier) merken"
        }
        /// „COPERNICUS von der Merkliste entfernen“.
        static func unsave(_ identifier: String) -> String {
            "\(identifier) von der Merkliste entfernen"
        }

        // PlaceLine.text(trial:match:)
        /// „Stuttgart · ca. 288 km“ (Entfernung aus `ResultsFormat.distance(km:)`).
        static func nearestSite(city: String, distance: String) -> String {
            "\(city) · \(distance)"
        }
        /// „3 Zentren in Deutschland“, „1 Zentrum in Deutschland“.
        static func recruitingSites(_ count: Int) -> String {
            count == 1 ? "1 Zentrum in Deutschland" : "\(count) Zentren in Deutschland"
        }
        static let noRecruitingSite = "Kein rekrutierendes Zentrum in Deutschland"
    }

    // MARK: Stations of „Mein Weg“ (PathStation.title)

    enum Stations {
        static let aboutYou = "Über Sie"
        static let disease = "Erkrankung"
        static let findings = "Befunde"
        static let therapies = "Therapien"
        static let home = "Wohnort"
    }

    // MARK: Info

    enum Info {
        static let title = "Info"
        static let methodology = "Methodik und Qualität"
        static let aboutData = "Über die Daten"
        static let licenses = "Quellen und Lizenzen"
        static let imprint = "Impressum"
        static let privacyPolicy = "Datenschutzerklärung"
        static let reportProblem = "Fehler melden"
        static let reportProblemFooter = "Öffnet eine E-Mail-Vorlage in Ihrer Mail-App. Sie enthält keine Profildaten. Bitte schicken Sie uns keine Gesundheitsdaten."
        static let placeholderMarker = "PLATZHALTER – vor der Veröffentlichung ersetzen"
        static let legalEntityPlaceholder = "[Rechtsträger eintragen]"
        static let supportEmailPlaceholder = "[support@domain]"
        static let mailUnavailable = "Auf diesem iPhone ist keine Mail-App eingerichtet."
    }

    // MARK: Quality numbers (Stufe 1, docs/stufe-1-bericht.md)

    enum Quality {
        static let trials = "25"
        static let criteria = "394"
        static let correct = "81,5 %"
        static let severeErrors = "2,0 %"
        static let kappa = "0,65"
        static let agreement = "89,5 %"
    }

    // MARK: Errors

    enum Errors {
        static let generic = "Das hat leider nicht geklappt. Bitte versuchen Sie es erneut."
        static let saveFailed = "Ihre Änderung konnte nicht gespeichert werden. Bitte versuchen Sie es erneut."
        static let deleteFailed = "Die Daten konnten nicht vollständig gelöscht werden. Bitte versuchen Sie es erneut."
        static let profileUnreadable = "Ihr gespeichertes Profil lässt sich nicht mehr öffnen. Das kann nach einer Wiederherstellung des iPhones passieren. Sie können eine Sicherung importieren oder alle Daten löschen und neu beginnen."
        static let noProfile = "Es ist noch kein Profil gespeichert."
        static let profileNewerVersion = "Ihr Profil wurde mit einer neueren App-Version gespeichert. Bitte aktualisieren Sie die App."
        static let profileTemporarilyUnavailable = "Ihr Profil lässt sich gerade nicht öffnen. Entsperren Sie Ihr iPhone und versuchen Sie es erneut."
        static let exportFailed = "Die Sicherung konnte nicht erstellt werden."
        static let importFileUnreadable = "Die Datei konnte nicht gelesen werden."
        static let importCorrupt = "Die Datei ist beschädigt oder keine Sicherung des Studienfinders."
        static let wrongRecoveryCode = "Der Wiederherstellungscode passt nicht zu dieser Sicherung."
        static let importUnsupportedVersion = "Diese Sicherung stammt aus einer neueren App-Version. Bitte aktualisieren Sie die App."
    }
}

// MARK: - External links

enum ExternalLinks {
    /// Registry page of a trial (opens in Safari).
    static func registry(nctId: String) -> URL? {
        URL(string: "https://clinicaltrials.gov/study/\(nctId)")
    }
}
