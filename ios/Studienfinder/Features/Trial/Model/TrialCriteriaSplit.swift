//  TrialCriteriaSplit.swift
//  Studienfinder
//
//  Aufteilung der offenen Kriterien einer Studie (Bauplan 6.5) in „Können Sie beantworten“ und „Klärt das
//  Studienzentrum“. Jedes offene Kriterium zählt genau einmal: entweder in `answerableCount` oder in `centerCount`.
//  Die Zahlen beruhen nur auf der Engine-Auswertung; Notizen ändern sie nie.

import Foundation

struct TrialCriteriaSplit {
    /// Eindeutige fehlende Angaben der offenen Kriterien, in der Reihenfolge ihres ersten Auftretens.
    let missingLabels: [String]
    /// Offen, weil im Profil Angaben fehlen (`OpenReason.missingInfo`).
    let profileCriteria: [CriterionPresentation]
    /// Offen und mit einer Frage an die Person (`patientQuestion`), unabhängig vom Grund. Darf sich mit
    /// `profileCriteria` überschneiden: Die Notiz bleibt dann möglich, auch im Beispielmodus.
    let noteCriteria: [CriterionPresentation]
    /// Offen und weder in `profileCriteria` noch in `noteCriteria`.
    let centerCriteria: [CriterionPresentation]

    /// |profileCriteria ∪ noteCriteria|, je Kriterium-ID einmal gezählt.
    var answerableCount: Int {
        Set(profileCriteria.map(\.id)).union(noteCriteria.map(\.id)).count
    }

    var centerCount: Int { centerCriteria.count }

    init(criteria: [CriterionPresentation]) {
        let open = criteria.filter { $0.met == .unknown }
        let profile = open.filter { criterion in
            if case .missingInfo = criterion.openReason { return true }
            return false
        }
        let notes = open.filter { $0.patientQuestion != nil }
        let answerableIDs = Set(profile.map(\.id)).union(notes.map(\.id))

        var seen = Set<String>()
        missingLabels = profile.flatMap(\.missingLabels).filter { seen.insert($0).inserted }
        profileCriteria = profile
        noteCriteria = notes
        centerCriteria = open.filter { !answerableIDs.contains($0.id) }
    }
}
