//  PathWording.swift
//  Studienfinder
//
//  Texte von „Mein Weg“, Steckbrief, Frage-Sheet und „Station erledigt“ (Bauplan 5.1–5.3). Die Wortlaute der
//  Fragen und Karten stehen im Fragenkatalog (PathQuestionCatalog+<Station>.swift). Sie-Form, keine Zahlen außer
//  Stationen und Fragen, keine Belohnung (Leitplanken).

import Foundation

enum PathWording {
    // MARK: Mein Weg (5.1)

    enum Path {
        static let title = "Mein Weg"
        static func progressTitle(_ completed: Int) -> String { "\(completed) von 5 Stationen" }
        static let progressText = "Je mehr Sie angeben, desto weniger bleibt offen."
        static let exampleTitle = "Fiktives Beispiel"
        static let exampleText = "Nur zum Ansehen – keine echten Patientendaten."
        static func openQuestions(_ count: Int) -> String { count == 1 ? "1 Frage" : "\(count) Fragen" }
        static let homeOpenDetail = "für Entfernungen"
        static let lockedDetail = "zuerst Erkrankung angeben"
        static let goalTitle = "Bereit fürs Arztgespräch"
        static let goalDetail = "Checkliste fürs Gespräch"
        static let start = "Weg starten"
        static func continueAt(_ station: String) -> String { "Weiter bei \(station)" }
        static let allDetails = "Alle Angaben ansehen"
    }

    // MARK: Steckbrief (5.2)

    enum Summary {
        static func sentence(_ station: PathStation) -> String {
            switch station {
            case .aboutYou: "Viele Studien haben Alters- oder Geschlechtsgrenzen."
            case .disease: "Studien suchen meist Menschen mit einer bestimmten Erkrankung."
            case .findings: "Befunde wie Stadium und Biomarker prüfen viele Studien."
            case .therapies: "Viele Studien fragen nach Vorbehandlungen."
            case .home: "Nur für die Entfernung zu Studienzentren."
            }
        }
        static let answerQuestions = "Fragen beantworten"
        static func continueWith(_ number: Int) -> String { "Weiter mit Frage \(number)" }
        static let reviewAgain = "Noch einmal durchgehen"
        static let lockedHint = "Zuerst die Erkrankung angeben."
        static let enterDisease = "Erkrankung angeben"
        static let moreHeader = "Mehr angeben"
        static let questionsHeader = "Ihre Angaben"
        static let rowHint = "Öffnet die Frage."
        static func editorSubtitle(_ section: ProfileSection, station: PathStation) -> String? {
            switch (section, station) {
            case (.exclusions, .aboutYou): "Schwangerschaft und Stillzeit"
            case (.exclusions, .disease): "Infektionen"
            case (.exclusions, .findings): "Hirnmetastasen"
            case (.diagnosis, .findings): "Stadium, Verlauf, Orte"
            default: nil
            }
        }
    }

    // MARK: Frage-Screen (5.3)

    enum Question {
        static let back = "Zurück"
        static let later = "Später weiter"
        /// Einzelfrage (R14): schließt, ohne den Fortsetzpunkt des Wegs zu ändern
        static let cancel = "Abbrechen"
        static let cancelHint = "Schließt die Frage. Bereits gespeicherte Antworten bleiben erhalten."
        static func station(_ title: String) -> String { "Station \(title)" }
        /// Kurzform des Fortschritts ab AX-Größen
        static func progressShort(current: Int, total: Int) -> String { "Frage \(current + 1) von \(total)" }
        static let next = "Weiter"
        /// Letzte Frage einer Einzelfrage (schließt das Sheet)
        static let finish = "Fertig"
        /// Letzte Frage im Weg oder beim Durchgehen (danach „Station … erledigt“)
        static let finishStation = "Station abschließen"
        static let exampleUnavailable = "Im Beispielprofil nicht verfügbar."
        static let mixedEditorLink = "Unter „Alle Angaben“ bearbeiten"
        static let chooseDate = "Datum"
        static let birthDate = "Geburtsdatum"
        static let takeDate = "Datum übernehmen"
        static let month = "Monat"
        static let year = "Jahr"
        static let chooseMonth = "Monat wählen"
        static let chooseYear = "Jahr wählen"
        static let monthAndYear = "Monat und Jahr"
        static let asOf = "Stand vom"
        static let numberPrompt = "Wert"
        static let change = "Ändern"
        static let percentShare = "Anteil in Prozent"
        static let percentShareOptional = "Anteil in Prozent (falls bekannt)"
        static let variant = "Genaue Veränderung (falls bekannt)"
        static let variantPlaceholder = "z. B. G719X"
        static let backHint = "Zur vorherigen Frage. Ihre Antworten bleiben gespeichert."
        static let laterHint = "Schließt die Fragen. Sie setzen später hier fort."
    }

    // MARK: Hinweiskästen (R6, R8)

    enum Notices {
        static func mixed(_ summary: String) -> String {
            "Ihre bisherigen Angaben passen auf keine Karte: \(summary). Wählen Sie neu oder bearbeiten Sie sie unter „Alle Angaben“."
        }
        static func willBeRemoved(_ value: String) -> String { "Ihre bisherige Angabe „\(value)“ wird entfernt." }
        static func sitesRemoved(_ names: [String]) -> String { "Diese Orte werden entfernt: \(names.joined(separator: ", "))." }
        static let savedSitesRemoved = "Gespeicherte Orte werden entfernt."
        static let stageIV = "Stadium IV heißt: Metastasen in anderen Körperteilen. Das wird übernommen."
        static let markerRemoved = "Der gespeicherte Befund wird entfernt."
        static func conditionsRemoved(_ names: [String]) -> String {
            "Diese Erkrankungen werden entfernt: \(names.joined(separator: ", "))."
        }
        static let derivedMetastatic = "aus Ihren Angaben übernommen"
    }

    // MARK: Antworten

    enum Answers {
        static let yes = "Ja"
        static let no = "Nein"
        static let unknown = "Weiß nicht"
        static let notSaying = "Möchte ich nicht angeben"
        static let open = "Noch offen"
        static func saved(_ value: String) -> String { "Gespeichert: \(value)" }
        static let showMore = "Weitere anzeigen"
        static func entries(_ count: Int) -> String {
            count == 0 ? "Keine eingetragen" : (count == 1 ? "1 Eintrag" : "\(count) Einträge")
        }
        static func values(_ count: Int) -> String { count == 1 ? "1 Wert" : "\(count) Werte" }
        static func treatments(_ count: Int) -> String { count == 1 ? "1 Behandlung" : "\(count) Behandlungen" }
    }

    // MARK: Station erledigt (5.3)

    enum Done {
        static func title(_ station: String) -> String { "Station \(station) erledigt" }
        static let text = "Ihre Angaben sind gespeichert."
        static func continueTo(_ station: String) -> String { "Weiter zu \(station)" }
        static let toPath = "Zu Mein Weg"
        static let allTitle = "Alle Stationen erledigt"
        static let diseaseOpenTitle = "Erkrankung noch offen"
        static let diseaseOpenText = "Ohne Erkrankung bleiben Befunde und Therapien gesperrt."
        static let enterDisease = "Erkrankung angeben"
    }

    // MARK: Rückfragen

    enum Dialogs {
        static let changeDiseaseTitle = "Erkrankung wechseln?"
        static let changeDiseaseMessage = "Stadium, Gewebeart, Verlauf, Beginn, Metastasen-Orte und die Angabe zu Hirnmetastasen der bisherigen Erkrankung werden entfernt. Biomarker und Behandlungen bleiben unter „Alle Angaben“ erhalten."
        static let changeDiseaseFromALSMessage = "Beginn und ALSFRS-R-Wert der bisherigen Erkrankung werden entfernt. Hilfsmittel, Biomarker und Behandlungen bleiben unter „Alle Angaben“ erhalten."
        static let changeDisease = "Wechseln"
        static let cancel = "Abbrechen"
        static func removeTitle(_ name: String) -> String { "\(name) entfernen?" }
        static let remove = "Entfernen"
        static let treatedNoMessage = "Sie haben schon Behandlungen eingetragen. Sie bleiben gespeichert."
        static let understood = "Verstanden"
        static let view = "Ansehen"
    }

    // MARK: Listen-Screens

    enum Lists {
        static let searchMore = "Weitere suchen"
        static let otherConditionsPicker = "Weitere Erkrankung"
        static let removeFirst = "Gespeicherte Erkrankungen erst entfernen"
        static let addLab = "Weiteren Wert hinzufügen"
        static let labNoValue = "Noch kein Wert"
        static let labEdit = "Wert bearbeiten"
        static let addTherapy = "Behandlung hinzufügen"
        static let saveTherapy = "Behandlung speichern"
        static let saveChanges = "Sichern"
        static let removeTherapy = "Entfernen"
        static let therapyEdit = "Behandlung"
        static let placeSearch = "Ort suchen"
        static let placeSearchPrompt = "Ort oder Postleitzahl"
        static let alreadyInTherapies = "steht schon unter Behandlungen"
        static let removeInAllDetails = "Entfernen unter „Alle Angaben“"
    }

    // MARK: Behandlung hinzufügen (TherapyAddFlow)

    enum Therapy {
        static let title = "Behandlung hinzufügen"
        static let skip = "Überspringen"
        static let next = "Weiter"
        static let stepKind = "Welche Art von Behandlung?"
        static let stepSubstances = "Welche Wirkstoffe?"
        static let stepWhen = "Wann?"
        static let stepSetting = "In welcher Situation?"
        static let stepOutcome = "Wie ist es verlaufen?"
        static func step(_ index: Int) -> String { "Schritt \(index) von 5" }
        static let substanceSearch = "Wirkstoff suchen"
        static let freeName = "Anderer Wirkstoff"
        static let freeNameAdd = "Hinzufügen"
        static let freeNamePlaceholder = "Name aus dem Arztbrief"
        static let kindUnknown = "Art nicht bekannt"
        static let removeHint = "Tippen entfernt den Wirkstoff"
        static let start = "Beginn"
        static let end = "Ende"
        static let ongoing = "Läuft noch"
        static let notKnown = "Nicht bekannt"
        /// Datenmodell ohne „beendet, Ende unbekannt“: ohne Enddatum gilt eine Behandlung als laufend
        static let noEndCountsAsOngoing = "Ohne Enddatum zählt die App die Behandlung als laufend."
        /// Rückfrage im Schritt „Wann?“, wenn weder „Läuft noch“ noch ein Ende angegeben ist (auch beim Überspringen)
        static let endQuestionTitle = "Läuft die Behandlung noch?"
        static let endQuestionMessage = "Ohne Enddatum zählt die App sie als laufend. Ist sie beendet, reicht ein ungefährer Monat."
        static let endQuestionOngoing = "Läuft noch"
        static let endQuestionEnter = "Ende angeben"
        static let line = "Therapielinie"
        static func lineTitle(_ number: Int) -> String { "\(number). Linie" }
        static let refine = "Genauer, falls bekannt"
        static let selected = "Gewählt"
    }
}
