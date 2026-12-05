//  SettingsWording.swift
//  Studienfinder
//
//  Neue Texte der Einstellungen (Bauplan 4.4). Die vorhandenen Texte stehen weiter in `Wording.Settings` (P0) und
//  werden hier nur gelesen. Leitfaden wie in Wording.swift: Anrede „Sie“, ruhig, keine Bewertung.

import Foundation

enum SettingsWording {
    // Beispielprofil (nur im Beispielmodus)
    static let exampleSection = "Beispielprofil"
    static let switchExample = "Anderes Beispiel ansehen"
    static let switchExampleSubtitle = "Fiktive Personen zum Ausprobieren"
    static let switchExampleTitle = "Anderes Beispiel ansehen?"
    static let switchExampleMessage = "Gemerkte Studien und Notizen des aktuellen Beispiels werden verworfen."
    /// „Beispiel: Brustkrebs, hormonrezeptorpositiv“
    static func exampleOption(_ title: String) -> String {
        "Beispiel: \(title)"
    }
    static let exampleFooter = "Alle Angaben im Beispiel sind erfunden – keine echten Patientendaten."
    static let cancel = "Abbrechen"

    // Sichern
    static let exportSubtitle = "Verschlüsselt, mit Wiederherstellungscode"
    static let exportRunning = "Sicherung wird erstellt …"
    static let importSubtitle = "Aus einer Sicherungsdatei"

    // Schutz
    /// „Verfügbar: Face ID oder Gerätecode.“
    static func appLockMethods(_ methods: String) -> String {
        "Verfügbar: \(methods)."
    }

    // Studienkatalog
    static let refreshRunning = "Daten werden aktualisiert …"

    // Import
    static let importFileLabel = "Datei"
}
