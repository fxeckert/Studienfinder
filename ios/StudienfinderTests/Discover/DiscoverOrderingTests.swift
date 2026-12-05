//  DiscoverOrderingTests.swift
//  StudienfinderTests
//
//  Reihenfolge auf „Entdecken“ (Bauplan 6.2 Nr. 5, E1, 12.1): Standard `.distance`; `.distance` sortiert nach
//  Entfernung, ohne Entfernung zuletzt, ohne Wohnort alphabetisch nach Kurztitel; `.engineRank` = Reihenfolge von
//  `model.sections`. Künstliche Auswertungen und das fiktive Beispiel P1.

import Foundation
import Testing
import StudienfinderCore
import Catalog
@testable import Studienfinder

@MainActor
@Suite("DiscoverOrdering")
final class DiscoverOrderingTests {
    private typealias F = DiscoverFixtures
    private let directory: URL

    init() {
        directory = FileManager.default.temporaryDirectory
            .appending(path: "DiscoverOrderingTests-\(UUID().uuidString)", directoryHint: .isDirectory)
    }

    deinit {
        try? FileManager.default.removeItem(at: directory)
    }

    private func match(_ nctId: String, km: Int?) -> TrialMatch {
        F.match(.possiblyEligible, [], nctId: nctId,
                nearest: km.map { NearestSite(facility: "Klinik", city: "Ort", km: $0) })
    }

    private let titles = [
        "NCT1": "Zeta-Studie", "NCT2": "Alpha-Studie", "NCT3": "Ärzte-Studie", "NCT4": "Studie 10", "NCT5": "Studie 2",
    ]

    private func title(_ match: TrialMatch) -> String { titles[match.nctId] ?? match.nctId }

    @Test("Standard ist .distance (E1 Variante A)")
    func defaultIsDistance() {
        #expect(DiscoverOrdering.current == .distance)
        #expect(DiscoverOrdering.current.line == "Nach Entfernung sortiert")
        #expect(DiscoverOrdering.distance.info.contains("keine Empfehlung"))
        #expect(DiscoverOrdering.engineRank.info.contains("keine Empfehlung"))
    }

    @Test(".distance: aufsteigend nach km, gleiche km nach Titel, ohne km zuletzt (alphabetisch)")
    func distanceSorts() {
        let input = [match("NCT1", km: 300), match("NCT2", km: nil), match("NCT3", km: 12), match("NCT4", km: 300),
                     match("NCT5", km: nil)]
        let ordered = DiscoverOrdering.distance.ordered(input, hasHome: true, title: title).map(\.nctId)
        // 12 km, dann 300 km (Studie 10 vor Zeta), dann ohne km: Alpha vor Studie 2.
        #expect(ordered == ["NCT3", "NCT4", "NCT1", "NCT2", "NCT5"])
    }

    @Test(".distance ohne Wohnort: alphabetisch nach Kurztitel (localizedStandardCompare)")
    func withoutHomeAlphabetical() {
        let input = [match("NCT1", km: 5), match("NCT4", km: 1), match("NCT3", km: nil), match("NCT5", km: 2),
                     match("NCT2", km: 9)]
        let ordered = DiscoverOrdering.distance.ordered(input, hasHome: false, title: title).map(\.nctId)
        // Alpha, Ärzte, Studie 2, Studie 10, Zeta – Umlaut wie A, Zahlen numerisch.
        #expect(ordered == ["NCT2", "NCT3", "NCT5", "NCT4", "NCT1"])
    }

    @Test(".engineRank: unverändert die Reihenfolge der Eingabe")
    func engineRankKeepsOrder() {
        let input = [match("NCT1", km: 300), match("NCT2", km: nil), match("NCT3", km: 12)]
        #expect(DiscoverOrdering.engineRank.ordered(input, hasHome: true, title: title).map(\.nctId)
            == ["NCT1", "NCT2", "NCT3"])
        #expect(DiscoverOrdering.engineRank.line == "Reihenfolge")
    }

    @Test("P1: .engineRank = model.sections, .distance nach Entfernung (Frankfurt vor Stuttgart)")
    func exampleP1() async throws {
        let model = try await F.exampleModel(in: directory)
        let sections = model.sections
        let title: (TrialMatch) -> String = { match in
            model.trial(for: match.nctId).map { TrialDisplay.title($0).text } ?? match.title
        }
        for section in [sections.possible, sections.unlikely, sections.otherArea] {
            #expect(DiscoverOrdering.engineRank.ordered(section, hasHome: true, title: title).map(\.nctId)
                == section.map(\.nctId))
            let byDistance = DiscoverOrdering.distance.ordered(section, hasHome: true, title: title)
            #expect(Set(byDistance.map(\.nctId)) == Set(section.map(\.nctId)))
            let kms = byDistance.map { $0.nearestSite?.km ?? Int.max }
            #expect(kms == kms.sorted())
        }
        let possible = DiscoverOrdering.distance.ordered(sections.possible, hasHome: true, title: title).map(\.nctId)
        #expect(possible == [F.mainImage, F.copernicus])
    }
}
