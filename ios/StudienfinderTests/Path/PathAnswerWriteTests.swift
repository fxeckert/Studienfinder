//  PathAnswerWriteTests.swift
//  StudienfinderTests
//
//  Schreibblöcke des Fragenkatalogs (Bauplan 5.4, 5.5, 12.1): Karte → Profiländerung, „Weiß nicht“ nur bei aktiver
//  Wahl (R5), unveränderte Entwürfe ändern nichts (R17, auch ALSFRS-Datum „2026-10-17“), Mischstände (R6),
//  NSCLC „steht nicht drin“, Erkrankungswechsel Lunge → ALS, keine Beginn-Frage ohne Erkrankungsart.

import Foundation
import Testing
import StudienfinderCore
import ProfileStore
@testable import Studienfinder

@MainActor
@Suite("Mein Weg: Antworten schreiben")
final class PathAnswerWriteTests {
    private let environment = PathTestEnvironment("PathAnswerWriteTests")

    deinit {
        environment.cleanUp()
    }

    private func write(_ id: String, _ input: PathInput, on profile: Profile,
                       flow: QuestionFlowState = QuestionFlowState()) throws -> Profile {
        let context = pathContext(profile, flow: flow)
        let block = try #require(try question(id).write(input, context), "\(id): keine gültige Antwort")
        return applying(block, to: profile)
    }

    // MARK: Karte → Profiländerung

    @Test("Über Sie: Geburtsdatum, Geschlecht, Schwangerschaft, Wechseljahre")
    func aboutYouWrites() throws {
        let empty = Profile(id: "test")
        var input = choice(PathOption.date)
        input.date = "1965-06-14"
        #expect(try write("about.birth", input, on: empty).birthDate == "1965-06-14")
        #expect(try question("about.birth").write(choice(PathOption.date), pathContext(empty)) == nil,
                "Ohne Datum keine gültige Antwort (R10)")

        #expect(try write("about.sex", choice("female"), on: empty).sex == "female")
        #expect(try write("about.sex", choice("male"), on: empty).sex == "male")

        let pregnant = try write("about.pregnancy", choice("pregnant"), on: empty)
        #expect(pregnant.reproductive.pregnant == true)
        let neither = try write("about.pregnancy", choice(PathOption.no), on: empty)
        #expect(neither.reproductive.pregnant == false && neither.reproductive.breastfeeding == false)

        let post = try write("about.childbearing", choice("postmenopausal"), on: empty)
        #expect(post.reproductive.childbearingPotential == false && post.reproductive.postmenopausal == true)
        let possible = try write("about.childbearing", choice(PathOption.yes), on: empty)
        #expect(possible.reproductive.childbearingPotential == true)
    }

    @Test("Befunde: Metastasen, Hirnmetastasen, Stadium IV übernimmt Metastasen")
    func findingsWrites() async throws {
        let p1 = try await environment.exampleProfile("P1")
        let noMetastases = try write("findings.metastatic", choice(PathOption.no), on: p1)
        #expect(pathContext(noMetastases).status(ProfileStatusQuestion.metastatic.key) == false)

        let brainYes = try write("findings.brain", choice(PathOption.yes), on: p1)
        #expect(ProfileCodedQuestion.brainMetastases.answer(in: brainYes) == .yes)

        // Stadium IVB setzt metastasiert = Ja (Entscheidung P2, Hinweiskasten)
        let local = try write("findings.metastatic", choice(PathOption.no), on: p1)
        let stageContext = pathContext(local)
        let stage = try question("findings.stage")
        #expect(stage.notice(choice("stageIVB"), stageContext) == PathWording.Notices.stageIV)
        let stageIV = try write("findings.stage", choice("stageIVB"), on: local)
        #expect(ProfileDiagnosisDraft(profile: stageIV).stage == "IVB")
        #expect(pathContext(stageIV).status(ProfileStatusQuestion.metastatic.key) == true)
    }

    @Test("Erkrankung: Infektionen „Keine davon“, Vollständigkeit, ECOG")
    func diseaseWrites() async throws {
        let p1 = try await environment.exampleProfile("P1")
        let infections = try question("disease.infections")
        var input = infections.preselection(pathContext(p1))
        for row in infections.matrixRows { input.matrix[row.id] = .no }
        input.choice = PathOption.none
        let none = try write("disease.infections", input, on: p1)
        for row in infections.matrixRows {
            #expect(row.question.answer(in: none) == .no, "\(row.id)")
        }

        let notYet = try write("therapies.complete", choice("notYet"), on: p1)
        #expect(notYet.completeness?.therapies == false)
        #expect(notYet.completeness?.conditions == p1.completeness?.conditions, "Der andere Schalter bleibt")

        let ecog = try write("findings.ecog", choice("ecog2"), on: p1)
        #expect(ProfileScores.latest(ProfilePerformanceDraft.scale, in: ecog)?.value == 2)
    }

    @Test("NSCLC: „Steht nicht im Befund“ → non_small_cell_carcinoma_nos")
    func nsclcUnknownHistology() async throws {
        let p1 = try await environment.exampleProfile("P1")
        let histology = try question("disease.histology")
        #expect(histology.optionIDs(pathContext(p1)).contains(PathOption.unknown))
        let unknown = try write("disease.histology", choice(PathOption.unknown), on: p1)
        #expect(pathContext(unknown).primary?.histology == "non_small_cell_carcinoma_nos")
        // Gewebeart bleibt anwendbar; der Platzhalter zählt nur mit Flow-Eintrag als beantwortet
        #expect(histology.isApplicable(pathContext(unknown)))
        #expect(!histology.isAnswered(in: pathContext(unknown)))
        #expect(histology.preselection(pathContext(unknown)).choice == nil)
        let answered = pathContext(unknown, flow: QuestionFlowState(answeredQuestionIDs: ["disease.histology"]))
        #expect(histology.isAnswered(in: answered))
        #expect(histology.preselection(answered).choice == PathOption.unknown)
    }

    // MARK: R5 „Weiß nicht“

    @Test("„Weiß nicht“ entfernt nur bei aktiver Wahl (R5, R8)")
    func unknownOnlyWhenChosen() async throws {
        let p1 = try await environment.exampleProfile("P1")
        let context = pathContext(p1)
        let brain = try question("findings.brain")
        // Vorauswahl „Nein“ → unverändert
        let pre = brain.preselection(context)
        #expect(pre.choice == PathOption.no)
        #expect(brain.resolvedWrite(pre, context)?.mutate == nil, "Unverändert: nur Flow-Zustand (R4)")
        #expect(brain.notice(pre, context) == nil)
        // Aktiv „Weiß nicht“ → Angabe entfernt, vorher Hinweis
        #expect(brain.notice(choice(PathOption.unknown), context) == PathWording.Notices.willBeRemoved("Nein"))
        let removed = try write("findings.brain", choice(PathOption.unknown), on: p1)
        #expect(ProfileCodedQuestion.brainMetastases.answer(in: removed) == .unknown)
        // Ohne Auswahl keine gültige Antwort
        #expect(brain.write(PathInput(), context) == nil)

        // Leeres Profil: Vorauswahl leer, „Weiß nicht“ schreibt nichts Neues ins Profil
        let empty = Profile(id: "test")
        #expect(try question("about.sex").preselection(pathContext(empty)).choice == nil)
        #expect(try write("about.sex", choice(PathOption.unknown), on: empty) == empty)
    }

    @Test("Nach „Weiß nicht“ ist die Karte vorausgewählt (R2)")
    func unknownPreselectedAfterAnswer() throws {
        let flow = QuestionFlowState(answeredQuestionIDs: ["about.sex"])
        #expect(try question("about.sex").preselection(pathContext(Profile(id: "test"), flow: flow)).choice
                == PathOption.unknown)
    }

    // MARK: R17

    @Test("R17: Jede Frage schreibt mit unveränderter Vorauswahl nichts (P1–P3, mit Weichen)")
    func unchangedPreselectionWritesNothing() async throws {
        for prefix in ["P1", "P2", "P3"] {
            let profile = try await environment.exampleProfile(prefix)
            for flow in [QuestionFlowState(),
                         QuestionFlowState(gateAnswers: ["findings.molecularTested": "yes", "findings.geneTested": "yes",
                                                         "therapies.treated": "yes"])] {
                let context = pathContext(profile, flow: flow)
                for question in PathQuestionCatalog.ordered where question.isApplicable(context) {
                    guard !question.forcesWrite(context) else { continue }
                    let input = question.preselection(context)
                    guard let block = question.write(input, context) else { continue }
                    #expect(applying(block, to: profile) == profile, "\(prefix) \(question.id) ändert das Profil")
                    #expect(question.resolvedWrite(input, context)?.mutate == nil, "\(prefix) \(question.id): R4")
                }
            }
        }
    }

    @Test("R17: Alle genutzten Entwürfe ändern ein unverändertes Profil nicht")
    func draftsAreStable() async throws {
        for prefix in ["P1", "P2", "P3"] {
            let profile = try await environment.exampleProfile(prefix)
            func check<D: ProfileDraft>(_ type: D.Type) {
                var copy = profile
                D(profile: profile).apply(to: &copy)
                #expect(copy == profile, "\(prefix): \(D.self) ändert das Profil")
            }
            check(ProfileBasicsDraft.self)
            check(ProfileExclusionsDraft.self)
            check(ProfileReproductiveDraft.self)
            check(ProfileBiomarkerDraft.self)
            check(ProfileConditionsDraft.self)
            check(ProfileLabsDraft.self)
            check(ProfileTherapiesDraft.self)
            check(ProfileCompletenessDraft.self)
            check(ProfilePerformanceDraft.self)
            if !ProfileDiagnosisDraft(profile: profile).hasUnsavedAdjustments {
                check(ProfileDiagnosisDraft.self)
            }
        }
    }

    @Test("R17: ALSFRS-Datum „2026-10-17“ bleibt, solange Monat und Jahr gleich sind")
    func alsfrsDateStable() async throws {
        var profile = try await environment.exampleProfile("P3")
        ProfileScores.replace(ProfileDiagnosisDraft.alsfrsScale, value: 39, date: "2026-10-17", in: &profile)
        let alsfrs = try question("findings.alsfrs")
        let context = pathContext(profile)
        let pre = alsfrs.preselection(context)
        #expect(pre.choice == PathOption.value)
        #expect(pre.number == 39)
        #expect(pre.date == "2026-10")
        // Unverändert: weder roh noch aufgelöst eine Änderung
        let raw = applying(alsfrs.write(pre, context), to: profile)
        #expect(ProfileScores.latest(ProfileDiagnosisDraft.alsfrsScale, in: raw)?.date == "2026-10-17")
        #expect(raw == profile)
        #expect(alsfrs.resolvedWrite(pre, context)?.mutate == nil)
        // Monat geändert → neues Datum
        var changed = pre
        changed.date = "2026-09"
        let moved = applying(alsfrs.write(changed, context), to: profile)
        #expect(ProfileScores.latest(ProfileDiagnosisDraft.alsfrsScale, in: moved)?.date == "2026-09")
        // Ungültige Zahl sperrt „Weiter“ (R9)
        var invalid = pre
        invalid.numberIsValid = false
        #expect(alsfrs.write(invalid, context) == nil)
        var outOfRange = pre
        outOfRange.number = 60
        #expect(alsfrs.write(outOfRange, context) == nil)
    }

    // MARK: R6 Mischstände

    @Test("Mischstände werden erkannt: keine Vorauswahl, Kurzfassung, nur Ansehen schreibt nie")
    func mixedStates() async throws {
        var both = Profile(id: "test")
        both.sex = "female"
        both.reproductive.pregnant = true
        both.reproductive.breastfeeding = true
        let pregnancy = try question("about.pregnancy")
        let context = pathContext(both)
        #expect(pregnancy.mixedState(context) != nil)
        #expect(pregnancy.preselection(context).choice == nil)
        #expect(pregnancy.write(pregnancy.preselection(context), context) == nil, "Bloßes Ansehen schreibt nie")

        var p1 = try await environment.exampleProfile("P1")
        if let index = p1.biomarkers.firstIndex(where: { $0.marker == "ALK" }) {
            p1.biomarkers[index].result = "amplified"
        }
        let alk = try question("findings.marker.ALK")
        let markerContext = pathContext(p1)
        #expect(alk.mixedState(markerContext) != nil, "Unbekannter ALK-Befund ist ein Mischstand")
        #expect(alk.preselection(markerContext).choice == nil)
        #expect(alk.answerText(markerContext) == alk.mixedState(markerContext))
    }

    // MARK: Erkrankungswechsel

    @Test("Erkrankungswechsel Lunge → ALS: Beginn, Status, Orte, Hirnmetastasen weg; Biomarker und Behandlungen bleiben")
    func diseaseChangeLungToALS() async throws {
        let model = try await environment.fixtureModel("P1")
        // Gespeichertes Diagnosedatum und eine Behandlung
        await model.update { profile in
            if let index = ProfileICD.primaryIndex(in: profile) { profile.conditions[index].onsetDate = "2025-03" }
            var line = ProfileTherapyLine()
            line.toggleClass("chemotherapy")
            profile.therapies.append(line.makeTherapy())
        }
        await model.recordAnswer(questionID: "findings.stage", resumeAt: "findings.metastatic")
        await model.recordAnswer(questionID: "about.birth", resumeAt: "about.sex")
        await model.recordAnswer(questionID: "findings.molecularTested", gateAnswer: "yes", resumeAt: nil)
        let before = try #require(model.profile)
        let context = pathContext(before, flow: model.questionFlow)
        let primary = try question("disease.primary")
        let input = choice("als")
        #expect(PathQuestionCatalog.requiresDiseaseChangeConfirmation(input, context))
        let block = try #require(primary.resolvedWrite(input, context))
        #expect(block.invalidating == PathQuestionCatalog.diseaseDependentIDs)
        await model.recordAnswer(questionID: primary.id, gateAnswer: block.gateAnswer, resumeAt: nil,
                                 invalidating: block.invalidating, mutate: block.mutate)

        let after = try #require(model.profile)
        let draft = ProfileDiagnosisDraft(profile: after)
        #expect(draft.kind == .als)
        let newPrimary = try #require(pathContext(after).primary)
        #expect(newPrimary.onsetDate == nil, "Diagnosedatum der Lunge darf nicht übernommen werden")
        #expect((newPrimary.diseaseStatus ?? [:]).isEmpty, "Status leer")
        #expect(!after.conditions.contains { !ProfileICD.isPrimary($0) && ProfileICD.isSecondaryNeoplasm($0) },
                "Metastasen-Orte (C77–C79) entfernt")
        #expect(ProfileCodedQuestion.brainMetastases.answer(in: after) == .unknown, "Hirnmetastasen-Angabe entfernt")
        #expect(after.biomarkers == before.biomarkers, "Biomarker bleiben")
        #expect(after.therapies == before.therapies, "Behandlungen bleiben")
        #expect(after.observations == before.observations, "Laborwerte bleiben")
        let flow = model.questionFlow
        #expect(flow.answeredQuestionIDs.allSatisfy { !PathQuestionCatalog.diseaseDependentIDs.contains($0) })
        #expect(flow.gateAnswers["findings.molecularTested"] == nil)
        #expect(flow.isAnswered("about.birth"), "Andere Antworten bleiben")
        #expect(flow.isAnswered("disease.primary"))
        // Neue Fragen der ALS werden gestellt
        #expect(try question("disease.onset").isApplicable(pathContext(after, flow: flow)))
        #expect(!(try question("disease.onset").isAnswered(in: pathContext(after, flow: flow))))
    }

    @Test("Ohne Erkrankungsart: keine Beginn-Frage, „Weiß nicht“ bei der Erkrankung ändert nichts")
    func noKindNoSilentLoss() async throws {
        let model = try await environment.ownModel()
        let profile = try #require(model.profile)
        let context = pathContext(profile)
        #expect(!(try question("disease.onset").isApplicable(context)))
        let primary = try question("disease.primary")
        let block = try #require(primary.resolvedWrite(choice(PathOption.unknown), context))
        #expect(block.invalidating.isEmpty)
        #expect(applying(block, to: profile) == profile)
        #expect(!PathQuestionCatalog.requiresDiseaseChangeConfirmation(choice("lungCancer"), context),
                "Erste Angabe ist kein Wechsel")
        let lung = try write("disease.primary", choice("lungCancer"), on: profile)
        #expect(ProfileDiagnosisDraft(profile: lung).kind == .lungCancer)
        #expect(AppModel.hasPrimaryDisease(lung))
    }

    @Test("Gleiche Erkrankung erneut gewählt: kein Wechsel, kein Löschen")
    func sameDiseaseIsNoChange() async throws {
        let p1 = try await environment.exampleProfile("P1")
        let context = pathContext(p1)
        let primary = try question("disease.primary")
        let input = primary.preselection(context)
        #expect(input.choice == "lungCancer")
        #expect(!PathQuestionCatalog.requiresDiseaseChangeConfirmation(input, context))
        #expect(primary.resolvedWrite(input, context)?.mutate == nil)
        #expect(applying(primary.write(input, context), to: p1) == p1)
    }

    // MARK: Listen

    @Test("Weitere Erkrankungen: Schnellauswahl ergänzt, Abwählen entfernt nur die gewählte Zeile")
    func otherConditions() async throws {
        let p1 = try await environment.exampleProfile("P1")
        let conditions = try question("disease.otherConditions")
        let context = pathContext(p1)
        var input = conditions.preselection(context)
        #expect(input.choices == ["hypertension"])
        input.choices.insert("diabetesType2")
        let added = try write("disease.otherConditions", input, on: p1)
        #expect(ProfileConditionsDraft.count(in: added) == 2)
        var removed = conditions.preselection(context)
        removed.choices = []
        #expect(conditions.notice(removed, context) != nil, "Löschhinweis vor „Weiter“ (R8)")
        let without = try write("disease.otherConditions", removed, on: p1)
        #expect(ProfileConditionsDraft.count(in: without) == 0)
        #expect(ProfileDiagnosisDraft(profile: without).kind == .lungCancer, "Grunderkrankung bleibt")
    }

    @Test("Regelmäßige Medikamente und ALS-Medikamente ergänzen nur")
    func medicationsOnlyAdd() async throws {
        let p3 = try await environment.exampleProfile("P3")
        let context = pathContext(p3)
        let meds = try question("therapies.alsMeds")
        var input = meds.preselection(context)
        #expect(input.choices == ["riluzole"])
        input.choices.insert("edaravone")
        let both = try write("therapies.alsMeds", input, on: p3)
        #expect(Set(ProfileDiagnosisDraft(profile: both).alsMedicationsPresent) == ["riluzole", "edaravone"])
        // „Weiß nicht“ entfernt nichts
        var unknown = PathInput()
        unknown.choices = ["riluzole", PathOption.unknown]
        #expect(try write("therapies.alsMeds", unknown, on: p3).therapies == p3.therapies)

        var comedication = PathInput()
        comedication.choices = ["anticoagulants"]
        let blood = try write("therapies.comedication", comedication, on: p3)
        #expect(blood.therapies.count == p3.therapies.count + 1)
        #expect(blood.therapies.last?.therapyClasses == ["anticoagulants"])
        #expect(blood.therapies.last?.endDate == nil)
    }

    @Test("Wohnort: Ort, „Keinen Ort angeben“ und unverändert")
    func placeWrites() throws {
        let place = try question("home.place")
        let context = pathContext(Profile(id: "test"), placeName: "Stuttgart")
        #expect(place.preselection(context).choice == "Stuttgart")
        #expect(place.resolvedWrite(choice("Stuttgart"), context)?.placeName == nil, "Unverändert (R4)")
        #expect(place.resolvedWrite(choice("Berlin"), context)?.placeName == .some("Berlin"))
        #expect(place.resolvedWrite(choice(PathOption.unknown), context)?.placeName == .some(nil))
        #expect(place.notice(choice(PathOption.unknown), context) == PathWording.Notices.willBeRemoved("Stuttgart"))
    }
}
