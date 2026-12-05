//  StartSnapshotDisplayTests.swift
//  StudienfinderTests
//
//  Daten-Spur in der App (Bauplan 8.4, 13.2 P6, 13.5): Der mitgelieferte Start-Snapshot liefert über `TrialDisplay`
//  deutsche Kurztitel mit KI-Merkmal. Geprüft am geladenen Katalog des AppModel (Bundle-Snapshot, nicht die Fixture),
//  ohne Profil. Die Texte selbst werden nicht wörtlich verglichen: Sie können sich nach der menschlichen Durchsicht
//  (Release-Tor E5 a) noch ändern.

import Foundation
import Testing
import StudienfinderCore
import Catalog
@testable import Studienfinder

@MainActor
@Suite("Start-Snapshot: deutsche Kurztitel mit KI-Merkmal")
final class StartSnapshotDisplayTests {
    private let directory: URL

    init() {
        directory = FileManager.default.temporaryDirectory
            .appending(path: "StartSnapshotDisplayTests-\(UUID().uuidString)", directoryHint: .isDirectory)
    }

    deinit {
        try? FileManager.default.removeItem(at: directory)
    }

    private func loadedTrials() async throws -> [TrialEntry] {
        let model = AppModel.makeForTesting(directory: directory)
        await model.start()
        let catalog = try #require(model.catalog, "Start-Snapshot lädt nicht")
        return catalog.trials
    }

    @Test("COPERNICUS (NCT06667076): deutscher Kurztitel, Einzeiler, isAIText")
    func copernicusHasGermanShortTitle() async throws {
        let trials = try await loadedTrials()
        let copernicus = try #require(trials.first { $0.nctId == "NCT06667076" })
        let shortTitle = try #require(copernicus.displayTexts?.shortTitleDe, "display_texts fehlt im Start-Snapshot")

        let heading = TrialDisplay.title(copernicus)
        #expect(heading.isAIText)
        #expect(!heading.isEnglish)
        #expect(heading.text == shortTitle.trimmingCharacters(in: .whitespacesAndNewlines))
        #expect(heading.text != copernicus.title.trimmingCharacters(in: .whitespacesAndNewlines))
        #expect(TrialDisplay.oneLiner(copernicus)?.isEmpty == false)
        #expect(TrialDisplay.isAIText(copernicus))
        #expect(TrialDisplay.identifierLine(copernicus) == "COPERNICUS · NCT06667076")
        #expect(TrialDisplay.aiMarker == "Kurztext von KI erstellt")
    }

    @Test("Alle 25 Studien des Start-Snapshots haben einen deutschen Kurztitel mit KI-Merkmal")
    func everyTrialHasGermanShortTitle() async throws {
        let trials = try await loadedTrials()
        #expect(trials.count == 25)
        for trial in trials {
            let heading = TrialDisplay.title(trial)
            #expect(heading.isAIText, "\(trial.nctId)")
            #expect(!heading.isEnglish, "\(trial.nctId)")
            #expect(TrialDisplay.oneLiner(trial)?.isEmpty == false, "\(trial.nctId)")
        }
    }
}
