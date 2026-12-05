//  DiscoverOrdering.swift
//  Studienfinder
//
//  Reihenfolge der Karten innerhalb jedes Abschnitts auf „Entdecken“ (Bauplan 6.2 Nr. 5, Entscheidung E1).
//  Standard `.distance`: nach Entfernung zum nächsten rekrutierenden Zentrum, ohne Entfernung zuletzt, ohne Wohnort
//  alphabetisch nach Kurztitel. `.engineRank` übernimmt die Reihenfolge von `model.sections` (Engine-`rank`,
//  unverändert) und gilt nur nach ausdrücklicher Entscheidung. Grund für den Standard: Der Engine-Rang sortiert nach
//  Anteil erfüllter Kriterien und wirkt wie eine verdeckte Treffer-Rangfolge (Leitplanken Z. 21–22).
//  Die Engine bleibt unverändert; sortiert wird nur die Anzeige.

import Foundation
import StudienfinderCore

enum DiscoverOrdering: Equatable, Sendable {
    /// E1 Variante A (Standard).
    case distance
    /// E1 Variante B (nur nach ausdrücklicher Entscheidung).
    case engineRank

    /// Der aktive Modus. Wechsel nur hier; beide Zweige sind getestet (`DiscoverOrderingTests`).
    static let current: DiscoverOrdering = .distance

    /// Zeile über den Abschnitten.
    var line: String {
        switch self {
        case .distance: DiscoverWording.orderingDistanceLine
        case .engineRank: DiscoverWording.orderingEngineLine
        }
    }

    /// Text des Info-Sheets hinter dem (i).
    var info: String {
        switch self {
        case .distance: DiscoverWording.orderingDistanceInfo
        case .engineRank: DiscoverWording.orderingEngineInfo
        }
    }

    /// Ordnet die Studien eines Abschnitts.
    /// - Parameters:
    ///   - matches: Studien eines Abschnitts in der Reihenfolge von `model.sections`.
    ///   - hasHome: Das Profil hat einen Wohnort (`profile.home != nil`).
    ///   - title: Kurztitel der Studie (`TrialDisplay.title(_:).text`, sonst Registertitel).
    func ordered(_ matches: [TrialMatch], hasHome: Bool, title: (TrialMatch) -> String) -> [TrialMatch] {
        switch self {
        case .engineRank:
            return matches
        case .distance:
            let keyed = matches.map { (match: $0, title: title($0), km: hasHome ? $0.nearestSite?.km : nil) }
            return keyed.sorted { lhs, rhs in
                switch (lhs.km, rhs.km) {
                case let (left?, right?) where left != right:
                    return left < right
                case (.some, nil):
                    return true
                case (nil, .some):
                    return false
                default:
                    let order = lhs.title.localizedStandardCompare(rhs.title)
                    if order != .orderedSame { return order == .orderedAscending }
                    return lhs.match.nctId < rhs.match.nctId
                }
            }
            .map(\.match)
        }
    }
}
