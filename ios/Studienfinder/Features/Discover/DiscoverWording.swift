//  DiscoverWording.swift
//  Studienfinder
//
//  Texte des Tabs „Entdecken“ (Bauplan 6.2, 6.3). Statusnamen und Erklärungen der Abschnitte kommen aus
//  `Wording.Status` (über `ResultSection.title`/`.explanation`), Fußtexte der Karte aus `Wording.Components`.
//  Ansprache „Sie“, keine Scores, keine Prozente, keine Eignungsaussage.

import Foundation

enum DiscoverWording {
    /// Seitentitel (groß, Bauplan 6.2 Nr. 1).
    static let title = "Studien entdecken"

    // MARK: Reihenfolge (DiscoverOrdering)

    static let orderingDistanceLine = "Nach Entfernung sortiert"
    static let orderingDistanceInfo = "Innerhalb jedes Abschnitts nach Entfernung zum nächsten rekrutierenden Zentrum (Luftlinie). Ohne Wohnort alphabetisch. Die Reihenfolge ist keine Empfehlung."
    static let orderingEngineLine = "Reihenfolge"
    static let orderingEngineInfo = "Innerhalb jedes Abschnitts stehen zuerst Studien, deren automatisch ausgewertete Kriterien alle erfüllt sind, dann solche, deren Grunderkrankung laut Ihren Angaben übereinstimmt, dann nach Anteil erfüllter Kriterien und zuletzt nach Entfernung. Die Reihenfolge ist keine Empfehlung und sagt nichts darüber, ob eine Teilnahme möglich ist."
    static let orderingInfoTitle = "Reihenfolge"
    static let orderingInfoButton = "Erklärung zur Reihenfolge"

    // MARK: Wohnort

    static let addPlace = "Wohnort angeben, um Entfernungen zu sehen"

    // MARK: Leere Abschnitte

    static let emptyPossible = "Laut Ihren Angaben derzeit keine Studie möglicherweise passend."
    static let emptyPossibleSeeBelow = "Die Gründe stehen bei den Studien unten."
    static let showAnswers = "Angaben ansehen"
    static let emptySection = "Keine Studien in diesem Abschnitt."

    /// Text des leeren Abschnitts „Möglicherweise passend“; verweist nur nach unten, wenn dort Studien stehen.
    static func emptyPossibleText(hasUnlikely: Bool) -> String {
        hasUnlikely ? "\(emptyPossible) \(emptyPossibleSeeBelow)" : emptyPossible
    }

    // MARK: Leerzustände

    static let noDiseaseTitle = "Ihr Weg beginnt hier"
    static let noDiseaseText = "Geben Sie zuerst Ihre Erkrankung an."
    static let noDiseaseAction = "Weg starten"

    // MARK: Info-Sheets

    static let done = "Fertig"

    // MARK: Kurzgrund (CardReason, Bauplan 6.3)

    static func reasonDiagnosisWithCriterion(_ summary: String, perspective: CardReason.Perspective) -> String {
        switch perspective {
        case .you: "Sucht „\(summary)“ – passt laut Ihren Angaben wahrscheinlich nicht zu Ihrer Grunderkrankung."
        case .me: "Sucht „\(summary)“ – passt laut meinen Angaben wahrscheinlich nicht zu meiner Grunderkrankung."
        }
    }

    static func reasonDiagnosis(perspective: CardReason.Perspective) -> String {
        switch perspective {
        case .you: "Die Grunderkrankung passt laut Ihren Angaben wahrscheinlich nicht."
        case .me: "Die Grunderkrankung passt laut meinen Angaben wahrscheinlich nicht."
        }
    }

    static func reasonInclusionNotMet(_ summary: String, perspective: CardReason.Perspective) -> String {
        switch perspective {
        case .you: "Einschlusskriterium laut Ihren Angaben nicht erfüllt: \(summary)"
        case .me: "Einschlusskriterium laut meinen Angaben nicht erfüllt: \(summary)"
        }
    }

    static func reasonExclusionApplies(_ summary: String, perspective: CardReason.Perspective) -> String {
        switch perspective {
        case .you: "Ausschlusskriterium trifft laut Ihren Angaben zu: \(summary)"
        case .me: "Ausschlusskriterium trifft laut meinen Angaben zu: \(summary)"
        }
    }

    /// Rückfall für „nicht passend“ ohne nicht erfülltes Kriterium in der Liste (kommt im Datenbestand nicht vor).
    static func reasonNotMetGeneric(perspective: CardReason.Perspective) -> String {
        switch perspective {
        case .you: "Laut Ihren Angaben ist mindestens ein Kriterium nicht erfüllt."
        case .me: "Laut meinen Angaben ist mindestens ein Kriterium nicht erfüllt."
        }
    }

    /// Zusatz bei mehreren nicht erfüllten Kriterien: „ (+2 weitere)“.
    static func reasonMore(_ count: Int) -> String {
        " (+\(count) weitere)"
    }

    static let reasonOtherArea = "Gehört laut Register zu einem anderen Krankheitsbereich."
}
