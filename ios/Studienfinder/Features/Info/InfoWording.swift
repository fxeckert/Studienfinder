//  InfoWording.swift
//  Studienfinder
//
//  Texte des Info-Tabs und seiner Unterseiten (Bauplan 4.10). Vorhandene Texte (`Wording.Info`, `Wording.Quality`,
//  `Wording.Status`) stehen in Wording.swift (P0) und werden hier nur gelesen. Leitfaden wie dort: Anrede „Sie“,
//  keine Bewertung von Studien, keine Wirksamkeitsaussagen.

import Foundation

enum InfoWording {
    // MARK: Info (Startseite des Tabs)

    static let aboutSection = "Über den Studienfinder"
    static let legalSection = "Rechtliches"
    static let contactSection = "Kontakt und Einstellungen"

    static let methodologySubtitle = "Wie die Vorauswahl entsteht"
    static let aboutDataSubtitle = "Datenstand und gesperrte Studien"
    static let licensesSubtitle = "Herkunft der Studiendaten"
    static let reportProblemSubtitle = "E-Mail-Vorlage ohne Profildaten"
    static let settingsSubtitle = "Sichern, App-Sperre, Daten löschen"

    /// Hinweis unter „Fehler melden“ mit der vorläufigen Empfängeradresse.
    static var reportProblemFooter: String {
        "\(Wording.Info.reportProblemFooter) Empfängeradresse: \(Wording.Info.supportEmailPlaceholder) (\(Wording.Info.placeholderMarker))."
    }

    /// „Version 1.0 (1)“
    static func version(_ value: String) -> String {
        "Version \(value)"
    }

    // MARK: Methodik

    static let purposeTitle = "Wofür die App da ist"

    static let stepsTitle = "So entsteht die Vorauswahl"
    static let step1 = "Wir übernehmen rekrutierende Studien mit mindestens einem Studienzentrum in Deutschland aus dem öffentlichen Register ClinicalTrials.gov."
    static let step2 = "Ein KI-Sprachmodell übersetzt die Ein- und Ausschlusskriterien in prüfbare Regeln und schreibt deutsche Kurzfassungen. Auch die deutschen Kurztitel und Einzeiler der Studien hat eine KI erstellt („Kurztext von KI erstellt“). Der englische Originaltext bleibt erhalten und ist maßgeblich."
    static let step3 = "Auf Ihrem iPhone vergleicht ein fest eingebautes Regelwerk diese Regeln mit Ihren Angaben – ohne KI und ohne dass Ihre Angaben das Gerät verlassen."
    static let step4 = "Fehlt eine Angabe oder lässt sich ein Kriterium nicht automatisch prüfen, bleibt es „offen“. Offenes klärt das Studienzentrum."
    /// VoiceOver: „Schritt 2: …“
    static func stepAccessibility(_ number: Int, _ text: String) -> String {
        "Schritt \(number): \(text)"
    }

    static let sectionsTitle = "Die drei Abschnitte"

    /// Abschnitt zur Reihenfolge, angeglichen an Entscheidung E1 (Standard `.distance`, Bauplan 6.2).
    static let orderTitle = "Reihenfolge"
    static let orderDistance = "Innerhalb jedes Abschnitts nach Entfernung zum nächsten rekrutierenden Zentrum (Luftlinie). Ohne Wohnort alphabetisch. Die Reihenfolge ist keine Empfehlung."

    static let criteriaTitle = "Kriterien"
    static let criterionMet = "Nach Ihren Angaben erfüllt. Die Begründung steht beim Kriterium."
    static let criterionNotMet = "Nach Ihren Angaben nicht erfüllt. Die Begründung steht beim Kriterium; prüfen Sie den Originaltext."
    static let criterionOpen = "Eine Angabe fehlt, das Kriterium ist nicht automatisch prüfbar oder die Regel ist noch nicht ärztlich geprüft."

    static let qualityTitle = "Qualität der Aufbereitung (erste Prüfung)"
    static let qualityTrials = "Studien"
    static let qualityCriteria = "Kriterien"
    static let qualityCorrect = "korrekt"
    static let qualitySevere = "schwere Fehler"
    static var qualityText: String {
        "Alle \(Wording.Quality.criteria) Kriterien aus \(Wording.Quality.trials) Studien wurden nach einer festen Bewertungsanleitung geprüft. \(Wording.Quality.correct) waren korrekt aufbereitet. \(Wording.Quality.severeErrors) hatten einen schweren Fehler, also ein falsches sicheres Ergebnis „erfüllt“ oder „nicht erfüllt“; jeder dieser Befunde wurde von zwei unabhängigen Gegenprüfungen bestätigt."
    }
    static var qualityAgreement: String {
        "Eine zweite, unabhängige Bewertung von 8 Studien stimmte in \(Wording.Quality.agreement) der Urteile überein (Cohens κ = \(Wording.Quality.kappa)). Die Prüfungen erfolgten durch KI-Prüfer; eine ärztliche Prüfung einer neuen Stichprobe ist vor dem Start vorgesehen."
    }

    static let cautionTitle = "Vorsichtsregel"
    static var cautionText: String {
        "Solange die Regeln nicht ärztlich geprüft sind, zählt ein „nicht erfüllt“ bei Kriterien zur Grunderkrankung und zu Vortherapien nur als „offen“. Passt die Grunderkrankung nach Ihren Angaben nicht, erscheint die Studie unter „\(Wording.Status.unlikely)“ – sichtbar und mit Grund, damit Sie einen möglichen Aufbereitungsfehler selbst erkennen können."
    }

    // MARK: Über die Daten

    static let dataStatusTitle = "Datenstand"
    static let trialsInCatalog = "Studien im Katalog"
    static let generatedAt = "Erstellt am"

    static let changesTitle = "Änderungen gegenüber dem Register"
    static let changeSelection = "Auswahl: nur Studien, die Teilnehmende suchen und mindestens ein Studienzentrum in Deutschland haben."
    static let changeUnified = "Vereinheitlicht: Zentren, Kontakte, Altersgrenzen und Krankheitsbereiche (nach den MeSH-Begriffen des Registers)."
    static let changeAI = "Mit KI aufbereitet: Die Ein- und Ausschlusskriterien wurden in prüfbare Regeln übersetzt, dazu entstanden deutsche Kurzfassungen sowie deutsche Kurztitel und Einzeiler der Studien. Diese Aufbereitung kann Fehler enthalten."
    static let changeUnchanged = "Unverändert: Originaltitel, Originaltext der Kriterien und Kurzbeschreibung bleiben in der Sprache des Registers (meist Englisch) erreichbar."
    static let changeComputed = "Berechnet: Die Entfernung zum nächsten Zentrum ergibt sich aus den Ortsangaben des Registers und Ihrem gewählten Wohnort."
    static let changesFooter = "ClinicalTrials.gov ist nicht verantwortlich für diese Aufbereitung. Maßgeblich sind immer der Eintrag im Register und die Prüfung durch das Studienzentrum."

    static let suppressedTitle = "Gesperrte Studien"
    static let suppressedNone = "Derzeit ist keine Studie gesperrt."
    static let suppressedFooter = "Wird uns ein Fehler in der Aufbereitung einer Studie gemeldet, nehmen wir sie aus der Vorauswahl, bis er behoben ist. Gesperrte Studien erscheinen nicht in den Ergebnissen."
    static let openInRegistry = "Im Register öffnen"

    static let sourcesTitle = "Quellen"
    /// „abgerufen am 04.12.2026“
    static func retrievedAt(_ date: String) -> String {
        "abgerufen am \(date)"
    }

    // MARK: Quellen und Lizenzen

    static let noticeUnavailable = "Die Quellenangaben des Studienkatalogs sind gerade nicht verfügbar."
    static let softwareTitle = "Software"
    static let softwareText = "Die App verwendet nur Frameworks von Apple und keine Bibliotheken oder SDKs von Drittanbietern."
}
