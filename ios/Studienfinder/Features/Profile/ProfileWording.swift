//  ProfileWording.swift
//  Studienfinder
//
//  Feste Texte des Profilbereichs (Leitfaden: docs/ios-app-spec.md, Abschnitt 1 – keine Eignungs- oder
//  Wirksamkeitsaussagen, Anrede „Sie“, ruhig und klar). Allgemeine Texte stehen in `Wording`.

import Foundation

/// Stufe des ECOG-Leistungsstatus mit eigener, laienverständlicher Beschreibung.
struct ProfileECOGLevel: Identifiable, Hashable, Sendable {
    let value: Int
    let title: String
    let detail: String

    var id: Int { value }
}

enum ProfileWording {
    static let title = "Alle Angaben"

    static let allDetailsIntro = "Ihre Angaben bleiben verschlüsselt auf diesem iPhone."
    static let intro = "Ihre Angaben bleiben verschlüsselt auf diesem iPhone. Je vollständiger Ihr Profil ist, desto weniger Kriterien bleiben offen."

    static func progress(complete: Int, total: Int) -> String {
        "\(complete) von \(total) Abschnitten vollständig"
    }

    // MARK: Beispielprofil

    /// Ein Satz unter der FIKTIV-Leiste (die Leiste sagt schon „fiktiv“, deshalb kein zweites Abzeichen)
    static let exampleNotice = "Beispielprofil – kann nicht bearbeitet werden."
    /// Nur-Lese-Ansicht eines Abschnitts ohne gespeicherte Angabe
    static let readOnlyEmpty = "Noch keine Angaben"

    // MARK: Bearbeiten

    static let save = "Speichern"
    static let cancel = "Abbrechen"
    static let discardTitle = "Änderungen verwerfen?"
    static let discard = "Verwerfen"
    static let keepEditing = "Weiter bearbeiten"
    static let add = "Hinzufügen"
    static let remove = "Entfernen"
    static let noProfileTitle = "Noch kein Profil"
    static let noProfileBody = "Legen Sie ein eigenes Profil an oder sehen Sie sich ein fiktives Beispiel an."
    static let unreadableTitle = "Profil nicht lesbar"
    static let unreadableBody = "Dieser Abschnitt konnte nicht geöffnet werden. Bitte versuchen Sie es erneut."
    static let rowHintEdit = "Öffnet das Formular."
    static let rowHintView = "Zeigt die Angaben an."
    static let unknownAnswer = "Weiß nicht"
    static let notTested = "Nicht getestet oder weiß nicht"
    static let dateHint = "Ein ungefähres Datum genügt."
    static let dateAdd = "Datum angeben"
    static func dateRemove(_ title: String) -> String { "\(title) entfernen" }
    static func partialDate(_ text: String) -> String { "Bisher gespeichert: \(text) (ungefähr)" }
    static let numberInvalid = "Bitte geben Sie eine Zahl ein."
    static func numberOutOfRange(_ low: String, _ high: String) -> String { "Bitte einen Wert zwischen \(low) und \(high) eingeben." }
    static let keyboardDone = "Fertig"
    static let notSpecified = "Nicht angegeben"
    static let chooseHint = "Bitte auswählen"

    // MARK: Basisdaten

    static func sexTitle(_ sex: String) -> String {
        switch sex {
        case "female": "weiblich"
        case "male": "männlich"
        default: sex
        }
    }

    static let sexFooter = "Studien unterscheiden nach dem biologischen Geschlecht. Ohne Angabe bleiben diese Kriterien offen."
    static let birthDateFooter = "Viele Studien haben Altersgrenzen."

    // MARK: Wohnort

    static let homeIntro = "Die App fragt nicht nach Ihrem Standort. Der gewählte Ort bleibt auf diesem iPhone und dient nur dazu, die Entfernung zu Studienzentren anzuzeigen."
    static let homeListFooter = "Fehlt Ihr Ort? Wählen Sie den nächstgelegenen größeren Ort."
    static let homeNone = "Keinen Ort angeben"
    static let homeSearchPrompt = "Ort oder Postleitzahl"
    static let homeUnavailable = "Die Ortsliste ist gerade nicht verfügbar."

    // MARK: Erkrankung

    static let diagnosisKindHeader = "Welche Erkrankung steht im Mittelpunkt?"
    static let diagnosisKindFooter = "Für Lungenkrebs, Brustkrebs und ALS gibt es geführte Fragen. Andere Erkrankungen wählen Sie aus einer Liste."
    static let histologyFooter = "Steht im Befund der Gewebeprobe (Pathologie), zum Beispiel „Adenokarzinom“."
    static let stageFooter = "Steht im Arztbrief, zum Beispiel „UICC-Stadium IVA“. Wenn Sie die genaue Stufe nicht kennen, wählen Sie „Weiß nicht“."
    static let statusFooter = "„Weiß nicht“ lässt die zugehörigen Kriterien offen. Die Angaben finden Sie meist im Arztbrief."
    static let metastasesHeader = "Wo wurden Metastasen festgestellt?"
    static let metastaticDerivedFromSites = "„Ja“ ist aus den gespeicherten Metastasen-Orten übernommen, aber noch nicht gespeichert. Bis dahin gilt für die Suche „Weiß nicht“. Bitte prüfen und mit „Speichern“ bestätigen."
    static func metastasisSitesDiscarded(_ names: [String]) -> String {
        "Beim Speichern werden die gewählten Metastasen-Orte (\(names.joined(separator: ", "))) verworfen, weil die Frage nach Fernmetastasen nicht mit „Ja“ beantwortet ist. Mit „Ja“ bleiben sie erhalten."
    }
    static let chooseDiagnosis = "Erkrankung auswählen"
    static let chooseDiagnosisHint = "Bitte wählen Sie Ihre Erkrankung aus der Liste."
    static let diagnosisMissingInList = "Fehlt Ihre Erkrankung? Dann kann die App sie noch nicht automatisch berücksichtigen. Besprechen Sie sie mit dem Studienzentrum."
    static let alsOnsetFooter = "Viele ALS-Studien fragen, wie lange die ersten Beschwerden zurückliegen."
    static let alsfrsFooter = "Der ALSFRS-R-Wert beschreibt Alltagsfähigkeiten mit 0 bis 48 Punkten. Ihre ALS-Ambulanz kann ihn Ihnen nennen."
    static let alsTherapyHint = "Beginn, Ende und weitere Medikamente tragen Sie unter „Therapien“ ein."
    static func alsMedicationQuestion(_ name: String) -> String { "Ich nehme derzeit \(name) ein" }
    static func alsMedicationPresent(_ name: String) -> String { "\(name): unter „Therapien“ eingetragen" }

    // MARK: Biomarker

    static let biomarkerNoDiagnosis = "Wählen Sie zuerst unter „Erkrankung“ Ihre Grunderkrankung. Dann zeigt die App die passenden Biomarker. Weitere Befunde können Sie unten eintragen."
    static let biomarkerFooter = "Die Angaben stehen im Befund der Molekularpathologie oder im Arztbrief."
    static let otherBiomarkersFooter = "Weitere Befunde, zum Beispiel BRAF, MET, RET oder MSI."
    static let pdl1ValueMissing = "Bitte tragen Sie den Wert in Prozent ein."

    // MARK: Pflichtfragen

    static let exclusionsFooter = "Viele Studien schließen diese Erkrankungen aus. „Nein“ bedeutet: trifft sicher nicht zu. „Weiß nicht“ lässt die Kriterien offen."
    static let pregnancyHeader = "Schwangerschaft und Stillzeit"

    // MARK: Weitere Erkrankungen

    static let otherConditionsFooter = "Zum Beispiel Bluthochdruck, Diabetes oder eine frühere Krebserkrankung. Studien fragen oft danach."
    static let otherConditionsEmpty = "Noch keine weiteren Erkrankungen eingetragen."

    // MARK: Therapien

    static let therapiesHeader = "Bisherige und laufende Behandlungen"
    static let therapiesFooter = "Tragen Sie jede Behandlung einzeln ein – auch Operationen, Bestrahlungen und laufende Medikamente. Die Angaben stehen meist im Arztbrief."
    static let therapiesEmpty = "Noch keine Behandlungen eingetragen."
    static let therapyLabelFooter = "Optional. Ohne Eingabe verwendet die App die Namen der Wirkstoffe."

    // MARK: Laborwerte

    static let labsHeader = "Labor- und Messwerte"
    static let labsFooter = "Übernehmen Sie die Werte mit Einheit aus Ihrem letzten Befund. Werte, die älter als 6 Monate sind, berücksichtigt die App nicht."
    static let labsEmpty = "Noch keine Werte eingetragen."
    static let labOutdated = "Älter als 6 Monate – wird nicht berücksichtigt"
    static let labValueMissing = "Wert fehlt – bitte ergänzen oder den Eintrag entfernen"
    static let labUpperLimitFooter = "Der obere Normwert steht im Befund neben dem Ergebnis. Studien vergleichen oft mit einem Vielfachen davon."
    static let labLowerLimitFooter = "Der untere Normwert steht im Befund neben dem Ergebnis."

    // MARK: Leistungsstatus

    static let performanceHeader = "Wie sehr schränkt die Erkrankung Ihren Alltag ein?"
    static let performanceFooter = "Diese Einteilung (ECOG) verwenden fast alle Krebsstudien. Wenn Ihr Arztbrief einen ECOG-Wert nennt, übernehmen Sie diesen."
    static let ecogLevels: [ProfileECOGLevel] = [
        ProfileECOGLevel(value: 0, title: "ECOG 0", detail: "Voll aktiv, keine Einschränkungen im Alltag."),
        ProfileECOGLevel(value: 1, title: "ECOG 1", detail: "Bei körperlich anstrengenden Tätigkeiten eingeschränkt; leichte Arbeit, etwa im Haushalt oder Büro, ist möglich."),
        ProfileECOGLevel(value: 2, title: "ECOG 2", detail: "Selbstversorgung ist möglich, Arbeiten nicht; mehr als die Hälfte des Tages auf den Beinen."),
        ProfileECOGLevel(value: 3, title: "ECOG 3", detail: "Selbstversorgung nur eingeschränkt möglich; mehr als die Hälfte des Tages im Bett oder Sessel."),
        ProfileECOGLevel(value: 4, title: "ECOG 4", detail: "Vollständig auf Hilfe angewiesen und ganz an Bett oder Sessel gebunden."),
    ]
    static let ecogUnknown = "Weiß nicht oder keine Angabe"
    static let scoreDate = "Stand vom"
    static let scoreDateFooter = "Wann wurde der Wert zuletzt bestimmt? Ein ungefähres Datum genügt."

    // MARK: Gebärfähigkeit und Wechseljahre

    static let childbearingQuestion = "Könnten Sie derzeit schwanger werden?"
    static let childbearingHelp = "„Nein“ zum Beispiel nach den Wechseljahren oder nach einer Operation, die eine Schwangerschaft ausschließt."
    static let postmenopausalQuestion = "Liegen die Wechseljahre hinter Ihnen?"
    static let postmenopausalHelp = "Das heißt: seit mindestens 12 Monaten keine Regelblutung ohne andere Ursache."
    static let reproductiveFooter = "Viele Studien verlangen eine sichere Verhütung, wenn eine Schwangerschaft möglich ist."
    static let reproductiveMale = "Diese Fragen betreffen Sie laut Ihren Basisdaten nicht."

    // MARK: Vollständigkeit

    static let completenessConditionsToggle = "Meine Erkrankungen sind vollständig"
    static let completenessTherapiesToggle = "Meine Behandlungen und regelmäßigen Medikamente sind vollständig"
    static let completenessConditionsFooter = "Bestätigen Sie dies nur, wenn Sie alle bekannten Erkrankungen eingetragen haben. Dann wertet die App fehlende Erkrankungen als „nicht vorhanden“. Ohne Bestätigung bleiben solche Kriterien offen."
    static let completenessTherapiesFooter = "Bestätigen Sie dies nur, wenn Sie alle bisherigen Behandlungen und alle Medikamente eingetragen haben, die Sie regelmäßig nehmen. Dann wertet die App fehlende Behandlungen als „nicht vorhanden“. Ohne Bestätigung bleiben solche Kriterien offen."
}
