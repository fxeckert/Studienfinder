//  PathFlowControllerTests.swift
//  StudienfinderTests
//
//  Ablauf im Frage-Sheet (Bauplan 5.3, 5.5): Fluss mit Fortsetzpunkt, Zurück schreibt nichts (R11), „Später weiter“
//  (R12), Einzelfrage schließt nach „Fertig“ (R14), Folgefragen im Einzelmodus, Konsistenzschritt vor
//  Diagnose-Schreibern (R7), Beispielprofil ohne Fragen.

import Foundation
import Testing
import StudienfinderCore
import ProfileStore
@testable import Studienfinder

@MainActor
@Suite("Mein Weg: Ablauf im Frage-Sheet")
final class PathFlowControllerTests {
    private let environment = PathTestEnvironment("PathFlowControllerTests")

    deinit {
        environment.cleanUp()
    }

    @Test("Eigenes Profil: Weg starten, Weiß nicht, Weiblich, Zurück, Später weiter, Wiedereinstieg")
    func flowWithResume() async throws {
        let model = try await environment.ownModel()
        let controller = PathFlowController(model: model, request: PathRequest(target: .resume))
        #expect(controller.screen == .question("about.birth"))
        #expect(controller.mode == .flow)
        #expect(!controller.canGoBack)
        #expect(controller.input.choice == nil, "Leeres Profil: nichts vorausgewählt")
        #expect(!(await controller.next(model: model)), "Ohne Auswahl kein Weiter")

        controller.input.choice = PathOption.unknown
        #expect(await controller.next(model: model))
        #expect(controller.screen == .question("about.sex"))
        #expect(model.questionFlow.isAnswered("about.birth"))
        #expect(model.questionFlow.resumeQuestionID == "about.sex")
        #expect(model.profile?.birthDate == nil)

        controller.input.choice = "female"
        #expect(await controller.next(model: model))
        #expect(controller.screen == .question("about.pregnancy"))
        #expect(model.profile?.sex == "female")

        // Zurück schreibt nichts und zeigt die gespeicherte Antwort
        let flowBefore = model.questionFlow
        controller.back(model: model)
        #expect(controller.screen == .question("about.sex"))
        #expect(controller.input.choice == "female")
        #expect(model.questionFlow == flowBefore)

        controller.input.choice = "female"
        #expect(await controller.next(model: model))
        #expect(controller.screen == .question("about.pregnancy"))
        await controller.later(model: model)
        #expect(controller.didFinish)
        #expect(model.questionFlow.resumeQuestionID == "about.pregnancy")
        #expect(!model.questionFlow.isAnswered("about.pregnancy"))

        let resumed = PathFlowController(model: model, request: PathRequest(target: .resume))
        #expect(resumed.screen == .question("about.pregnancy"))
        let resumedContext = try #require(PathFlowController.context(of: model))
        #expect(PathProgress(context: resumedContext, isExample: false).station(.aboutYou)?.remaining == 2)
    }

    @Test("Station erledigt nach der letzten Frage, dann „Weiter zu …“")
    func stationDone() async throws {
        let model = try await environment.ownModel()
        await model.update { $0.sex = "male" }
        let controller = PathFlowController(model: model, request: PathRequest(target: .station(.aboutYou)))
        #expect(controller.screen == .question("about.birth"))
        controller.input.choice = PathOption.unknown
        // about.sex ist gespeichert: der Fluss überspringt es, die Taste heißt „Station abschließen“
        let lastContext = try #require(PathFlowController.context(of: model))
        #expect(controller.isLastStep(lastContext))
        #expect(controller.nextButtonTitle(lastContext) == PathWording.Question.finishStation)
        #expect(await controller.next(model: model))
        #expect(controller.screen == .stationDone(.aboutYou))
        controller.open(station: .disease, model: model)
        #expect(controller.screen == .question("disease.primary"))
        #expect(!controller.canGoBack)
    }

    @Test("Noch einmal durchgehen zeigt jede anwendbare Frage der Station, auch nach „Weiß nicht“")
    func reviewShowsEveryQuestion() async throws {
        let model = try await environment.fixtureModel("P1")
        await model.recordAnswer(questionID: "disease.infections", resumeAt: nil)
        let controller = PathFlowController(model: model, request: PathRequest(target: .station(.disease)))
        #expect(controller.mode == .review)
        var visited: [String] = []
        while case .question(let id) = controller.screen, visited.count < 20 {
            visited.append(id)
            let question = try #require(controller.currentQuestion)
            switch question.form {
            case .single:
                controller.input.choice = PathOption.unknown
            case .matrix:
                controller.input.choice = PathOption.unknown
                for row in question.matrixRows { controller.input.matrix[row.id] = .unknown }
            case .multiple, .list:
                let locked = Set(question.choices(try #require(PathFlowController.context(of: model)))
                    .filter { !$0.isEnabled || PathQuestionCatalog.savedRowIndex($0) != nil }.map(\.id))
                controller.input.choices = locked.intersection(controller.input.choices).union([PathOption.unknown])
            }
            #expect(await controller.next(model: model), "\(id): Weiter gesperrt")
        }
        #expect(visited == ["disease.primary", "disease.lungType", "disease.course", "disease.otherConditions",
                            "disease.infections", "disease.conditionsComplete"])
        #expect(controller.screen == .stationDone(.disease))
    }

    @Test("Einzelfrage: unverändertes Fertig schließt, ohne das Profil zu ändern (R4, R14)")
    func singleQuestionFinishes() async throws {
        let model = try await environment.fixtureModel("P1")
        let before = try #require(model.profile)
        let controller = PathFlowController(model: model, request: PathRequest(target: .question("findings.brain"),
                                                                               singleQuestion: true))
        #expect(controller.mode == .single)
        #expect(controller.screen == .question("findings.brain"))
        #expect(controller.input.choice == PathOption.no)
        let singleContext = try #require(PathFlowController.context(of: model))
        #expect(controller.isLastStep(singleContext))
        #expect(controller.nextButtonTitle(singleContext) == PathWording.Question.finish)
        #expect(await controller.next(model: model))
        #expect(controller.didFinish)
        #expect(model.profile == before)
        #expect(model.questionFlow.isAnswered("findings.brain"))
    }

    @Test("Einzelfrage mit neuen Folgefragen: Metastasen Nein → Operation (lokal fortgeschritten ist gespeichert), Ende")
    func singleQuestionFollowUps() async throws {
        let model = try await environment.fixtureModel("P1")
        let controller = PathFlowController(model: model, request: PathRequest(target: .question("findings.metastatic"),
                                                                               singleQuestion: true))
        #expect(controller.input.choice == PathOption.yes, "Vorauswahl aus dem Profil")
        controller.input.choice = PathOption.no
        let followUpContext = try #require(PathFlowController.context(of: model))
        #expect(!controller.isLastStep(followUpContext))
        #expect(controller.nextButtonTitle(followUpContext) == PathWording.Question.next)
        #expect(await controller.next(model: model))
        // P1 speichert locally_advanced = false: gilt als beantwortet und wird nicht erneut gefragt.
        #expect(controller.screen == .question("findings.unresectable"))
        controller.input.choice = PathOption.unknown
        #expect(controller.isLastStep(try #require(PathFlowController.context(of: model))))
        #expect(await controller.next(model: model))
        #expect(controller.didFinish)
    }

    @Test("R7: Abgeleitetes „Metastasen Ja“ wird vor dem Stadium bestätigt, danach folgt das Stadium")
    func consistencyStepBeforeStage() async throws {
        let model = try await environment.fixtureModel("P1")
        await model.update { profile in
            if let index = ProfileICD.primaryIndex(in: profile) {
                profile.conditions[index].diseaseStatus?[ProfileStatusQuestion.metastatic.key] = nil
            }
        }
        let context = try #require(PathFlowController.context(of: model))
        #expect(context.diagnosis.hasUnsavedAdjustments, "Orte gespeichert, Status fehlt: abgeleitet")
        let controller = PathFlowController(model: model, request: PathRequest(target: .question("findings.stage")))
        #expect(controller.screen == .question("findings.metastatic"))
        #expect(controller.input.choice == PathOption.yes)
        #expect(await controller.next(model: model))
        #expect(controller.screen == .question("findings.stage"))
        let after = try #require(PathFlowController.context(of: model))
        #expect(after.status(ProfileStatusQuestion.metastatic.key) == true, "Bestätigung wurde gespeichert (forcesWrite)")
        #expect(!after.diagnosis.hasUnsavedAdjustments)
    }

    @Test("Fehlende Angabe ohne Frage öffnet den Detail-Editor; Beispielprofil zeigt keine Fragen")
    func editorFallbackAndExample() async throws {
        let model = try await environment.fixtureModel("P1")
        let profile = try #require(model.profile)
        let section = ProfileSection.forMissingLabel("Details zu Bluthochdruck", profile: profile)
        let editor = PathFlowController(model: model, request: PathRequest(target: .missingLabel("Details zu Bluthochdruck"),
                                                                           singleQuestion: true))
        #expect(editor.screen == .editor(section))
        let mapped = PathFlowController(model: model, request: PathRequest(target: .missingLabel("Geburtsdatum"),
                                                                           singleQuestion: true))
        #expect(mapped.screen == .question("about.birth"))

        let exampleModel = try await environment.startedModel()
        await exampleModel.completeOnboarding(example: exampleModel.examples.first)
        #expect(exampleModel.isExampleProfile)
        let example = PathFlowController(model: exampleModel, request: PathRequest(target: .resume))
        #expect(example.screen == .example)
        #expect(!(await example.next(model: exampleModel)))
    }
}
