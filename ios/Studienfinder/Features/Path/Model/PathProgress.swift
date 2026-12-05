//  PathProgress.swift
//  Studienfinder
//
//  Fortschritt des Wegs auf „Mein Weg“ (Bauplan 5.6). Signatur eingefroren (13.4).
//
//  Regeln:
//  • Eine Frage ist beantwortet, wenn ihre ID in `flow.answeredQuestionIDs` steht oder `hasStoredValue` zutrifft.
//  • Ausnahme `disease.primary`: ohne Grunderkrankung (`AppModel.hasPrimaryDisease`) unbeantwortet, auch nach
//    „Weiß nicht“ – sonst stünde „Noch 0 Fragen“ bei einer nicht erledigten Station und `.resume` liefe ins Leere.
//  • Befunde und Therapien sind ohne Grunderkrankung gesperrt.
//  • Erledigt: nicht gesperrt und `remaining == 0`.
//  • `.resume`: zuerst `flow.resumeQuestionID`, falls anwendbar und unbeantwortet, sonst die erste unbeantwortete
//    anwendbare Frage in Wegreihenfolge (gesperrte Stationen übersprungen).
//  • Beispielprofil: kein Fortsetzpunkt; die Ansicht zeigt alle Stationen als „Beispiel“.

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

        /// Offene Fragen in Katalogreihenfolge.
        var openIDs: [String] { applicableIDs.filter { !answeredIDs.contains($0) } }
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

    /// Ziel von `.resume`; nil = nichts offen (oder Beispielprofil).
    var resumeQuestionID: String? {
        guard !isExample else { return nil }
        let open = stations.filter { !$0.isLocked }.flatMap(\.openIDs)
        if let flowResumeQuestionID, open.contains(flowResumeQuestionID) {
            return flowResumeQuestionID
        }
        return open.first
    }

    var hasAnyAnswer: Bool {
        hasFlowEntries || stations.contains { !$0.answeredIDs.isEmpty }
    }

    func station(_ station: PathStation) -> Station? {
        stations.first { $0.station == station }
    }

    /// Station einer Frage-ID.
    static func station(of questionID: String) -> PathStation? {
        PathQuestionCatalog.question(questionID)?.station
    }

    init(profile: Profile, flow: QuestionFlowState, placeName: String?, isExample: Bool) {
        let context = PathContext(profile: profile, flow: flow, placeName: placeName)
        self.init(context: context, isExample: isExample)
    }

    init(context: PathContext, isExample: Bool) {
        let locked = !context.hasPrimaryDisease
        stations = PathStation.allCases.map { station in
            let questions = PathQuestionCatalog.applicable(station, context)
            let answered = questions.filter { question in
                if question.id == "disease.primary" { return context.hasPrimaryDisease }
                return question.isAnswered(in: context)
            }
            return Station(
                station: station,
                applicableIDs: questions.map(\.id),
                answeredIDs: Set(answered.map(\.id)),
                isLocked: locked && (station == .findings || station == .therapies)
            )
        }
        flowResumeQuestionID = context.flow.resumeQuestionID
        hasFlowEntries = !context.flow.answeredQuestionIDs.isEmpty
        self.isExample = isExample
    }
}
