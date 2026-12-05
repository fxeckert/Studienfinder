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
//    (fertig als `DisclaimerFooter`).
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

        static let possibleExplanation = "Nach Ihren Angaben ist kein automatisch ausgewertetes Kriterium sicher nicht erfüllt. Offene Punkte – auch Regeln, die noch nicht fachlich geprüft sind – klärt das Studienzentrum."
        static let unlikelyExplanation = "Nach Ihren Angaben ist mindestens ein Kriterium nicht erfüllt oder die Grunderkrankung passt wahrscheinlich nicht. Die Aufbereitung kann Fehler enthalten – deshalb sehen Sie diese Studien mit Grund."
        static let otherAreaExplanation = "Die Studie gehört laut Register zu einem anderen Krankheitsbereich als Ihre Diagnosen."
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
        static let purposeTitle = "Studien in Ihrer Nähe finden – als Vorauswahl"
        static let purposeBody = "Der Studienfinder vergleicht Ihre selbst eingegebenen Angaben mit den Ein- und Ausschlusskriterien öffentlich registrierter klinischer Studien, die in Deutschland Teilnehmende suchen."
        static let purposeNote = "Die App trifft eine Vorauswahl. Sie ist kein Medizinprodukt und gibt keine Empfehlung."

        static let limitsTitle = "Was Sie wissen sollten"
        static let limitsSource = "Die Studien stammen nur aus dem öffentlichen Register ClinicalTrials.gov. Studien, die nur in anderen Registern stehen, fehlen."
        static func limitsDataAsOf(_ date: CalendarDate?) -> String {
            "Der Datenstand ist fest: \(Wording.dataAsOf(date)). Änderungen im Register erscheinen erst mit einem neuen Datenstand."
        }
        static let limitsAI = "Die Ein- und Ausschlusskriterien wurden mit KI in prüfbare Regeln übersetzt. In einer Prüfung hatten rund 2 % der Kriterien einen schweren Fehler."
        static let limitsVisible = "Deshalb versteckt die App Studien nicht, die „Wahrscheinlich nicht passend“ sind, sondern zeigt sie sichtbar mit Grund."

        static let doctorTitle = "Sprechen Sie mit Ihrer Ärztin oder Ihrem Arzt"
        static let doctorBody = "Ob eine Teilnahme möglich und sinnvoll ist, entscheiden allein das Studienzentrum und Ihre Ärztin oder Ihr Arzt. Nehmen Sie die Vorauswahl gern mit in Ihr nächstes Gespräch."
        static let doctorNote = "Die App ersetzt keine ärztliche Beratung. Im Notfall wählen Sie 112."

        static let privacyTitle = "Ihre Daten bleiben bei Ihnen"
        static let privacyPromise = "Ihr Profil bleibt auf diesem iPhone, verschlüsselt. Es gibt kein automatisches Backup. Sichern Sie es bei Bedarf über Export."
        static let privacyNoAccount = "Kein Konto, keine Werbung, keine Nutzungsanalyse. Ihre Angaben werden nicht übertragen."

        static let choiceTitle = "Wie möchten Sie beginnen?"
        static let ownProfile = "Eigenes Profil anlegen"
        static let ownProfileDetail = "Sie geben Ihre Diagnosen, Befunde und Therapien selbst ein."
        static let exampleProfile = "Fiktives Beispielprofil ansehen"
        static let exampleProfileDetail = "Erfundene Personen zum Ausprobieren – keine echten Patientendaten."
        static let restoreBackup = "Sicherung wiederherstellen"
        static let fictionalMarker = "FIKTIV"
        static let confirm = "Ich habe verstanden"
        static let confirmSummary = "Die App trifft nur eine Vorauswahl. Die Eignung prüft nur das Studienzentrum."
        static let next = "Weiter"
        static let back = "Zurück"

        static func step(_ index: Int, of total: Int) -> String {
            "Schritt \(index) von \(total)"
        }
    }

    // MARK: Example profiles

    static let exampleBanner = "Fiktives Beispielprofil – keine echten Patientendaten"
    /// Shorter form of the marker for the accessibility text sizes.
    static let exampleBannerShort = "Fiktives Beispielprofil"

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
        static let importReplaceWarning = "Ihr aktuelles Profil auf diesem iPhone wird durch die Sicherung ersetzt."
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
        static let deleteAllMessage = "Ihr Profil und Ihre Selbstauskünfte werden von diesem iPhone gelöscht. Das lässt sich nicht rückgängig machen. Exportieren Sie Ihr Profil vorher, wenn Sie es behalten möchten."
        static let deleteAllFooter = "Löscht Ihr Profil, Ihre Selbstauskünfte und den Schlüssel. Danach beginnt die App von vorn."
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
        static let hideBanner = "Hinweise ausblenden"
        static let expiredBannerTitle = "Datenstand veraltet"
        static let degradedBannerTitle = "Eingeschränkter Betrieb"
    }

    // MARK: Tabs

    enum Tabs {
        static let results = "Ergebnisse"
        static let profile = "Profil"
        static let info = "Info"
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

    static let clinicalTrialsGov = URL(string: "https://clinicaltrials.gov")
}
