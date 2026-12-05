//  TrialCardModel+Make.swift
//  Studienfinder
//
//  Fabrik der Studienkarte (Bauplan 6.0 TrialCardModel, 6.3). Titel, Kennung und KI-Merkmal aus `TrialDisplay`,
//  Piktogramm aus `TrialTopic`, Ort aus `PlaceLine.text(trial:match:)`, Fuß nach 6.3:
//  • „Möglicherweise passend“: „{n} Kriterien offen“ (+ „, teils nicht prüfbar“), „Keine Kriterien offen“ oder
//    „Nicht automatisch prüfbar“ – nie „0 von 0“, nie Prozent, nie „Punkte“
//  • „Wahrscheinlich nicht passend“ und „Anderer Krankheitsbereich“: Kurzgrund (`CardReason`, Sie-Form)
//  • `match == nil` (Eintrag im Katalog, aber noch nicht ausgewertet): kein Status, Fuß „Wird ausgewertet …“, kein Ort

import Foundation
import StudienfinderCore
import Catalog

extension TrialCardModel {
    /// Karte aus Katalogeintrag und Auswertung. Aufrufer übergeben mindestens eines von beiden; ohne Katalogeintrag
    /// stehen Registertitel und NCT-Nummer aus dem Match da. Auf dem Main Actor, weil `PlaceLine.text` zur View gehört.
    @MainActor
    init(trial: TrialEntry?, match: TrialMatch?) {
        let nctId = trial?.nctId ?? match?.nctId ?? ""
        let heading: TrialDisplay.Heading
        if let trial {
            heading = TrialDisplay.title(trial)
        } else if let title = ResultsFormat.nonEmpty(match?.title) {
            heading = TrialDisplay.Heading(text: title, isEnglish: true, isAIText: false)
        } else {
            heading = TrialDisplay.Heading(text: nctId, isEnglish: false, isAIText: false)
        }
        self.init(
            nctId: nctId,
            topic: trial.map(TrialTopic.forTrial) ?? .allgemein,
            title: heading.text,
            titleIsEnglish: heading.isEnglish,
            identifier: trial.map(TrialDisplay.identifier) ?? nctId,
            identifierLine: trial.map(TrialDisplay.identifierLine) ?? nctId,
            isAIText: heading.isAIText,
            section: match.map { ResultSection($0.status) },
            footer: match.map(Self.footer(for:)) ?? .evaluating,
            place: match.map { PlaceLine.text(trial: trial, match: $0) }
        )
    }

    /// Fuß nach Abschnitt (Bauplan 6.3).
    static func footer(for match: TrialMatch) -> Footer {
        switch ResultSection(match.status) {
        case .possible:
            let summary = TrialMatchSummary(match)
            switch summary.coverage {
            case .none:
                return .notCheckable
            case .full where summary.openCount == 0:
                return .noneOpen
            case .full:
                return .openCount(summary.openCount, partial: false)
            case .partial:
                return .openCount(summary.openCount, partial: true)
            }
        case .unlikely, .otherArea:
            // `CardReason` liefert für diese Abschnitte immer einen Text; der Rückfall ist nur ein Schutz.
            return .reason(CardReason.text(match: match) ?? ResultSection(match.status).explanation)
        }
    }
}
