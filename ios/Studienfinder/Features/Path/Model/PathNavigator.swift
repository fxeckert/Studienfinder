//  PathNavigator.swift
//  Studienfinder
//
//  Reihenfolge im Fragenfluss (Bauplan 5.3, 5.5 R7, R11–R14, 5.6), ohne UI und ohne Speichern:
//  • Startpunkt je `PathRequest.Target`
//  • Vorausberechnung des Zustands nach einem „Weiter“ (`applying`, dieselbe Logik wie `AppModel.recordAnswer`)
//  • nächste Frage im Fluss-Modus (nächste offene der Station), im Durchgehen-Modus (nächste anwendbare) und im
//    Einzelfrage-Modus (nur neu anwendbare Folgefragen aus `dependents`)
//  • R7: Vor einer Frage, die über `ProfileDiagnosisDraft.apply` schreibt, kommt `findings.metastatic`, wenn der
//    Entwurf schon beim Öffnen vom gespeicherten Stand abweicht.
//
//  „Beantwortet“ heißt hier: Flow-Eintrag oder gespeicherter Wert (ohne die Ausnahme für `disease.primary` aus 5.6),
//  damit ein „Weiß nicht“ bei der Grunderkrankung im selben Aufruf nicht noch einmal gefragt wird.

import Foundation
import StudienfinderCore
import ProfileStore

enum PathNavigator {
    /// Modus eines Aufrufs.
    enum Mode: Equatable, Sendable {
        /// Weg oder Station: offene Fragen der Station, danach `StationDoneView`
        case flow
        /// „Noch einmal durchgehen“: alle anwendbaren Fragen der Station in Reihenfolge
        case review
        /// Einzelfrage (R14): die Frage und ihre neu anwendbaren Folgefragen, dann schließen
        case single
    }

    /// Nächster Schritt nach einem „Weiter“ bzw. beim Öffnen.
    enum Step: Equatable, Sendable {
        case question(String)
        case stationDone(PathStation)
        case allDone
        /// Rückfall auf den Detail-Editor (keine passende Frage, 5.8)
        case editor(ProfileSection)
        /// Einzelfrage-Modus fertig: Sheet schließen
        case finish
    }

    /// Startpunkt eines Aufrufs.
    struct Start: Equatable, Sendable {
        let step: Step
        let mode: Mode
        /// Einzelfrage-Modus: Fragen, die nach der ersten folgen (z. B. Vollständigkeit nach einer fehlenden Angabe)
        var queue: [String] = []
    }

    // MARK: Start

    static func start(for request: PathRequest, context: PathContext) -> Start {
        let progress = PathProgress(context: context, isExample: false)
        switch request.target {
        case .resume:
            if let id = progress.resumeQuestionID { return Start(step: .question(id), mode: .flow) }
            if progress.completedCount == PathStation.allCases.count { return Start(step: .allDone, mode: .flow) }
            return stationStart(progress.nextStation ?? .aboutYou, progress: progress, context: context)
        case .station(let station):
            return stationStart(station, progress: progress, context: context)
        case .question(let id):
            if PathQuestionCatalog.canAsk(id, context) {
                return Start(step: .question(id), mode: request.singleQuestion ? .single : .flow)
            }
            guard let station = PathProgress.station(of: id) else {
                return start(for: PathRequest(target: .resume), context: context)
            }
            let fallback = stationStart(station, progress: progress, context: context)
            return request.singleQuestion ? Start(step: fallback.step, mode: .single) : fallback
        case .missingLabel(let label):
            if let id = PathQuestionMap.questionID(forMissingLabel: label, profile: context.profile) {
                let followUps = PathQuestionMap.followUpQuestionIDs(after: id, profile: context.profile)
                return Start(step: .question(id), mode: .single, queue: followUps)
            }
            let text = label.trimmingCharacters(in: .whitespacesAndNewlines)
            return Start(step: .editor(ProfileSection.forMissingLabel(text, profile: context.profile)), mode: .single)
        }
    }

    /// Erste offene Frage der Station; ist keine offen, alle Fragen von vorn. Gesperrt → Grunderkrankung.
    static func stationStart(_ station: PathStation, progress: PathProgress, context: PathContext) -> Start {
        guard let info = progress.station(station), !info.isLocked else {
            return Start(step: .question("disease.primary"), mode: .flow)
        }
        if let open = info.openIDs.first { return Start(step: .question(open), mode: .flow) }
        if let first = info.applicableIDs.first { return Start(step: .question(first), mode: .review) }
        return Start(step: .stationDone(station), mode: .flow)
    }

    // MARK: Vorausberechnung

    /// Zustand nach dem Speichern von `write` für `questionID` (wie `AppModel.recordAnswer` bzw. `recordPlaceAnswer`).
    static func applying(_ write: PathWrite, questionID: String, to context: PathContext,
                         resumeAt: String? = nil) -> PathContext {
        var profile = context.profile
        write.mutate?(&profile)
        var flow = context.flow
        if !write.invalidating.isEmpty {
            flow.answeredQuestionIDs.removeAll { write.invalidating.contains($0) }
            flow.gateAnswers = flow.gateAnswers.filter { !write.invalidating.contains($0.key) }
        }
        flow.markAnswered(questionID)
        if let gate = write.gateAnswer { flow.gateAnswers[questionID] = gate }
        flow.resumeQuestionID = resumeAt
        var placeName = context.placeName
        if let newPlace = write.placeName { placeName = newPlace }
        return PathContext(profile: profile, flow: flow, placeName: placeName)
    }

    // MARK: Nächste Frage

    /// Nächster Schritt nach der Antwort auf `questionID`.
    /// - Parameters:
    ///   - before: Zustand vor dem Speichern (für die Folgefragen im Einzelfrage-Modus)
    ///   - after: Zustand nach dem Speichern
    ///   - queue: noch offene Folgefragen (Einzelfrage-Modus); wird ergänzt und verbraucht
    static func next(after questionID: String, mode: Mode, before: PathContext, after: PathContext,
                     queue: inout [String]) -> Step {
        switch mode {
        case .single:
            let followUps = newFollowUps(of: questionID, before: before, after: after)
            for id in followUps where !queue.contains(id) { queue.append(id) }
            queue.removeAll { $0 == questionID }
            queue.sort { position($0) < position($1) }
            while let first = queue.first {
                if PathQuestionCatalog.canAsk(first, after) { return .question(first) }
                queue.removeFirst()
            }
            return .finish
        case .flow, .review:
            guard let station = PathProgress.station(of: questionID) else { return .finish }
            let nextID = mode == .review
                ? nextApplicable(after: questionID, in: station, context: after)
                    ?? nextOpen(after: questionID, in: station, context: after)
                : nextOpen(after: questionID, in: station, context: after)
            if let nextID { return .question(nextID) }
            return stationEnd(station, context: after)
        }
    }

    /// Ende einer Station: „Alle Stationen erledigt“ nur bei 5 von 5, sonst `StationDoneView` der Station.
    static func stationEnd(_ station: PathStation, context: PathContext) -> Step {
        let progress = PathProgress(context: context, isExample: false)
        return progress.completedCount == PathStation.allCases.count ? .allDone : .stationDone(station)
    }

    /// Folgefragen aus `dependents`, die nach der Antwort anwendbar und offen sind und es vorher nicht waren
    /// (neu anwendbar, durch den Erkrankungswechsel zurückgesetzt oder durch die Antwort wieder offen).
    static func newFollowUps(of questionID: String, before: PathContext, after: PathContext) -> [String] {
        guard let question = PathQuestionCatalog.question(questionID) else { return [] }
        return question.dependents.filter { id in
            guard let dependent = PathQuestionCatalog.question(id), dependent.isApplicable(after),
                  !dependent.isAnswered(in: after) else { return false }
            let wasApplicable = dependent.isApplicable(before)
            let wasAnswered = dependent.isAnswered(in: before)
            return !wasApplicable || wasAnswered
        }
    }

    /// Nächste offene anwendbare Frage der Station nach `questionID`, sonst die erste offene davor.
    static func nextOpen(after questionID: String, in station: PathStation, context: PathContext) -> String? {
        let current = position(questionID)
        let open = PathQuestionCatalog.applicable(station, context)
            .filter { $0.id != questionID && !$0.isAnswered(in: context) }
            .map(\.id)
        return open.first { position($0) > current } ?? open.first
    }

    /// Nächste anwendbare Frage der Station nach `questionID` (Durchgehen-Modus).
    static func nextApplicable(after questionID: String, in station: PathStation, context: PathContext) -> String? {
        let current = position(questionID)
        return PathQuestionCatalog.applicable(station, context).first { position($0.id) > current }?.id
    }

    /// Nächste nicht erledigte, nicht gesperrte Station nach `station` (ringsum); nil = keine.
    static func nextStation(after station: PathStation, progress: PathProgress) -> PathStation? {
        let all = PathStation.allCases
        guard let index = all.firstIndex(of: station) else { return nil }
        let rotated = Array(all[(index + 1)...]) + Array(all[..<index])
        return rotated.first { candidate in
            guard let info = progress.station(candidate) else { return false }
            return !info.isDone && !info.isLocked
        }
    }

    // MARK: R7

    /// Muss vor `questionID` erst `findings.metastatic` stehen (R7)?
    static func needsConsistencyStep(before questionID: String, context: PathContext) -> Bool {
        guard questionID != "findings.metastatic", let question = PathQuestionCatalog.question(questionID) else {
            return false
        }
        let writesDraft = question.writesViaDiagnosisDraft || (questionID == "disease.primary" && context.hasPrimaryDisease)
        guard writesDraft, context.diagnosis.hasUnsavedAdjustments,
              let metastatic = PathQuestionCatalog.question("findings.metastatic") else { return false }
        return metastatic.isApplicable(context)
    }

    // MARK: Hilfen

    /// Position im Katalog (Wegreihenfolge); unbekannte IDs zuletzt.
    static func position(_ id: String) -> Int {
        positions[id] ?? Int.max
    }

    private static let positions: [String: Int] = Dictionary(
        uniqueKeysWithValues: PathQuestionCatalog.ordered.enumerated().map { ($0.element.id, $0.offset) }
    )
}
