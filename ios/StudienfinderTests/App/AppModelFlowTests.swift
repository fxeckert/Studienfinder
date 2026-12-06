//  AppModelFlowTests.swift
//  StudienfinderTests
//
//  AppModel-API aus Bauplan 4.7 und 7.4 Nr. 6: Fragenfluss, Merkliste, Notizen, Profilwechsel, Beispiel-Personenzeile,
//  Grunderkrankung und FIKTIV-Kennzeichnung. Nur fiktive Beispielprofile (P1–P3) und künstliche Testprofile.

import Foundation
import Testing
import StudienfinderCore
import Catalog
import ProfileStore
@testable import Studienfinder

@MainActor
@Suite("AppModel: Fragenfluss, Merkliste, Notizen, Profilwechsel")
final class AppModelFlowTests {
    private let directory: URL

    init() {
        directory = FileManager.default.temporaryDirectory
            .appending(path: "AppModelFlowTests-\(UUID().uuidString)", directoryHint: .isDirectory)
    }

    deinit {
        try? FileManager.default.removeItem(at: directory)
    }

    // MARK: Helpers

    /// Each model gets its own folder: the key lives only in the model's in-memory key store.
    private func startedModel(_ scenario: LaunchScenario = LaunchScenario()) async throws -> AppModel {
        let folder = directory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        let model = AppModel.makeForTesting(directory: folder, launchScenario: scenario)
        await model.start()
        try #require(model.catalog != nil, "Start-Snapshot lädt nicht")
        try #require(model.examples.count == 3, "Fiktive Beispielprofile fehlen")
        return model
    }

    private func ownProfileModel() async throws -> AppModel {
        let model = try await startedModel()
        await model.completeOnboarding(example: nil)
        try #require(model.phase == .ready)
        return model
    }

    private func exampleModel(_ id: String = "P1-nsclc-egfr") async throws -> AppModel {
        let model = try await startedModel()
        let example = try #require(model.examples.first { $0.id == id })
        await model.completeOnboarding(example: example)
        try #require(model.isExampleProfile)
        return model
    }

    private func someTrialIDs(_ model: AppModel, count: Int) throws -> [String] {
        let ids = model.matches.prefix(count).map(\.nctId)
        try #require(ids.count == count, "Zu wenige Studien im Start-Snapshot")
        return ids
    }

    /// Befüllt Merkliste, Notizen und Fortschritt und öffnet Frage-Sheet, Studie und Einstellungen.
    private func fillEverything(_ model: AppModel) async throws {
        let ids = try someTrialIDs(model, count: 2)
        await model.toggleSaved(ids[0])
        await model.setSelfAssessmentNote(nctId: ids[0], criterionId: "c1", note: .yes)
        await model.setSelfAssessmentNote(nctId: ids[0], criterionId: "c2", note: .unknown)
        if !model.isExampleProfile {
            await model.recordAnswer(questionID: "about.birth", resumeAt: "about.sex")
        }
        model.pathRequest = PathRequest(target: .resume)
        model.pendingTrialRoute = TrialRoute(nctId: ids[1])
        model.isSettingsPresented = true
        try #require(!model.savedTrialIDs.isEmpty)
    }

    private func expectEverythingEmpty(_ model: AppModel, sourceLocation: SourceLocation = #_sourceLocation) {
        #expect(model.savedTrialIDs.isEmpty, sourceLocation: sourceLocation)
        #expect(model.state?.selfAssessment.isEmpty == true, sourceLocation: sourceLocation)
        #expect(model.state?.selfAssessmentUnknown.isEmpty == true, sourceLocation: sourceLocation)
        #expect(model.questionFlow == QuestionFlowState(), sourceLocation: sourceLocation)
    }

    private func expectNavigationReset(_ model: AppModel, sourceLocation: SourceLocation = #_sourceLocation) {
        #expect(model.pathRequest == nil, sourceLocation: sourceLocation)
        #expect(model.pendingTrialRoute == nil, sourceLocation: sourceLocation)
        #expect(model.isSettingsPresented == false, sourceLocation: sourceLocation)
    }

    // MARK: recordAnswer

    @Test("recordAnswer ohne Profiländerung: eine Schreiboperation, keine neue Auswertung")
    func recordAnswerWithoutProfileChange() async throws {
        let model = try await ownProfileModel()
        let saves = model.testingSaveCount
        let runs = model.testingMatchRunCount

        await model.recordAnswer(questionID: "about.birth", resumeAt: "about.sex")

        #expect(model.testingSaveCount == saves + 1)
        #expect(model.testingMatchRunCount == runs)
        #expect(model.questionFlow.answeredQuestionIDs == ["about.birth"])
        #expect(model.questionFlow.resumeQuestionID == "about.sex")
        let stored = try #require(try await model.storedStateForTesting())
        #expect(stored.questionFlow == model.questionFlow)
    }

    @Test("recordAnswer mit Profiländerung: eine Schreiboperation mit Profil und Fortschritt, neue Auswertung")
    func recordAnswerWithProfileChange() async throws {
        let model = try await ownProfileModel()
        let saves = model.testingSaveCount
        let runs = model.testingMatchRunCount

        await model.recordAnswer(questionID: "about.sex", gateAnswer: nil, resumeAt: "about.pregnancy") { profile in
            profile.sex = "female"
        }

        #expect(model.testingSaveCount == saves + 1)
        #expect(model.testingMatchRunCount == runs + 1)
        #expect(model.profile?.sex == "female")
        let stored = try #require(try await model.storedStateForTesting())
        #expect(stored.profile.sex == "female")
        #expect(stored.questionFlow.answeredQuestionIDs == ["about.sex"])
        #expect(stored.questionFlow.resumeQuestionID == "about.pregnancy")
    }

    @Test("recordAnswer mit unveränderter Änderung (gleicher Wert): keine neue Auswertung")
    func recordAnswerWithSameValueDoesNotRematch() async throws {
        let model = try await ownProfileModel()
        await model.recordAnswer(questionID: "about.sex", resumeAt: nil) { $0.sex = "male" }
        let runs = model.testingMatchRunCount

        await model.recordAnswer(questionID: "about.sex", resumeAt: nil) { $0.sex = "male" }

        #expect(model.testingMatchRunCount == runs)
    }

    @Test("recordAnswer bricht im Beispielprofil ohne Schreiben ab")
    func recordAnswerIsIgnoredForExamples() async throws {
        let model = try await exampleModel()
        let before = model.state
        let saves = model.testingSaveCount

        await model.recordAnswer(questionID: "about.sex", gateAnswer: "yes", resumeAt: "about.pregnancy") { $0.sex = "male" }

        #expect(model.testingSaveCount == saves)
        #expect(model.state == before)
        #expect(model.questionFlow == QuestionFlowState())
    }

    @Test("invalidating entfernt IDs aus answeredQuestionIDs und gateAnswers, bevor die neue ID markiert wird")
    func invalidatingRemovesBeforeMarking() async throws {
        let model = try await ownProfileModel()
        await model.recordAnswer(questionID: "disease.primary", gateAnswer: "yes", resumeAt: "disease.lungType")
        await model.recordAnswer(questionID: "disease.lungType", resumeAt: "findings.metastatic")
        await model.recordAnswer(questionID: "findings.metastatic", gateAnswer: "no", resumeAt: "findings.ecog")
        await model.recordAnswer(questionID: "findings.ecog", resumeAt: nil)
        #expect(model.questionFlow.gateAnswers == ["disease.primary": "yes", "findings.metastatic": "no"])

        await model.recordAnswer(
            questionID: "disease.primary", gateAnswer: "unknown", resumeAt: "disease.onset",
            invalidating: ["disease.primary", "disease.lungType", "findings.metastatic"]
        )

        #expect(model.questionFlow.answeredQuestionIDs == ["disease.primary", "findings.ecog"])
        #expect(model.questionFlow.gateAnswers == ["disease.primary": "unknown"])
        #expect(model.questionFlow.resumeQuestionID == "disease.onset")
    }

    @Test("recordPlaceAnswer setzt Ort und Wohnort; neue Auswertung nur bei geändertem Ort")
    func recordPlaceAnswer() async throws {
        let model = try await ownProfileModel()
        let place = try #require(model.places.first { $0.name == "Köln" } ?? model.places.first)
        let runs = model.testingMatchRunCount

        await model.recordPlaceAnswer(place, questionID: "home.place", resumeAt: nil)

        #expect(model.testingMatchRunCount == runs + 1)
        #expect(model.state?.placeName == place.name)
        #expect(model.profile?.home?.city == place.name)
        #expect(model.place?.name == place.name)
        #expect(model.questionFlow.isAnswered("home.place"))

        let saves = model.testingSaveCount
        await model.recordPlaceAnswer(place, questionID: "home.place", resumeAt: nil)
        #expect(model.testingSaveCount == saves + 1)
        #expect(model.testingMatchRunCount == runs + 1)
    }

    // MARK: pauseQuestionFlow

    @Test("pauseQuestionFlow speichert nur den Fortsetzpunkt, ohne neue Auswertung")
    func pauseQuestionFlow() async throws {
        let model = try await ownProfileModel()
        await model.recordAnswer(questionID: "about.birth", resumeAt: "about.sex")
        let profile = model.profile
        let saves = model.testingSaveCount
        let runs = model.testingMatchRunCount

        await model.pauseQuestionFlow(resumeAt: "about.pregnancy")

        #expect(model.testingSaveCount == saves + 1)
        #expect(model.testingMatchRunCount == runs)
        #expect(model.questionFlow.resumeQuestionID == "about.pregnancy")
        #expect(model.questionFlow.answeredQuestionIDs == ["about.birth"])
        #expect(model.profile == profile)
        let stored = try #require(try await model.storedStateForTesting())
        #expect(stored.questionFlow.resumeQuestionID == "about.pregnancy")

        await model.pauseQuestionFlow(resumeAt: "about.pregnancy")
        #expect(model.testingSaveCount == saves + 1, "Unveränderter Fortsetzpunkt schreibt nicht erneut")
    }

    @Test("pauseQuestionFlow tut im Beispielprofil nichts")
    func pauseQuestionFlowIsIgnoredForExamples() async throws {
        let model = try await exampleModel()
        let saves = model.testingSaveCount
        await model.pauseQuestionFlow(resumeAt: "about.sex")
        #expect(model.testingSaveCount == saves)
        #expect(model.questionFlow.resumeQuestionID == nil)
    }

    // MARK: Merkliste

    @Test("toggleSaved: vorn einfügen, entfernen, keine Duplikate, keine neue Auswertung")
    func toggleSaved() async throws {
        let model = try await ownProfileModel()
        let ids = try someTrialIDs(model, count: 3)
        let runs = model.testingMatchRunCount

        for id in ids { await model.toggleSaved(id) }
        #expect(model.savedTrialIDs == [ids[2], ids[1], ids[0]])
        #expect(model.isSaved(ids[1]))

        await model.toggleSaved(ids[1])
        #expect(model.savedTrialIDs == [ids[2], ids[0]])
        #expect(!model.isSaved(ids[1]))

        await model.toggleSaved(ids[1])
        #expect(model.savedTrialIDs == [ids[1], ids[2], ids[0]])
        #expect(Set(model.savedTrialIDs).count == model.savedTrialIDs.count)
        #expect(model.testingMatchRunCount == runs)

        let stored = try #require(try await model.storedStateForTesting())
        #expect(stored.savedTrialIDs == [ids[1], ids[2], ids[0]])
    }

    @Test("removeSaved entfernt, auch eine Studie außerhalb des Datenbestands; savedItems ohne Eintrag")
    func removeSavedAndSavedItems() async throws {
        let model = try await ownProfileModel()
        let ids = try someTrialIDs(model, count: 2)
        let gone = "NCT00000000"
        await model.toggleSaved(ids[0])
        await model.toggleSaved(gone)
        await model.toggleSaved(ids[1])

        let items = model.savedItems
        #expect(items.map(\.nctId) == [ids[1], gone, ids[0]])
        #expect(items[0].trial?.nctId == ids[1])
        #expect(items[0].match?.nctId == ids[1])
        #expect(items[1].trial == nil)
        #expect(items[1].match == nil)

        await model.removeSaved(gone)
        #expect(model.savedTrialIDs == [ids[1], ids[0]])

        let saves = model.testingSaveCount
        await model.removeSaved(gone)
        #expect(model.testingSaveCount == saves, "Nicht gemerkte Studie: nichts zu schreiben")
    }

    @Test("Merken ist im Beispielprofil erlaubt (E3)")
    func savingIsAllowedForExamples() async throws {
        let model = try await exampleModel()
        await model.toggleSaved("NCT06667076")
        #expect(model.savedTrialIDs == ["NCT06667076"])
    }

    // MARK: Notizen

    @Test("setSelfAssessmentNote: Übergänge yes/no/unknown/nil, leere Maps werden entfernt")
    func selfAssessmentNoteTransitions() async throws {
        let model = try await ownProfileModel()
        let nct = "NCT06667076"
        let runs = model.testingMatchRunCount

        await model.setSelfAssessmentNote(nctId: nct, criterionId: "c1", note: .yes)
        #expect(model.state?.selfAssessment[nct] == ["c1": true])
        #expect(model.state?.selfAssessmentUnknown[nct] == nil)
        #expect(model.selfAssessmentNote(nctId: nct, criterionId: "c1") == .yes)

        await model.setSelfAssessmentNote(nctId: nct, criterionId: "c1", note: .no)
        #expect(model.state?.selfAssessment[nct] == ["c1": false])
        #expect(model.selfAssessmentNote(nctId: nct, criterionId: "c1") == .no)

        await model.setSelfAssessmentNote(nctId: nct, criterionId: "c1", note: .unknown)
        #expect(model.state?.selfAssessment[nct] == nil, "Leere Ja/Nein-Map wird entfernt")
        #expect(model.state?.selfAssessmentUnknown[nct] == ["c1"])
        #expect(model.selfAssessmentNote(nctId: nct, criterionId: "c1") == .unknown)

        await model.setSelfAssessmentNote(nctId: nct, criterionId: "c0", note: .unknown)
        #expect(model.state?.selfAssessmentUnknown[nct] == ["c0", "c1"], "Sortiert")

        await model.setSelfAssessmentNote(nctId: nct, criterionId: "c1", note: .yes)
        #expect(model.state?.selfAssessment[nct] == ["c1": true])
        #expect(model.state?.selfAssessmentUnknown[nct] == ["c0"])

        await model.setSelfAssessmentNote(nctId: nct, criterionId: "c1", note: nil)
        await model.setSelfAssessmentNote(nctId: nct, criterionId: "c0", note: nil)
        #expect(model.state?.selfAssessment.isEmpty == true)
        #expect(model.state?.selfAssessmentUnknown.isEmpty == true)
        #expect(model.selfAssessmentNote(nctId: nct, criterionId: "c1") == nil)
        #expect(model.testingMatchRunCount == runs, "Notizen ändern die Auswertung nicht")

        let stored = try #require(try await model.storedStateForTesting())
        #expect(stored.selfAssessment.isEmpty)
        #expect(stored.selfAssessmentUnknown.isEmpty)
    }

    @Test("setSelfAssessment bleibt als Hülle: true/false → yes/no, nil → keine Notiz")
    func setSelfAssessmentWrapper() async throws {
        let model = try await ownProfileModel()
        let nct = "NCT06667076"
        await model.setSelfAssessmentNote(nctId: nct, criterionId: "c1", note: .unknown)
        await model.setSelfAssessment(nctId: nct, criterionId: "c1", answer: true)
        #expect(model.selfAssessmentNote(nctId: nct, criterionId: "c1") == .yes)
        #expect(model.state?.selfAssessmentUnknown[nct] == nil)
        await model.setSelfAssessment(nctId: nct, criterionId: "c1", answer: false)
        #expect(model.selfAssessment(nctId: nct, criterionId: "c1") == false)
        await model.setSelfAssessment(nctId: nct, criterionId: "c1", answer: nil)
        #expect(model.selfAssessmentNote(nctId: nct, criterionId: "c1") == nil)
    }

    // MARK: Profilwechsel

    @Test("useExample leert Merkliste, Notizen und Fortschritt und setzt die Navigation zurück")
    func useExampleClearsAndResets() async throws {
        let model = try await ownProfileModel()
        try await fillEverything(model)
        let example = try #require(model.examples.first { $0.id == "P2-mamma-hr-pos" })

        await model.useExample(example)

        #expect(model.isExampleProfile)
        #expect(model.selectedTab == .discover)
        expectEverythingEmpty(model)
        expectNavigationReset(model)
        let stored = try #require(try await model.storedStateForTesting())
        #expect(stored.savedTrialIDs.isEmpty)
        #expect(stored.questionFlow == QuestionFlowState())
    }

    @Test("startOwnProfile leert alles und setzt die Navigation zurück; Start auf „Mein Weg“")
    func startOwnProfileClearsAndResets() async throws {
        let model = try await exampleModel()
        try await fillEverything(model)

        await model.startOwnProfile()

        #expect(!model.isExampleProfile)
        #expect(model.selectedTab == .path)
        #expect(model.profile == AppModel.emptyProfile())
        expectEverythingEmpty(model)
        expectNavigationReset(model)
    }

    @Test("deleteAllData löscht alles, setzt die Navigation zurück und wählt „Mein Weg“")
    func deleteAllDataClearsAndResets() async throws {
        let model = try await ownProfileModel()
        try await fillEverything(model)
        model.selectedTab = .saved

        let deleted = await model.deleteAllData()

        #expect(deleted)
        #expect(model.state == nil)
        #expect(model.phase == .onboarding)
        #expect(model.selectedTab == .path)
        expectNavigationReset(model)
        #expect(try await model.storedStateForTesting() == nil)
    }

    @Test("importProfile setzt Frage-Sheet und Studie zurück, lässt die Einstellungen offen, wählt „Mein Weg“")
    func importProfileResetsPathAndTrial() async throws {
        let model = try await ownProfileModel()
        let ids = try someTrialIDs(model, count: 1)
        await model.toggleSaved(ids[0])
        await model.recordAnswer(questionID: "about.birth", resumeAt: "about.sex")
        let exported = try await model.exportProfile()
        defer { model.discardExport() }
        let example = try #require(model.examples.first)
        await model.useExample(example)
        model.pathRequest = PathRequest(target: .resume)
        model.pendingTrialRoute = TrialRoute(nctId: ids[0])
        model.isSettingsPresented = true
        model.selectedTab = .info

        try await model.importProfile(exported.data, recoveryCode: exported.recoveryCode)

        #expect(model.pathRequest == nil)
        #expect(model.pendingTrialRoute == nil)
        #expect(model.isSettingsPresented, "Die Einstellungen schließen sich erst nach der Erfolgsmeldung")
        #expect(model.selectedTab == .path)
        #expect(!model.isExampleProfile)
        #expect(model.savedTrialIDs == [ids[0]], "Die Sicherung enthält die Merkliste")
        #expect(model.questionFlow.answeredQuestionIDs == ["about.birth"])
    }

    // MARK: Start-Tab und Navigation

    @Test("Start-Tab: eigenes Profil ohne Grunderkrankung → Mein Weg, mit Grunderkrankung → Entdecken, Beispiel → Entdecken")
    func startTab() async throws {
        let model = try await ownProfileModel()
        #expect(model.selectedTab == .path)
        model.selectedTab = .info
        await model.start()
        #expect(model.selectedTab == .path)

        await model.recordAnswer(questionID: "disease.primary", resumeAt: nil) { profile in
            profile.conditions.append(ProfileCondition(
                label: "Testdiagnose", primary: true, codes: [Code(system: "ICD-10-GM", code: "C34.1")],
                clinicalStatus: "active", verification: "confirmed"
            ))
        }
        await model.start()
        #expect(model.selectedTab == .discover)

        let example = try #require(model.examples.first)
        await model.useExample(example)
        model.selectedTab = .info
        await model.start()
        #expect(model.selectedTab == .discover)
    }

    @Test("openPath öffnet das Frage-Sheet nur mit eigenem Profil, auch als Einzelfrage zu einer fehlenden Angabe")
    func openPathRequests() async throws {
        let model = try await ownProfileModel()
        model.selectedTab = .discover

        model.openPath(.station(.findings))
        #expect(model.pathRequest?.target == .station(.findings))
        #expect(model.pathRequest?.singleQuestion == false)
        #expect(model.selectedTab == .discover, "openPath wechselt den Tab nicht")

        model.openPath(.missingLabel("Geburtsdatum"), singleQuestion: true)
        #expect(model.pathRequest?.target == .missingLabel("Geburtsdatum"))
        #expect(model.pathRequest?.singleQuestion == true)
        #expect(model.selectedTab == .discover)

        let example = try #require(model.examples.first)
        await model.useExample(example)
        model.openPath(.resume)
        #expect(model.pathRequest == nil, "Im Beispielprofil gibt es keinen Fragenfluss")
    }

    // MARK: Beispiel-Personenzeile

    @Test("Personenzeile: „Frau A., 61, Lungenkrebs“ zum 05.12.2026")
    func personLineOnReferenceDate() {
        let date = CalendarDate(year: 2026, month: 12, day: 5)
        #expect(AppModel.personLine(name: "Frau A.", birthDate: "1965-06-14", disease: "Lungenkrebs", on: date)
            == "Frau A., 61, Lungenkrebs")
        #expect(AppModel.age(birthDate: "1965-06-14", on: CalendarDate(year: 2026, month: 6, day: 13)) == 60)
        #expect(AppModel.age(birthDate: "1965-06-14", on: CalendarDate(year: 2026, month: 6, day: 14)) == 61)
        #expect(AppModel.age(birthDate: "1965-06", on: date) == nil)
        #expect(AppModel.personLine(name: "Herr C.", birthDate: nil, disease: "ALS", on: date) == "Herr C., ALS")
    }

    @Test("examplePersonLine und exampleShortName aus der festen Tabelle, nur im Beispiel")
    func examplePersonLine() async throws {
        let model = try await exampleModel()
        #expect(model.exampleShortName == "Frau A.")
        #expect(model.examplePersonLine == AppModel.personLine(
            name: "Frau A.", birthDate: "1965-06-14", disease: "Lungenkrebs", on: model.refDate))

        let als = try #require(model.examples.first { $0.id == "P3-als" })
        await model.useExample(als)
        #expect(model.exampleShortName == "Herr C.")
        #expect(model.examplePersonLine?.hasPrefix("Herr C., ") == true)
        #expect(model.examplePersonLine?.hasSuffix(", ALS") == true)

        await model.startOwnProfile()
        #expect(model.exampleShortName == nil)
        #expect(model.examplePersonLine == nil)
        #expect(model.currentExample == nil)
    }

    @Test("currentExample über die ID: übersteht ein geändertes Beispiel-JSON")
    func currentExampleByID() async throws {
        let model = try await startedModel()
        let original = try #require(model.examples.first { $0.id == "P1-nsclc-egfr" })
        var changedProfile = original.profile
        changedProfile.birthDate = "1970-01-01"
        changedProfile.conditions = []
        let changed = ExampleProfile(
            id: original.id, title: "Geändert", summary: "FIKTIV. Geändert.", systemImage: "lungs",
            personName: "Geändert", diseaseShort: "Geändert", profile: changedProfile
        )

        await model.completeOnboarding(example: changed)

        #expect(model.currentExample?.id == "P1-nsclc-egfr")
        #expect(model.exampleShortName == "Frau A.")
        #expect(model.examplePersonLine?.hasPrefix("Frau A., ") == true)
    }

    // MARK: Grunderkrankung und FIKTIV

    @Test("hasPrimaryDisease: primär und nicht widerlegt; nur Bluthochdruck → false")
    func hasPrimaryDisease() async throws {
        let lung = Code(system: "ICD-10-GM", code: "C34.1")
        let hypertension = Code(system: "ICD-10-GM", code: "I10.90")
        func profile(_ conditions: [ProfileCondition]) -> Profile {
            Profile(id: "test", fictional: true, conditions: conditions)
        }
        #expect(!AppModel.hasPrimaryDisease(profile([])))
        #expect(AppModel.hasPrimaryDisease(profile([
            ProfileCondition(primary: true, codes: [lung], clinicalStatus: "active", verification: "confirmed"),
        ])))
        #expect(AppModel.hasPrimaryDisease(profile([ProfileCondition(primary: true, codes: [lung])])))
        #expect(!AppModel.hasPrimaryDisease(profile([
            ProfileCondition(primary: true, codes: [lung], verification: "refuted"),
        ])))
        #expect(!AppModel.hasPrimaryDisease(profile([
            ProfileCondition(label: "Bluthochdruck", primary: false, codes: [hypertension],
                             clinicalStatus: "active", verification: "confirmed"),
        ])))
        #expect(!AppModel.hasPrimaryDisease(profile([
            ProfileCondition(label: "Bluthochdruck", codes: [hypertension], clinicalStatus: "active"),
        ])))

        let own = try await ownProfileModel()
        #expect(!own.hasPrimaryDisease)
        let example = try await exampleModel()
        #expect(example.hasPrimaryDisease)
    }

    @Test("showsFictionalMarker: Beispiel oder Fixture, nie das eigene Profil")
    func showsFictionalMarker() async throws {
        let own = try await ownProfileModel()
        #expect(!own.showsFictionalMarker)
        #expect(!own.isFixtureProfile)

        let example = try await exampleModel()
        #expect(example.showsFictionalMarker)
        #expect(!example.isFixtureProfile)

        let fixture = try await startedModel(LaunchScenario(ownFixtureID: "P1-nsclc-egfr"))
        #expect(!fixture.isExampleProfile)
        #expect(fixture.isFixtureProfile)
        #expect(fixture.showsFictionalMarker)
        #expect(fixture.examplePersonLine == nil)
        #expect(fixture.selectedTab == .discover, "Fixture P1 hat eine Grunderkrankung")

        await fixture.startOwnProfile()
        #expect(!fixture.isFixtureProfile)
        #expect(!fixture.showsFictionalMarker)
    }
}
