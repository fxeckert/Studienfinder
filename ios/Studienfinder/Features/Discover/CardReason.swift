//  CardReason.swift
//  Studienfinder
//
//  Kurzgrund einer Studienkarte in den Abschnitten „Wahrscheinlich nicht passend“ und „Anderer Krankheitsbereich“
//  (Bauplan 6.3). Die Zusammenfassung des entscheidenden Kriteriums (`summaryDe`) steht wörtlich (A8), es gibt keine
//  zusätzliche Paraphrase. `.you` gilt für alle Screens, `.me` nur für den Teilen-Text der Merkliste (6.7, Ich-Form).
//  Kein „Ausschluss“ allein (liest sich als Urteil über die Person), keine Prozente.
//  Die Ortszeile ist nicht Teil des Kurzgrunds: Sie kommt immer aus `PlaceLine.text(trial:match:)`.

import Foundation
import StudienfinderCore

enum CardReason {
    /// Sie-Form für die App, Ich-Form für den geteilten Text.
    enum Perspective {
        case you
        case me
    }

    /// Kurzgrund oder nil (Abschnitt „Möglicherweise passend“: dort gibt es keinen Grund, sondern den Fuß).
    /// - Parameter criteria: die ausgewerteten Kriterien der Studie (`match.results` als `CriterionPresentation`).
    static func text(match: TrialMatch, criteria: [CriterionPresentation], perspective: Perspective = .you) -> String? {
        switch match.status {
        case .eligible, .possiblyEligible:
            return nil
        case .diagnosisMismatch:
            let diagnosis = criteria.first { $0.isPrimaryDiagnosisInclusion && ($0.met == .false || $0.coreRefuted) }
            guard let diagnosis else { return DiscoverWording.reasonDiagnosis(perspective: perspective) }
            return DiscoverWording.reasonDiagnosisWithCriterion(diagnosis.summary, perspective: perspective)
        case .notEligible:
            let failed = criteria.filter { $0.met == .false }
            guard let first = failed.first else { return DiscoverWording.reasonNotMetGeneric(perspective: perspective) }
            let line = first.isExclusion
                ? DiscoverWording.reasonExclusionApplies(first.summary, perspective: perspective)
                : DiscoverWording.reasonInclusionNotMet(first.summary, perspective: perspective)
            return failed.count > 1 ? line + DiscoverWording.reasonMore(failed.count - 1) : line
        case .areaMismatch:
            return DiscoverWording.reasonOtherArea
        }
    }

    /// Bequemer Aufruf mit den Kriterien aus dem Match.
    static func text(match: TrialMatch, perspective: Perspective = .you) -> String? {
        text(match: match, criteria: match.results.map(CriterionPresentation.init), perspective: perspective)
    }
}
