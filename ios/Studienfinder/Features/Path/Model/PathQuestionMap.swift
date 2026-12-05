//  PathQuestionMap.swift
//  Studienfinder
//
//  Fehlende Angabe der Engine (`CriterionResult.missing`) → Frage-ID des Wegs (Bauplan 5.8). Signatur eingefroren
//  (13.4); P2 ersetzt den Rumpf durch die Zuordnungstabelle.
//
//  P0-Platzhalter: liefert immer nil. `PathQuestionSheet` öffnet dann den Detail-Editor des Abschnitts aus
//  `ProfileSection.forMissingLabel(_:profile:)` (Rückfall, wie später für „Details zu …“).

import StudienfinderCore

enum PathQuestionMap {
    static func questionID(forMissingLabel label: String, profile: Profile) -> String? {
        nil
    }
}
