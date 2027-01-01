//  LaunchArgumentTests.swift
//  StudienfinderTests
//
//  Launch-Argumente aus Bauplan 4.8: Parsen (inkl. Aliase results/profile) und Anwenden durch das AppModel.
//  Nur fiktive Beispielprofile (P1–P3).

import Foundation
import SwiftUI
import Testing
@testable import Studienfinder

@Suite("Launch-Argumente: Parsen")
struct LaunchArgumentParsingTests {
    private func parse(_ arguments: String...) -> LaunchScenario {
        LaunchArgument.parse(["Studienfinder", LaunchArgument.uiTesting] + arguments)
    }

    @Test("Ohne -uiTesting gilt kein Argument")
    func requiresUITesting() {
        let scenario = LaunchArgument.parse(["Studienfinder", "-uiTestingExample", "P1-nsclc-egfr", "-uiTestingGallery"])
        #expect(scenario == LaunchScenario())
    }

    @Test("Bestehende Argumente bleiben gleich")
    func existingArguments() {
        let scenario = parse("-uiTestingExample", "P1-nsclc-egfr", "-uiTestingTrial", "first", "-uiTestingSettings")
        #expect(scenario.exampleID == "P1-nsclc-egfr")
        #expect(scenario.trial == "first")
        #expect(scenario.showsSettings)
        #expect(scenario.tab == nil)
    }

    @Test("-uiTestingTab mit neuen Werten und den Aliasen results/profile", arguments: [
        ("weg", AppTab.path), ("entdecken", .discover), ("merkliste", .saved), ("info", .info),
        ("results", .discover), ("profile", .path), ("Entdecken", .discover), ("RESULTS", .discover),
    ])
    func tabValues(value: String, tab: AppTab) {
        #expect(parse("-uiTestingTab", value).tab == tab)
        #expect(AppTab(launchValue: value) == tab)
    }

    @Test("-uiTestingTab mit unbekanntem oder fehlendem Wert wird ignoriert")
    func unknownTab() {
        #expect(parse("-uiTestingTab", "ergebnisse").tab == nil)
        #expect(parse("-uiTestingTab").tab == nil)
        #expect(parse("-uiTestingTab", "-uiTestingSettings").tab == nil)
        #expect(parse("-uiTestingTab", "-uiTestingSettings").showsSettings)
    }

    @Test("-uiTestingSaved: Reihenfolge wie angegeben, ohne Leereinträge und Duplikate")
    func savedList() {
        #expect(parse("-uiTestingSaved", "NCT06667076,NCT06302777").savedIDs == ["NCT06667076", "NCT06302777"])
        #expect(parse("-uiTestingSaved", "NCT2, NCT1,,NCT2 ").savedIDs == ["NCT2", "NCT1"])
        #expect(parse().savedIDs.isEmpty)
    }

    @Test("-uiTestingQuestion und -uiTestingOwnFixture")
    func questionAndFixture() {
        let scenario = parse("-uiTestingOwnFixture", "P1-nsclc-egfr", "-uiTestingQuestion", "findings.metastatic")
        #expect(scenario.ownFixtureID == "P1-nsclc-egfr")
        #expect(scenario.questionID == "findings.metastatic")
        #expect(scenario.exampleID == nil)
    }

    @Test("-uiTestingOnboardingPage nur 1 bis 3")
    func onboardingPage() {
        #expect(parse("-uiTestingOnboardingPage", "1").onboardingPage == 1)
        #expect(parse("-uiTestingOnboardingPage", "3").onboardingPage == 3)
        #expect(parse("-uiTestingOnboardingPage", "0").onboardingPage == nil)
        #expect(parse("-uiTestingOnboardingPage", "4").onboardingPage == nil)
        #expect(parse("-uiTestingOnboardingPage", "zwei").onboardingPage == nil)
    }

    @Test("-uiTestingAppearance light|dark")
    func appearance() {
        #expect(parse("-uiTestingAppearance", "dark").appearance == .dark)
        #expect(parse("-uiTestingAppearance", "light").appearance == .light)
        #expect(parse("-uiTestingAppearance", "grau").appearance == nil)
        #expect(parse().appearance == nil)
    }

    @Test("-uiTestingCatalogState mit allen Zuständen", arguments: CatalogTestState.allCases)
    func catalogState(state: CatalogTestState) {
        #expect(parse("-uiTestingCatalogState", state.rawValue).catalogState == state)
        #expect(parse("-uiTestingCatalogState", state.rawValue.uppercased()).catalogState == state)
    }

    @Test("-uiTestingCatalogState mit unbekanntem Wert wird ignoriert")
    func unknownCatalogState() {
        #expect(parse("-uiTestingCatalogState", "offline").catalogState == nil)
    }

    @Test("-uiTestingGallery und -uiTestingLocked")
    func galleryAndLocked() {
        #expect(parse("-uiTestingGallery").showsGallery)
        #expect(!parse("-uiTestingGallery").showsLockScreen)
        #expect(parse("-uiTestingLocked").showsLockScreen)
        #expect(!parse("-uiTestingLocked").showsGallery)
        #expect(!parse().showsGallery)
        #expect(!parse().showsLockScreen)
    }

    @Test("Alle Argumente zusammen")
    func everything() {
        let scenario = parse(
            "-uiTestingExample", "P2-mamma-hr-pos", "-uiTestingTab", "merkliste", "-uiTestingTrial", "NCT06667076",
            "-uiTestingSaved", "NCT06667076", "-uiTestingQuestion", "about.sex", "-uiTestingOwnFixture", "P3-als",
            "-uiTestingOnboardingPage", "2", "-uiTestingAppearance", "dark", "-uiTestingCatalogState", "expired",
            "-uiTestingGallery", "-uiTestingLocked", "-uiTestingSettings"
        )
        #expect(scenario == LaunchScenario(
            exampleID: "P2-mamma-hr-pos", tab: .saved, trial: "NCT06667076", showsSettings: true,
            savedIDs: ["NCT06667076"], questionID: "about.sex", ownFixtureID: "P3-als", onboardingPage: 2,
            appearance: .dark, catalogState: .expired, showsGallery: true, showsLockScreen: true
        ))
    }

    @Test("Der Testlauf zählt nicht als UI-Test und hostet die Modultests")
    func unitTestHost() {
        #expect(!LaunchArgument.isUITesting)
        #expect(LaunchArgument.isUnitTestHost)
        #expect(LaunchArgument.scenario == LaunchScenario())
    }
}

@MainActor
@Suite("Launch-Argumente: Anwenden im AppModel")
final class LaunchScenarioApplicationTests {
    private let directory: URL

    init() {
        directory = FileManager.default.temporaryDirectory
            .appending(path: "LaunchScenarioTests-\(UUID().uuidString)", directoryHint: .isDirectory)
    }

    deinit {
        try? FileManager.default.removeItem(at: directory)
    }

    /// Startet ein Modell mit fester Uhr. Ohne Angabe steht sie vor jedem Ablaufdatum, damit der Katalog nur durch
    /// einen Testzustand abläuft und nie durch das Datum des Testlaufs.
    private func startedModel(_ scenario: LaunchScenario, now: Date = .distantPast) async -> AppModel {
        let folder = directory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        let model = AppModel.makeForTesting(directory: folder, launchScenario: scenario, now: { now })
        await model.start()
        return model
    }

    @Test("Beispiel, Tab Merkliste und vorab gefüllte Merkliste")
    func exampleTabAndSaved() async {
        let model = await startedModel(LaunchScenario(
            exampleID: "P1-nsclc-egfr", tab: .saved, savedIDs: ["NCT06667076", "NCT06302777"]
        ))
        #expect(model.phase == .ready)
        #expect(model.isExampleProfile)
        #expect(model.selectedTab == .saved)
        #expect(model.savedTrialIDs == ["NCT06667076", "NCT06302777"])
    }

    @Test("Studie öffnet im Tab Entdecken")
    func trialOpensInDiscover() async {
        let model = await startedModel(LaunchScenario(exampleID: "P1-nsclc-egfr", tab: .info, trial: "NCT06667076"))
        #expect(model.selectedTab == .discover)
        #expect(model.pendingTrialRoute == TrialRoute(nctId: "NCT06667076"))
    }

    @Test("Fixture als eigenes Profil mit Frage-Sheet")
    func fixtureWithQuestion() async {
        let model = await startedModel(LaunchScenario(questionID: "findings.metastatic", ownFixtureID: "P1-nsclc-egfr"))
        #expect(model.phase == .ready)
        #expect(!model.isExampleProfile)
        #expect(model.isFixtureProfile)
        #expect(model.profile?.id == "P1-nsclc-egfr")
        #expect(model.pathRequest?.target == .question("findings.metastatic"))
        #expect(model.pathRequest?.singleQuestion == false)
    }

    @Test("Frage-Argument wirkt im Beispielprofil nicht")
    func questionIgnoredForExample() async {
        let model = await startedModel(LaunchScenario(exampleID: "P1-nsclc-egfr", questionID: "about.sex"))
        #expect(model.pathRequest == nil)
    }

    @Test("Ohne Argumente: Onboarding, Start-Tab Entdecken, keine Testzustände")
    func noArguments() async {
        let model = await startedModel(LaunchScenario())
        #expect(model.phase == .onboarding)
        #expect(model.selectedTab == .discover)
        #expect(!model.isCatalogExpired)
        #expect(!model.isCatalogIncomplete)
        #expect(model.missingTrialCount == 0)
        #expect(model.degradedMessage == nil)
    }

    @Test("Mitgelieferter Katalog: vor dem Ablaufdatum gültig, danach abgelaufen")
    func catalogExpiresByClock() async throws {
        let expiresAt = try #require(await startedModel(LaunchScenario()).catalog?.expiresAt)

        let before = await startedModel(LaunchScenario(), now: expiresAt.addingTimeInterval(-1))
        #expect(!before.isCatalogExpired)

        let after = await startedModel(LaunchScenario(), now: expiresAt.addingTimeInterval(1))
        #expect(after.isCatalogExpired)
    }

    @Test("Katalog-Testzustände: abgelaufen, unvollständig, eingeschränkt")
    func catalogBannerStates() async {
        let expired = await startedModel(LaunchScenario(exampleID: "P1-nsclc-egfr", catalogState: .expired))
        #expect(expired.isCatalogExpired)
        #expect(expired.phase == .ready)

        let incomplete = await startedModel(LaunchScenario(exampleID: "P1-nsclc-egfr", catalogState: .incomplete))
        #expect(incomplete.isCatalogIncomplete)
        #expect(incomplete.missingTrialCount == AppModel.testMissingTrialCount)

        let degraded = await startedModel(LaunchScenario(exampleID: "P1-nsclc-egfr", catalogState: .degraded))
        #expect(degraded.degradedMessage == Wording.App.degradedDefault)
    }

    @Test("Katalog-Testzustände: abgeschaltet und fehlgeschlagen mit festen Texten")
    func catalogPhaseStates() async {
        let disabled = await startedModel(LaunchScenario(exampleID: "P1-nsclc-egfr", catalogState: .disabled))
        #expect(disabled.phase == .disabled(Wording.App.disabledDefault))
        #expect(disabled.isExampleProfile, "Das Beispiel wird trotzdem geladen (Einstellungen bleiben nutzbar)")
        #expect(!disabled.isCatalogFailure, "Abschaltung ist kein Ladefehler des Katalogs")

        let failed = await startedModel(LaunchScenario(catalogState: .failed, showsGallery: false))
        guard case .failed(let message) = failed.phase else {
            Issue.record("Zustand „fehlgeschlagen“ erwartet, ist \(failed.phase)")
            return
        }
        #expect(!message.isEmpty)
        #expect(failed.isCatalogFailure, "Ladefehler des Katalogs: Die Fehlerseite sagt, dass das Profil erhalten bleibt")
        #expect(!message.contains("beschädigt"), "Kein Fachbegriff: \(message)")
    }
}
