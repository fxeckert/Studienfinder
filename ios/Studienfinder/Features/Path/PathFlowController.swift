//  PathFlowController.swift
//  Studienfinder
//
//  Zustand eines geöffneten Frage-Sheets (Bauplan 5.3): aktueller Screen, Verlauf für „Zurück“, Auswahl vor
//  „Weiter“, Speichern. Jedes „Weiter“ ist genau ein `recordAnswer` bzw. `recordPlaceAnswer` (R3). Die Reihenfolge
//  berechnet `PathNavigator`; Bedingungen, Vorauswahl und Schreibblöcke stehen im `PathQuestionCatalog`.

import Foundation
import Observation
import StudienfinderCore
import ProfileStore

@MainActor
@Observable
final class PathFlowController {
    enum Screen: Equatable {
        case question(String)
        case stationDone(PathStation)
        case allDone
        case editor(ProfileSection)
        /// R16: Beispielprofil – nur Hinweis und „Eigenes Profil anlegen“
        case example
    }

    let request: PathRequest
    private(set) var screen: Screen
    private(set) var mode: PathNavigator.Mode
    /// Eintrag im Verlauf: beantwortete Frage und die R7-Frage, die beim Anzeigen zurückgestellt war
    private struct HistoryEntry: Equatable {
        let id: String
        let deferred: String?
    }

    /// Beantwortete Fragen dieses Aufrufs (für „Zurück“, R11)
    private var history: [HistoryEntry] = []
    /// Auswahl auf dem aktuellen Screen; wird erst mit „Weiter“ gespeichert (R10, R12)
    var input = PathInput()
    private(set) var isSaving = false
    /// Vor jedem regulären Schließen gesetzt; sonst pausiert das Sheet beim Verschwinden (R12)
    var didFinish = false
    /// Zählt jeden Screenwechsel (Übergang, VoiceOver-Fokus auf den Begleitsatz)
    private(set) var transition = 0
    /// Erfolgreich gespeichertes „Weiter“ (Bestätigungs-Haptik)
    private(set) var savedCount = 0

    /// Einzelfrage-Modus: noch offene Folgefragen (R14)
    private var queue: [String] = []
    /// R7: Frage, die nach der Konsistenz-Vorstufe `findings.metastatic` folgt
    private var deferredQuestionID: String?
    /// Vorauswahl beim Anzeigen; solange `input` gleich bleibt, folgt die Vorauswahl Profiländerungen (z. B. nach
    /// dem Detail-Editor bei einem Mischstand oder nach „Behandlung speichern“).
    private var baseline: PathInput?

    init(model: AppModel, request: PathRequest) {
        self.request = request
        guard !model.isExampleProfile, let context = Self.context(of: model) else {
            screen = .example
            mode = .single
            return
        }
        let start = PathNavigator.start(for: request, context: context)
        mode = start.mode
        queue = start.queue
        screen = .example
        enter(start.step, context: context)
    }

    // MARK: Lesen

    static func context(of model: AppModel) -> PathContext? {
        guard let profile = model.profile else { return nil }
        return PathContext(profile: profile, flow: model.questionFlow, placeName: model.state?.placeName)
    }

    var currentQuestionID: String? {
        if case .question(let id) = screen { return id }
        return nil
    }

    var currentQuestion: PathQuestion? { currentQuestionID.flatMap(PathQuestionCatalog.question) }

    var canGoBack: Bool { !history.isEmpty && currentQuestionID != nil }

    /// Schreibblock der aktuellen Auswahl (nil = „Weiter“ gesperrt).
    func pendingWrite(_ context: PathContext) -> PathWrite? {
        currentQuestion?.resolvedWrite(input, context)
    }

    /// Fortschritt der Station: (Position 0-basiert, Anzahl anwendbarer Fragen); n wird nach jedem „Weiter“ neu
    /// berechnet (5.3).
    func stationPosition(_ context: PathContext) -> (current: Int, total: Int)? {
        guard let question = currentQuestion else { return nil }
        let ids = PathQuestionCatalog.applicable(question.station, context).map(\.id)
        guard !ids.isEmpty else { return nil }
        let index = ids.firstIndex(of: question.id)
            ?? ids.filter { PathNavigator.position($0) < PathNavigator.position(question.id) }.count
        return (min(index, ids.count - 1), ids.count)
    }

    /// Folgt nach dieser Antwort keine weitere Frage dieses Aufrufs?
    func isLastStep(_ context: PathContext) -> Bool {
        if case .question = upcomingStep(context) { return false }
        return true
    }

    /// Beschriftung der Haupttaste (5.3): „Weiter“, solange eine Frage folgt. Danach im Weg und beim Durchgehen
    /// „Station abschließen“ (es folgt `StationDoneView` bzw. „Alle Stationen erledigt“), sonst „Fertig“
    /// (Einzelfrage schließt; Rückfall auf den Editor).
    func nextButtonTitle(_ context: PathContext) -> String {
        switch upcomingStep(context) {
        case .question: PathWording.Question.next
        case .stationDone, .allDone: PathWording.Question.finishStation
        default: PathWording.Question.finish
        }
    }

    /// Schritt nach dem „Weiter“ der aktuellen Frage, ohne zu speichern; nil ohne aktuelle Frage.
    private func upcomingStep(_ context: PathContext) -> PathNavigator.Step? {
        guard let question = currentQuestion else { return nil }
        // Ohne gültige Auswahl: Schätzung mit „nur als beantwortet markieren“.
        let write = pendingWrite(context) ?? PathWrite()
        let after = PathNavigator.applying(write, questionID: question.id, to: context)
        var simulatedQueue = queue
        return resolvedStep(
            PathNavigator.next(after: question.id, mode: mode, before: context, after: after, queue: &simulatedQueue),
            context: after
        )
    }

    // MARK: Aktionen

    /// „Weiter“: speichert die Auswahl (R3) und zeigt den nächsten Screen. false bei Speicherfehler (R15).
    @discardableResult
    func next(model: AppModel, override: PathNavigator.Step? = nil) async -> Bool {
        guard !isSaving, let question = currentQuestion, let context = Self.context(of: model),
              let write = question.resolvedWrite(input, context) else { return false }

        let after = PathNavigator.applying(write, questionID: question.id, to: context)
        var newQueue = queue
        let routed = route(
            override ?? PathNavigator.next(after: question.id, mode: mode, before: context, after: after, queue: &newQueue),
            context: after
        )
        let step = routed.step
        let resumeAt = resumePoint(after: step, model: model)

        isSaving = true
        let alertBefore = model.alertMessage
        if let place = write.placeName {
            let resolved = place.flatMap { name in model.places.first { $0.name == name } }
            await model.recordPlaceAnswer(resolved, questionID: question.id, resumeAt: resumeAt)
        } else {
            await model.recordAnswer(
                questionID: question.id,
                gateAnswer: write.gateAnswer,
                resumeAt: resumeAt,
                invalidating: write.invalidating,
                mutate: write.mutate
            )
        }
        isSaving = false
        // R15: Speicherfehler → Alert aus `commit`, die Frage bleibt stehen.
        if model.alertMessage == Wording.Errors.saveFailed, alertBefore != Wording.Errors.saveFailed {
            return false
        }

        queue = newQueue
        history.append(HistoryEntry(id: question.id, deferred: deferredQuestionID))
        savedCount += 1
        deferredQuestionID = routed.deferred
        enterResolved(step, context: Self.context(of: model) ?? after)
        return true
    }

    /// „Zurück“ (R11): vorherige noch anwendbare Frage aus dem Verlauf; schreibt nichts. Führt „Zurück“ auf den
    /// Konsistenzschritt (R7), ist die zurückgestellte Frage wieder vorgemerkt und folgt nach „Weiter“ erneut.
    func back(model: AppModel) {
        guard let context = Self.context(of: model) else { return }
        while let previous = history.popLast() {
            if PathQuestionCatalog.canAsk(previous.id, context) {
                if let current = currentQuestionID, mode == .single, !queue.contains(current) {
                    queue.insert(current, at: 0)
                }
                deferredQuestionID = previous.deferred
                show(previous.id, context: context)
                return
            }
        }
    }

    /// „Später weiter“ (R12): Fortsetzpunkt speichern, Auswahl verwerfen, schließen. Im Einzelfrage-Modus heißt der
    /// Knopf „Abbrechen“ und lässt den Fortsetzpunkt des Wegs unverändert.
    func later(model: AppModel) async {
        let resume = currentQuestionID
        if resume != nil, mode != .single, !model.isExampleProfile {
            await model.pauseQuestionFlow(resumeAt: resume)
        }
        didFinish = true
    }

    /// Wischen zum Schließen ohne „Später weiter“ (R12); eine Einzelfrage ändert den Fortsetzpunkt nicht.
    func pauseOnDismiss(model: AppModel) {
        guard !didFinish, let resume = currentQuestionID else { return }
        didFinish = true
        guard mode != .single else { return }
        Task { await model.pauseQuestionFlow(resumeAt: resume) }
    }

    /// Nächste Station aus `StationDoneView` („Weiter zu …“) oder eine bestimmte Frage („Erkrankung angeben“).
    func open(station: PathStation, model: AppModel) {
        guard let context = Self.context(of: model) else { return }
        let progress = PathProgress(context: context, isExample: false)
        let start = PathNavigator.stationStart(station, progress: progress, context: context)
        mode = start.mode
        queue = []
        history = []
        enter(start.step, context: context)
    }

    func open(questionID: String, model: AppModel) {
        guard let context = Self.context(of: model) else { return }
        mode = .flow
        queue = []
        history = []
        enter(.question(questionID), context: context)
    }

    // MARK: Intern

    /// Wendet R7 an: vor einer Frage, die über den Diagnose-Entwurf schreibt, erst `findings.metastatic`
    /// (`deferred` = die zurückgestellte Frage); nach `findings.metastatic` folgt die zurückgestellte Frage.
    private func route(_ step: PathNavigator.Step, context: PathContext) -> (step: PathNavigator.Step, deferred: String?) {
        if currentQuestionID == "findings.metastatic", let deferred = deferredQuestionID,
           PathQuestionCatalog.canAsk(deferred, context) {
            return (.question(deferred), nil)
        }
        if case .question(let id) = step, PathNavigator.needsConsistencyStep(before: id, context: context) {
            return (.question("findings.metastatic"), id)
        }
        return (step, nil)
    }

    private func resolvedStep(_ step: PathNavigator.Step, context: PathContext) -> PathNavigator.Step {
        route(step, context: context).step
    }

    /// Fortsetzpunkt für `recordAnswer`: im Fluss die nächste Frage, sonst bleibt der gespeicherte Punkt.
    private func resumePoint(after step: PathNavigator.Step, model: AppModel) -> String? {
        switch mode {
        case .single:
            return model.questionFlow.resumeQuestionID
        case .flow, .review:
            if case .question(let id) = step { return id }
            return nil
        }
    }

    private func enter(_ step: PathNavigator.Step, context: PathContext) {
        let routed = route(step, context: context)
        deferredQuestionID = routed.deferred
        enterResolved(routed.step, context: context)
    }

    private func enterResolved(_ step: PathNavigator.Step, context: PathContext) {
        switch step {
        case .question(let id):
            show(id, context: context)
        case .stationDone(let station):
            screen = .stationDone(station)
            transition += 1
        case .allDone:
            screen = .allDone
            transition += 1
        case .editor(let section):
            screen = .editor(section)
            transition += 1
        case .finish:
            didFinish = true
        }
    }

    /// Vorauswahl neu lesen, wenn sich das Profil geändert hat und noch nichts gewählt wurde.
    func refreshIfUntouched(model: AppModel) {
        guard let question = currentQuestion, let context = Self.context(of: model), input == baseline else { return }
        let fresh = question.preselection(context)
        input = fresh
        baseline = fresh
    }

    private func show(_ id: String, context: PathContext) {
        guard let question = PathQuestionCatalog.question(id) else { return }
        input = question.preselection(context)
        baseline = input
        screen = .question(id)
        transition += 1
    }
}
