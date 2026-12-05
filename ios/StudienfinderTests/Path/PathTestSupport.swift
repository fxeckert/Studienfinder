//  PathTestSupport.swift
//  StudienfinderTests
//
//  Gemeinsame Hilfen der Tests von „Mein Weg“ (Bauplan 12.1, P2). Nur die fiktiven Beispielprofile P1–P3 und
//  künstliche Testprofile.

import Foundation
import Testing
import StudienfinderCore
import ProfileStore
@testable import Studienfinder

final class PathTestEnvironment: Sendable {
    let directory: URL

    init(_ name: String) {
        directory = FileManager.default.temporaryDirectory
            .appending(path: "\(name)-\(UUID().uuidString)", directoryHint: .isDirectory)
    }

    func cleanUp() {
        try? FileManager.default.removeItem(at: directory)
    }

    /// Gestartetes Modell mit eigenem Ordner (der Schlüssel liegt nur im Speicher des Modells).
    @MainActor
    func startedModel(_ scenario: LaunchScenario = LaunchScenario()) async throws -> AppModel {
        let folder = directory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        let model = AppModel.makeForTesting(directory: folder, launchScenario: scenario)
        await model.start()
        try #require(model.catalog != nil, "Start-Snapshot lädt nicht")
        try #require(model.examples.count == 3, "Fiktive Beispielprofile fehlen")
        return model
    }

    /// Eigenes, leeres Profil.
    @MainActor
    func ownModel() async throws -> AppModel {
        let model = try await startedModel()
        await model.completeOnboarding(example: nil)
        try #require(model.phase == .ready)
        return model
    }

    /// Eigenes Profil mit den Daten eines fiktiven Beispiels (wie `-uiTestingOwnFixture`).
    @MainActor
    func fixtureModel(_ prefix: String) async throws -> AppModel {
        let model = try await ownModel()
        let profile = try await exampleProfile(prefix, in: model)
        await model.update { $0 = profile }
        try #require(!model.isExampleProfile)
        return model
    }

    /// Profil eines fiktiven Beispiels („P1“, „P2“, „P3“).
    @MainActor
    func exampleProfile(_ prefix: String, in model: AppModel? = nil) async throws -> Profile {
        let source: AppModel
        if let model { source = model } else { source = try await startedModel() }
        let example = try #require(source.examples.first { $0.id.hasPrefix(prefix) }, "Beispiel \(prefix) fehlt")
        return example.profile
    }
}

/// Kontext ohne AppModel.
func pathContext(_ profile: Profile, flow: QuestionFlowState = QuestionFlowState(), placeName: String? = nil) -> PathContext {
    PathContext(profile: profile, flow: flow, placeName: placeName)
}

/// Profil nach einem Schreibblock.
func applying(_ write: PathWrite?, to profile: Profile) -> Profile {
    var copy = profile
    write?.mutate?(&copy)
    return copy
}

/// Eingabe mit gewählter Karte.
func choice(_ id: String) -> PathInput {
    var input = PathInput()
    input.choice = id
    return input
}

/// Frage aus dem Katalog (bricht den Test ab, wenn es sie nicht gibt).
func question(_ id: String, sourceLocation: SourceLocation = #_sourceLocation) throws -> PathQuestion {
    try #require(PathQuestionCatalog.question(id), "Frage \(id) fehlt", sourceLocation: sourceLocation)
}
