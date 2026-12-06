//  PathCorrectionTests.swift
//  StudienfinderTests
//
//  Korrekturen der Gruppe „Mein Weg und Profil“: Übergänge bei Schwangerschaft möglich (mit Evaluator-Status) und
//  Schwangerschaft/Stillzeit, Platzhalter der Gewebeart, Stadium „IV, Unterstufe nicht bekannt“, Geburtsdatum ohne
//  erfundenen Startwert, Erkrankungswechsel weg von ALS, Komedikation vor „Behandelt“, Einzelfrage abbrechen,
//  Vollständigkeit nach einer fehlenden Angabe, „Zurück“ nach dem Konsistenzschritt (R7), Nur-Lese-Ansicht.
//  Nur fiktive Beispielprofile P1–P3 und künstliche Testprofile.

import Foundation
import Testing
import StudienfinderCore
import ProfileStore
@testable import Studienfinder

@MainActor
@Suite("Mein Weg: Korrekturen")
final class PathCorrectionTests {
    private let environment = PathTestEnvironment("PathCorrectionTests")
    private let ref = CalendarDate(year: 2026, month: 12, day: 4)

    deinit {
        environment.cleanUp()
    }

    // MARK: Hilfen

    /// Schreibt die Antwort wie „Weiter“ (Profil und Flow-Eintrag) und liefert den neuen Kontext.
    private func answer(_ id: String, _ input: PathInput, in context: PathContext) throws -> PathContext {
        let block = try #require(try question(id).resolvedWrite(input, context), "\(id): keine gültige Antwort")
        return PathNavigator.applying(block, questionID: id, to: context)
    }

    private func status(_ key: String, _ profile: Profile) -> TV {
        MatchingEngine.evaluate(condition: Condition(kind: "reproductive_status", status: key), profile: profile,
                                refDate: ref).value
    }

    private func woman() -> Profile {
        var profile = Profile(id: "test")
        profile.sex = "female"
        return profile
    }

    /// Eigenes Profil mit Lungenkrebs ohne weitere Angaben.
    private func lungModel() async throws -> AppModel {
        let model = try await environment.ownModel()
        await model.update { profile in
            var draft = ProfileDiagnosisDraft(profile: profile)
            draft.setKind(.lungCancer)
            draft.apply(to: &profile)
        }
        return model
    }

    // MARK: Schwangerschaft möglich (Befund 11)

    @Test("Wechseljahre → anderer Grund: postmenopausal wird „keine Angabe“, kein erfundenes Nein")
    func postmenopausalToOtherReason() throws {
        let start = try answer("about.childbearing", choice("postmenopausal"), in: pathContext(woman()))
        #expect(status("postmenopausal", start.profile) == .true)
        let after = try answer("about.childbearing", choice("otherReason"), in: start)
        #expect(after.profile.reproductive.childbearingPotential == false)
        #expect(after.profile.reproductive.postmenopausal == nil)
        #expect(try question("about.childbearing").preselection(after).choice == "otherReason")
        #expect(status("postmenopausal", after.profile) == .unknown)
        #expect(status("childbearing_potential", after.profile) == .false)
    }

    @Test("Wechseljahre → Weiß nicht: beide Werte entfernt, Hinweis angekündigt")
    func postmenopausalToUnknown() throws {
        let start = try answer("about.childbearing", choice("postmenopausal"), in: pathContext(woman()))
        let childbearing = try question("about.childbearing")
        #expect(childbearing.notice(choice(PathOption.unknown), start) != nil, "Es wird etwas entfernt")
        let after = try answer("about.childbearing", choice(PathOption.unknown), in: start)
        #expect(after.profile.reproductive.childbearingPotential == nil)
        #expect(after.profile.reproductive.postmenopausal == nil)
        #expect(childbearing.preselection(after).choice == PathOption.unknown)
        #expect(childbearing.notice(choice(PathOption.unknown), after) == nil, "Nichts mehr zu entfernen")
        #expect(status("postmenopausal", after.profile) == .unknown)
        #expect(status("childbearing_potential", after.profile) == .unknown)
    }

    @Test("Ja → Weiß nicht: auch das abgeleitete „nicht nach den Wechseljahren“ wird entfernt")
    func possibleToUnknown() throws {
        let start = try answer("about.childbearing", choice(PathOption.yes), in: pathContext(woman()))
        #expect(start.profile.reproductive.postmenopausal == false)
        let after = try answer("about.childbearing", choice(PathOption.unknown), in: start)
        #expect(after.profile.reproductive.childbearingPotential == nil)
        #expect(after.profile.reproductive.postmenopausal == nil)
        #expect(try question("about.childbearing").preselection(after).choice == PathOption.unknown)
        #expect(status("postmenopausal", after.profile) == .unknown)
        #expect(status("childbearing_potential", after.profile) == .unknown)
    }

    @Test("Ja → Wechseljahre: nicht mehr möglich, nach den Wechseljahren")
    func possibleToPostmenopausal() throws {
        let start = try answer("about.childbearing", choice(PathOption.yes), in: pathContext(woman()))
        let after = try answer("about.childbearing", choice("postmenopausal"), in: start)
        #expect(after.profile.reproductive.childbearingPotential == false)
        #expect(after.profile.reproductive.postmenopausal == true)
        #expect(try question("about.childbearing").preselection(after).choice == "postmenopausal")
        #expect(status("postmenopausal", after.profile) == .true)
        #expect(status("childbearing_potential", after.profile) == .false)
    }

    // MARK: Schwangerschaft und Stillzeit (Befund 12)

    @Test("Schwanger → Ich stille: kein Mischstand, „schwanger“ wird „keine Angabe“")
    func pregnantToBreastfeeding() throws {
        let start = try answer("about.pregnancy", choice("pregnant"), in: pathContext(woman()))
        let after = try answer("about.pregnancy", choice("breastfeeding"), in: start)
        #expect(after.profile.reproductive.pregnant != true)
        #expect(after.profile.reproductive.pregnant == nil, "Kein ungefragtes Nein")
        #expect(after.profile.reproductive.breastfeeding == true)
        let pregnancy = try question("about.pregnancy")
        #expect(pregnancy.mixedState(after) == nil)
        #expect(pregnancy.preselection(after).choice == "breastfeeding")
        let back = try answer("about.pregnancy", choice("pregnant"), in: after)
        #expect(back.profile.reproductive.pregnant == true && back.profile.reproductive.breastfeeding == nil)
    }

    @Test("Mischstand (ja, ja) mit Flow-Eintrag: keine Vorauswahl, kein Entfernen-Hinweis")
    func mixedPregnancyWithFlowEntry() throws {
        var both = woman()
        both.reproductive.pregnant = true
        both.reproductive.breastfeeding = true
        let context = pathContext(both, flow: QuestionFlowState(answeredQuestionIDs: ["about.pregnancy"]))
        let pregnancy = try question("about.pregnancy")
        #expect(pregnancy.mixedState(context) != nil)
        let pre = pregnancy.preselection(context)
        #expect(pre == PathInput(), "Weder Karte noch „Weiß nicht“")
        #expect(pregnancy.notice(pre, context) == nil)
        #expect(pregnancy.write(pre, context) == nil, "Bloßes Ansehen schreibt nie")
    }

    // MARK: Gewebeart (Befund 13)

    @Test("Fluss: Art des Lungenkrebses NSCLC → als Nächstes die Gewebeart, ohne Vorauswahl")
    func nsclcAsksHistologyInFlow() async throws {
        let model = try await lungModel()
        let controller = PathFlowController(model: model, request: PathRequest(target: .question("disease.lungType")))
        #expect(controller.mode == .flow)
        controller.input.choice = "nonSmallCell"
        #expect(await controller.next(model: model))
        #expect(controller.screen == .question("disease.histology"))
        #expect(controller.input.choice == nil, "Nie gestellte Frage ist nicht mit „Weiß nicht“ vorbelegt")
        let context = try #require(PathFlowController.context(of: model))
        #expect(context.primary?.histology == "non_small_cell_carcinoma_nos", "Platzhalter gespeichert")
        let histology = try question("disease.histology")
        #expect(!histology.isAnswered(in: context))
        #expect(histology.answerText(context) == PathWording.Answers.open)
    }

    @Test("Einzelfrage: Art des Lungenkrebses unbekannt → NSCLC, danach folgt die Gewebeart")
    func nsclcAsksHistologyInSingleMode() async throws {
        let model = try await lungModel()
        let controller = PathFlowController(model: model, request: PathRequest(target: .question("disease.lungType"),
                                                                               singleQuestion: true))
        #expect(controller.mode == .single)
        controller.input.choice = "nonSmallCell"
        #expect(!controller.isLastStep(try #require(PathFlowController.context(of: model))))
        #expect(await controller.next(model: model))
        #expect(controller.screen == .question("disease.histology"))
    }

    // MARK: Stadium (Befund 16)

    @Test("„IV, Unterstufe nicht bekannt“ bleibt vorausgewählt und steht im Steckbrief; „Weiß nicht“ + Metastasen nicht")
    func stageIVUnknownIsRemembered() async throws {
        let p1 = try await environment.exampleProfile("P1")
        let stage = try question("findings.stage")
        let after = try answer("findings.stage", choice("stageIVUnknown"), in: pathContext(p1))
        #expect(after.gate("findings.stage") == "stageIVUnknown")
        #expect(ProfileDiagnosisDraft(profile: after.profile).stage == nil)
        #expect(after.status(ProfileStatusQuestion.metastatic.key) == true)
        #expect(stage.preselection(after).choice == "stageIVUnknown")
        #expect(stage.answerText(after) == "Stadium IV (Unterstufe nicht bekannt)")
        #expect(stage.resolvedWrite(stage.preselection(after), after)?.mutate == nil, "Bestätigen ändert nichts (R4)")

        // Derselbe Profilzustand über „Weiß nicht“ und danach Metastasen „Ja“
        let unknown = try answer("findings.stage", choice(PathOption.unknown), in: after)
        #expect(unknown.gate("findings.stage") == PathOption.unknown, "Kein veralteter Wert")
        let metastatic = try answer("findings.metastatic", choice(PathOption.yes), in: unknown)
        #expect(stage.preselection(metastatic).choice == PathOption.unknown)
        #expect(stage.answerText(metastatic) == PathWording.Answers.unknown)

        // Ein einzelnes Stadium überschreibt die Weiche
        let iva = try answer("findings.stage", choice("stageIVA"), in: after)
        #expect(iva.gate("findings.stage") == "stageIVA")
        #expect(stage.answerText(iva) == "Stadium IVA")
    }

    // MARK: Geburtsdatum (Befund 17)

    @Test("„Datum wählen“ ohne Wahl im Kalender ist keine gültige Antwort; Startwert aus einem Teildatum")
    func birthDateNeedsExplicitChoice() throws {
        var partial = woman()
        partial.birthDate = "1958-03"
        let birth = try question("about.birth")
        let context = pathContext(partial)
        #expect(birth.preselection(context).choice == PathOption.saved)
        #expect(birth.write(choice(PathOption.date), context) == nil, "Kein ungeprüfter Startwert")
        #expect(birth.write(choice(PathOption.date), pathContext(woman())) == nil)
        #expect(PathBirthDateInput.displayISO(stored: nil) == "1960-01-01")
        #expect(PathBirthDateInput.displayISO(stored: "1958") == "1958-01-01")
        #expect(PathBirthDateInput.displayISO(stored: "1958-03") == "1958-03-01")
        #expect(PathBirthDateInput.displayISO(stored: "1958-03-17") == "1958-03-17")
    }

    // MARK: Erkrankungswechsel weg von ALS (Befund 18)

    @Test("ALS → Lunge: ALSFRS-R entfernt, Hilfsmittel bleiben sichtbar und löschbar, eigener Dialogtext")
    func diseaseChangeALSToLung() async throws {
        let model = try await environment.fixtureModel("P3")
        await model.update { profile in
            ProfileScores.replace(ProfileDiagnosisDraft.alsfrsScale, value: 38, date: "2026-10", in: &profile)
            ProfileCodedQuestion.gastrostomy.apply(.yes, to: &profile)
            ProfileCodedQuestion.ventilation.apply(.no, to: &profile)
        }
        let before = try #require(model.profile)
        let context = pathContext(before, flow: model.questionFlow)
        #expect(PathQuestionCatalog.isLeavingALS(context))
        let primary = try question("disease.primary")
        let block = try #require(primary.resolvedWrite(choice("lungCancer"), context))
        await model.recordAnswer(questionID: primary.id, gateAnswer: block.gateAnswer, resumeAt: nil,
                                 invalidating: block.invalidating, mutate: block.mutate)

        let after = try #require(model.profile)
        #expect(ProfileDiagnosisDraft(profile: after).kind == .lungCancer)
        #expect(ProfileScores.latest(ProfileDiagnosisDraft.alsfrsScale, in: after) == nil, "ALSFRS-R entfernt")
        #expect(ProfileCodedQuestion.gastrostomy.answer(in: after) == .yes, "PEG bleibt")
        #expect(ProfileCodedQuestion.ventilation.answer(in: after) == .no)
        #expect(after.biomarkers == before.biomarkers && after.therapies == before.therapies)

        let afterContext = pathContext(after, flow: model.questionFlow)
        let aids = try question("disease.alsAids")
        #expect(aids.isApplicable(afterContext), "Hilfsmittel bleiben sichtbar")
        #expect(aids.companion(afterContext) == "Manche Studien fragen danach.")
        #expect(ProfileDiagnosisDraft(profile: after).showsALSAids, "Auch im Detail-Editor")
        #expect(!PathQuestionCatalog.isLeavingALS(afterContext))

        // Alle Hilfsmittel auf „Weiß nicht“: entfernt, danach nicht mehr anwendbar
        var input = aids.preselection(afterContext)
        for row in aids.matrixRows { input.matrix[row.id] = .unknown }
        input.choice = PathOption.unknown
        let cleared = try answer("disease.alsAids", input, in: afterContext)
        #expect(!aids.isApplicable(cleared))
    }

    // MARK: Komedikation (Befund 20)

    @Test("Komedikation zuerst: „Behandelt“ bleibt offen und ist die erste offene Frage der Station")
    func comedicationDoesNotAnswerTreated() async throws {
        let model = try await lungModel()
        let context = try #require(PathFlowController.context(of: model))
        var input = PathInput()
        input.choices = ["anticoagulants"]
        let after = try answer("therapies.comedication", input, in: context)
        #expect(after.profile.therapies.count == 1)
        #expect(PathQuestionCatalog.treatmentLines(after.profile).isEmpty)
        let treated = try question("therapies.treated")
        #expect(!treated.isAnswered(in: after))
        #expect(treated.preselection(after).choice == nil)
        #expect(treated.answerText(after) == PathWording.Answers.open)
        let list = try question("therapies.list")
        #expect(list.isApplicable(after), "Komedikation bleibt in der Liste bearbeitbar")
        #expect(list.storedText(after) == nil)

        await model.update { $0 = after.profile }
        let start = PathNavigator.start(for: PathRequest(target: .station(.therapies)),
                                        context: try #require(PathFlowController.context(of: model)))
        #expect(start.step == .question("therapies.treated"))
    }

    // MARK: Einzelfrage abbrechen (Befund 7)

    @Test("Einzelfrage abbrechen oder wegwischen lässt den Fortsetzpunkt des Wegs unverändert")
    func cancelSingleQuestionKeepsResumePoint() async throws {
        let model = try await environment.fixtureModel("P1")
        await model.pauseQuestionFlow(resumeAt: "about.sex")
        #expect(model.questionFlow.resumeQuestionID == "about.sex")

        let cancelled = PathFlowController(model: model, request: PathRequest(target: .question("findings.brain"),
                                                                              singleQuestion: true))
        #expect(cancelled.mode == .single)
        await cancelled.later(model: model)
        #expect(cancelled.didFinish)
        #expect(model.questionFlow.resumeQuestionID == "about.sex")

        let swiped = PathFlowController(model: model, request: PathRequest(target: .question("findings.brain"),
                                                                           singleQuestion: true))
        swiped.pauseOnDismiss(model: model)
        try await Task.sleep(for: .milliseconds(200))
        #expect(swiped.didFinish)
        #expect(model.questionFlow.resumeQuestionID == "about.sex")
        #expect(!model.questionFlow.isAnswered("findings.brain"))
    }

    // MARK: Fehlende Angabe „Vortherapien“ (Befund 15)

    @Test("„Vortherapien“ → Nein → Vollständigkeit → Ja, vollständig: Kriterium nicht mehr offen (angenommen)")
    func missingTherapiesAsksCompleteness() async throws {
        let model = try await environment.ownModel()
        let condition = Condition(kind: "therapy", label: "Platin", therapyClass: "chemotherapy", timing: "prior")
        let before = MatchingEngine.evaluate(condition: condition, profile: try #require(model.profile), refDate: ref)
        #expect(before.value == .unknown && before.missing == "Vortherapien")

        let controller = PathFlowController(model: model, request: PathRequest(target: .missingLabel("Vortherapien"),
                                                                               singleQuestion: true))
        #expect(controller.mode == .single)
        #expect(controller.screen == .question("therapies.treated"))
        controller.input.choice = PathOption.no
        #expect(!controller.isLastStep(try #require(PathFlowController.context(of: model))))
        #expect(await controller.next(model: model))
        #expect(controller.screen == .question("therapies.complete"))
        controller.input.choice = PathOption.yes
        #expect(await controller.next(model: model))
        #expect(controller.didFinish)

        let profile = try #require(model.profile)
        #expect(profile.completeness?.therapies == true)
        let after = MatchingEngine.evaluate(condition: condition, profile: profile, refDate: ref)
        #expect(after.value == .false && after.assumed)
    }

    @Test("„Therapiebeginn“ und „Vortherapien“ mit Behandlungen → Liste; „Weitere Erkrankungen“ → Vollständigkeit folgt")
    func missingLabelMapping() async throws {
        var p1 = try await environment.exampleProfile("P1")
        var line = ProfileTherapyLine()
        line.toggleClass("chemotherapy")
        p1.therapies.append(line.makeTherapy())
        #expect(!PathQuestionCatalog.treatmentLines(p1).isEmpty)
        #expect(PathQuestionMap.questionID(forMissingLabel: "Therapiebeginn", profile: p1) == "therapies.list")
        #expect(PathQuestionMap.questionID(forMissingLabel: "Vortherapien", profile: p1) == "therapies.list")
        #expect(PathQuestionMap.questionID(forMissingLabel: "Vortherapien", profile: Profile(id: "test"))
                == "therapies.treated")

        var open = p1
        open.completeness = Completeness(conditions: false, therapies: false)
        #expect(PathQuestionMap.followUpQuestionIDs(after: "therapies.list", profile: open) == ["therapies.complete"])
        #expect(PathQuestionMap.followUpQuestionIDs(after: "disease.otherConditions", profile: open)
                == ["disease.conditionsComplete"])
        var confirmed = p1
        confirmed.completeness = Completeness(conditions: true, therapies: true)
        #expect(PathQuestionMap.followUpQuestionIDs(after: "therapies.treated", profile: confirmed).isEmpty)
        #expect(PathQuestionMap.followUpQuestionIDs(after: "about.birth", profile: open).isEmpty)
    }

    // MARK: R7 „Zurück“ (Befund 19)

    @Test("R7: Konsistenzschritt → Weiter → zurückgestellte Frage → Zurück → Weiter landet wieder dort")
    func backKeepsDeferredQuestion() async throws {
        let model = try await environment.fixtureModel("P1")
        await model.update { profile in
            if let index = ProfileICD.primaryIndex(in: profile) {
                profile.conditions[index].diseaseStatus?[ProfileStatusQuestion.metastatic.key] = nil
            }
        }
        let controller = PathFlowController(model: model, request: PathRequest(target: .question("findings.stage")))
        #expect(controller.screen == .question("findings.metastatic"))
        #expect(await controller.next(model: model))
        #expect(controller.screen == .question("findings.stage"))
        controller.back(model: model)
        #expect(controller.screen == .question("findings.metastatic"))
        #expect(await controller.next(model: model))
        #expect(controller.screen == .question("findings.stage"), "Zurückgestellte Frage folgt erneut")
    }

    // MARK: Nur-Lese-Ansicht (Befund 2)

    @Test("Nur-Lese-Ansicht: gespeicherte Angaben je Abschnitt, Listen je Eintrag")
    func readOnlyRows() async throws {
        let p1 = try await environment.exampleProfile("P1")
        let context = pathContext(p1)
        let diagnosis = ProfileReadOnlySection.rows(for: .diagnosis, context: context)
        #expect(diagnosis.first?.title == "Erkrankung")
        #expect(diagnosis.first?.detail != PathWording.Answers.open)
        let p3 = try await environment.exampleProfile("P3")
        #expect(!p3.therapies.isEmpty)
        let therapies = ProfileReadOnlySection.rows(for: .therapies, context: pathContext(p3))
        #expect(therapies.filter { $0.id.hasPrefix("therapy.") }.count == p3.therapies.count)
        let basics = ProfileReadOnlySection.rows(for: .basics, context: context)
        #expect(basics.map(\.title) == ["Geburtsdatum", "Geschlecht"])
        for section in ProfileSection.allCases {
            let rows = ProfileReadOnlySection.rows(for: section, context: context)
            #expect(Set(rows.map(\.id)).count == rows.count, "\(section): IDs eindeutig")
        }
    }
}
