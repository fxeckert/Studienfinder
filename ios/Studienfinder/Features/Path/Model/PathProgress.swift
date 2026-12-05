//  PathProgress.swift
//  Studienfinder
//
//  Fortschritt des Wegs auf „Mein Weg“ (Bauplan 5.6). Signatur eingefroren (13.4); P2 ersetzt nur den Rumpf.
//
//  P0-Platzhalter: grobe Ableitung ohne Fragenkatalog. Je Station stehen nur die Fragen, die immer (bzw. mit
//  Grunderkrankung) anwendbar sind; „beantwortet“ heißt Eintrag im Fragenfluss oder gespeicherter Wert
//  (`hasPrimaryDisease`, Felder des Profils, Ausfüllstand aus `ProfileOverviewSummary`):
//  • Über Sie: `about.birth` (Geburtsdatum), `about.sex` (Geschlecht)
//  • Erkrankung: `disease.primary` (nur mit Grunderkrankung beantwortet, auch nach „Weiß nicht“ offen)
//  • Befunde: `findings.labs` (Laborwerte), gesperrt ohne Grunderkrankung
//  • Therapien: `therapies.treated` (Behandlungen), gesperrt ohne Grunderkrankung
//  • Wohnort: `home.place` (Ort gewählt)

import Foundation
import StudienfinderCore
import ProfileStore

struct PathProgress: Equatable {
    struct Station: Identifiable, Equatable {
        let station: PathStation
        let applicableIDs: [String]
        let answeredIDs: Set<String>
        let isLocked: Bool

        var remaining: Int { applicableIDs.count - applicableIDs.filter(answeredIDs.contains).count }
        /// Erledigt: nicht gesperrt und keine offene Frage.
        var isDone: Bool { !isLocked && remaining == 0 }
        var id: PathStation { station }
    }

    /// Immer 5, in Wegreihenfolge.
    let stations: [Station]
    private let flowResumeQuestionID: String?
    private let hasFlowEntries: Bool
    private let isExample: Bool

    /// Erledigte Stationen 0…5.
    var completedCount: Int { stations.filter(\.isDone).count }

    /// Erste nicht erledigte, nicht gesperrte Station.
    var nextStation: PathStation? {
        stations.first { !$0.isDone && !$0.isLocked }?.station
    }

    /// Ziel von `.resume`: der gespeicherte Fortsetzpunkt, falls anwendbar und offen, sonst die erste offene Frage
    /// der nicht gesperrten Stationen. nil = nichts offen (oder Beispielprofil).
    var resumeQuestionID: String? {
        guard !isExample else { return nil }
        let open = stations.filter { !$0.isLocked }
            .flatMap { station in station.applicableIDs.filter { !station.answeredIDs.contains($0) } }
        if let flowResumeQuestionID, open.contains(flowResumeQuestionID) {
            return flowResumeQuestionID
        }
        return open.first
    }

    var hasAnyAnswer: Bool {
        hasFlowEntries || stations.contains { !$0.answeredIDs.isEmpty }
    }

    init(profile: Profile, flow: QuestionFlowState, placeName: String?, isExample: Bool) {
        let hasPrimaryDisease = AppModel.hasPrimaryDisease(profile)
        let summary = ProfileOverviewSummary(profile: profile, placeName: placeName)
        let flowAnswered = Set(flow.answeredQuestionIDs)

        func station(_ station: PathStation, locked: Bool, _ questions: [(id: String, stored: Bool)]) -> Station {
            let answered = questions.filter { question in
                // Ausnahme `disease.primary`: ohne Grunderkrankung offen, auch wenn „Weiß nicht“ gespeichert ist.
                if question.id == "disease.primary" { return hasPrimaryDisease }
                return question.stored || flowAnswered.contains(question.id)
            }
            return Station(
                station: station, applicableIDs: questions.map(\.id), answeredIDs: Set(answered.map(\.id)),
                isLocked: locked
            )
        }

        let locked = !hasPrimaryDisease
        stations = [
            station(.aboutYou, locked: false, [
                ("about.birth", profile.birthDate != nil),
                ("about.sex", profile.sex != nil),
            ]),
            station(.disease, locked: false, [
                ("disease.primary", hasPrimaryDisease),
            ]),
            station(.findings, locked: locked, [
                ("findings.labs", summary.info(for: .labs).status != .open),
            ]),
            station(.therapies, locked: locked, [
                ("therapies.treated", summary.info(for: .therapies).status != .open),
            ]),
            station(.home, locked: false, [
                ("home.place", placeName != nil),
            ]),
        ]
        flowResumeQuestionID = flow.resumeQuestionID
        hasFlowEntries = !flow.answeredQuestionIDs.isEmpty
        self.isExample = isExample
    }
}
