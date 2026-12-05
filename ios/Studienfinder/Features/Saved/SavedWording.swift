//  SavedWording.swift
//  Studienfinder
//
//  Texte der Merkliste, der „Fragen fürs Arztgespräch“ und von „Liste teilen oder drucken“ (Bauplan 6.7).
//  App-Texte in der Sie-Form; der geteilte Text (`SavedListComposer`) steht vollständig in der Ich-Form, weil ihn die
//  Person selbst weitergibt. Keine Eignungsaussage, keine Entwarnung, keine Erinnerung.

import Foundation

enum SavedWording {
    // MARK: Merkliste

    static let title = "Merkliste"
    static let emptyTitle = "Noch nichts gemerkt"
    static let emptyText = "Mit „Fürs Arztgespräch merken“ bei einer Studie landet sie hier."
    static let discover = "Studien entdecken"
    static let gone = "Nicht mehr im aktuellen Datenstand"
    static let remove = "Entfernen"
    static func removeAccessibility(_ nctId: String) -> String {
        "\(nctId) von der Merkliste entfernen"
    }
    static let doctorSection = "Fürs Arztgespräch"
    static let questions = "Fragen fürs Arztgespräch"
    /// „3 Fragen“, „1 Frage“.
    static func questionCount(_ count: Int) -> String {
        count == 1 ? "1 Frage" : "\(count) Fragen"
    }
    static let share = "Liste teilen oder drucken"
    static let shareOwnProfileOnly = "Mit eigenem Profil verfügbar"

    // MARK: Fragen fürs Arztgespräch

    static let questionsIntro = "Aus den offenen Kriterien Ihrer gemerkten Studien – zum Besprechen mit Ihrer Ärztin oder Ihrem Arzt."
    static let noOpenCriteria = "Laut Ihren Angaben sind keine Kriterien offen."
    static let questionsHeading = "Fragen"
    static let notesHeading = "Ihre Notizen"
    /// „Ihre Notiz: Ja – Haben Sie …?“
    static func note(_ answer: String, question: String) -> String {
        "Ihre Notiz: \(answer) – \(question)"
    }

    // MARK: Teilen oder drucken

    static let shareExampleText = "Teilen und Drucken gibt es nur mit eigenem Profil. Das fiktive Beispiel verlässt die App nicht."
    static let shareWarning = "Der Text verlässt die App und lässt Rückschlüsse auf Ihre Erkrankung zu. Prüfen Sie ihn vorher."
    static let sharePersonalToggle = "Einordnung mit Grund, Entfernungen und meine Notizen einfügen"
    static let sharePreview = "Vorschau"
    static let shareSend = "Teilen"
    static let sharePrint = "Drucken"
    static let shareCopy = "Kopieren"
    static let copied = "Kopiert – nur auf diesem iPhone, nach 10 Minuten gelöscht."
    static let printJobName = "Studien zum Besprechen"

    // MARK: Geteilter Text (Ich-Form, SavedListComposer)

    static func shareHeading(dataAsOf: String) -> String {
        "Studien zum Besprechen – Vorauswahl aus der App Studienfinder (\(dataAsOf))"
    }
    static let shareIntro = "Die Auswahl beruht auf meinen eigenen Angaben und einer KI-Aufbereitung der Registertexte. Die Eignung prüft nur das Studienzentrum."
    static let shareOriginalTitle = "Originaltitel"
    static let shareShortTitle = "Kurztitel (von KI erstellt)"
    static let shareClassification = "Einordnung"
    static func shareSites(recruiting: Int) -> String {
        "Zentren in Deutschland: \(recruiting) rekrutierend"
    }
    static func shareNearest(facility: String?, city: String?, distance: String) -> String {
        let place = [facility, city].compactMap(\.self).joined(separator: ", ")
        return place.isEmpty ? "; nächstes: \(distance)" : "; nächstes: \(place) (\(distance))"
    }
    static let shareRegister = "Register"
    static let shareQuestions = "Fragen:"
    static let shareNotes = "Meine Notizen:"
    static func shareGone(_ nctId: String) -> String {
        "\(nctId) – nicht mehr im aktuellen Datenstand"
    }

    // MARK: Notizen

    /// Antwort einer Notiz: „Ja“, „Nein“, „Weiß nicht“.
    static func answer(_ note: SelfAssessmentNote) -> String {
        switch note {
        case .yes: Wording.Components.yes
        case .no: Wording.Components.no
        case .unknown: Wording.Components.unknown
        }
    }
}
