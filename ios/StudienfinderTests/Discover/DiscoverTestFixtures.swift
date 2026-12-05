//  DiscoverTestFixtures.swift
//  StudienfinderTests
//
//  Gemeinsame Hilfen der P3-Modultests (Entdecken, Merkliste, Bereit): künstliche Kriterien und Auswertungen sowie
//  ein gestartetes Modell mit einem fiktiven Beispielprofil (P1–P3) bzw. dessen Daten als eigenes Profil.
//  Keine echten Patientendaten.

import Foundation
import Testing
import StudienfinderCore
import Catalog
@testable import Studienfinder

enum DiscoverFixtures {
    static let copernicus = "NCT06667076"
    static let mainImage = "NCT06302777"

    static func criterion(
        _ id: String, type: String = "inclusion", category: String = "other", summary: String,
        question: String? = nil
    ) -> Criterion {
        Criterion(id: id, type: type, summaryDe: summary, category: category, patientQuestionDe: question)
    }

    static func result(_ criterion: Criterion, _ met: TV, cause: UnknownCause? = nil, core: TV? = nil)
        -> CriterionResult {
        CriterionResult(
            criterion: criterion, met: met, unknownCause: met == .unknown ? (cause ?? .missingInfo) : nil, core: core
        )
    }

    static func match(
        _ status: MatchStatus, _ results: [CriterionResult], nctId: String = "NCT00000001",
        nearest: NearestSite? = nil, relevanceNote: String? = nil, title: String = "Registry title"
    ) -> TrialMatch {
        TrialMatch(nctId: nctId, title: title, status: status, cohort: nil, results: results,
                   nearestSite: nearest, relevanceNote: relevanceNote)
    }

    /// Gestartetes Modell in einem eigenen temporären Ordner (Schlüssel nur im Speicher).
    @MainActor
    static func startedModel(in directory: URL) async throws -> AppModel {
        let model = AppModel.makeForTesting(directory: directory.appending(path: UUID().uuidString))
        await model.start()
        try #require(model.catalog != nil, "Start-Snapshot lädt nicht")
        try #require(model.examples.count == 3, "Fiktive Beispielprofile fehlen")
        return model
    }

    /// Fiktives Beispiel als Beispielprofil.
    @MainActor
    static func exampleModel(_ id: String = "P1-nsclc-egfr", in directory: URL) async throws -> AppModel {
        let model = try await startedModel(in: directory)
        let example = try #require(model.examples.first { $0.id == id })
        await model.completeOnboarding(example: example)
        try #require(model.isExampleProfile)
        try #require(!model.matches.isEmpty, "Keine Auswertung für \(id)")
        return model
    }
}
