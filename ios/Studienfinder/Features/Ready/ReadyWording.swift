//  ReadyWording.swift
//  Studienfinder
//
//  Texte von „Bereit fürs Arztgespräch“ (Bauplan 6.8). Keine Fortschrittsaufforderung, keine Belohnung für ein
//  Ergebnis, keine Erinnerung.

import Foundation

enum ReadyWording {
    static let title = "Bereit fürs Arztgespräch"
    static let text = "Eine Checkliste fürs Gespräch. Nichts davon ist Pflicht."

    /// „Mein Weg: 3 von 5 Stationen“.
    static func path(completed: Int, total: Int) -> String {
        "\(Wording.Tabs.path): \(completed) von \(total) Stationen"
    }
    /// Beispielprofil: kein Fortschritt (Bauplan 4.5).
    static let pathExample = Wording.Tabs.path
    static let pathExampleDetail = "Fiktives Beispiel – nur zum Ansehen"

    static let saved = Wording.Tabs.saved
    /// „3 Studien“, „1 Studie“.
    static func savedCount(_ count: Int) -> String {
        count == 1 ? "1 Studie" : "\(count) Studien"
    }
    static let savedEmpty = "Noch nichts gemerkt"

    static let questions = "Fragen fürs Arztgespräch"
    /// „3 Fragen“, „1 Frage“.
    static func questionCount(_ count: Int) -> String {
        count == 1 ? "1 Frage" : "\(count) Fragen"
    }
    static let share = "Liste teilen oder drucken"
}
