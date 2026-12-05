import Foundation
import StudienfinderCore
import Testing
@testable import Catalog

@Suite("TrialTopic: Organ-Piktogramm-Zuordnung")
struct TrialTopicTests {
    /// Goldtabelle (Bauplan 9.4) über alle 25 Studien des Snapshots. Weicht eine Studie ab, ist die Regel falsch
    /// umgesetzt; die Tabelle wird nur angepasst, wenn sich eine Studie durch einen neuen Snapshot geändert hat.
    static let goldTable: [String: TrialTopic] = [
        "NCT04108936": .verdauung, "NCT05254171": .verdauung,
        "NCT04928846": .lunge, "NCT06119581": .lunge, "NCT06667076": .lunge, "NCT06767514": .lunge,
        "NCT05384626": .lunge,  // über ICD C34
        "NCT05633654": .brust, "NCT06201234": .brust,
        "NCT07413939": .brust,  // keine MeSH-Daten, über ICD C50
        "NCT05786196": .augeOhr,
        "NCT06128629": .herz, "NCT06302777": .herz,
        "NCT06142760": .nierenUnterleib,
        "NCT06324357": .allgemein,  // Brust + Verdauung
        "NCT06429176": .allgemein,  // Lunge + Verdauung
        "NCT06351592": .kopfNerven, "NCT06617884": .kopfNerven, "NCT06877143": .kopfNerven, "NCT07322003": .kopfNerven,
        "NCT07412756": .kopfNerven,
        "NCT06696183": .blut, "NCT07220564": .blut, "NCT07422480": .blut,
        "NCT07137598": .knochenGelenke,
    ]

    @Test("Goldtabelle: alle 25 Studien aus Fixtures/release")
    func goldTable() async throws {
        let cache = try TemporaryDirectory("topic")
        defer { cache.remove() }
        let store = CatalogStore(configuration: testConfiguration(), snapshotDirectory: Fixture.releaseDirectory, cacheDirectory: cache.url)
        let trials = try await store.loadInitial().trials
        #expect(Self.goldTable.count == 25)
        #expect(Set(trials.map(\.nctId)) == Set(Self.goldTable.keys))
        for trial in trials {
            #expect(TrialTopic.forTrial(trial) == Self.goldTable[trial.nctId], "\(trial.nctId)")
        }
    }

    // MARK: - ICD-10-GM-Blöcke

    @Test("forICD: Blockgrenzen, Buchstabenbereiche und Codes ohne Organ",
          arguments: [
              ("C00", TrialTopic.verdauung), ("C16.0", .verdauung), ("C26.9", .verdauung), ("C30", .lunge), ("C34.1", .lunge),
              ("C39", .lunge), ("C40", .knochenGelenke), ("C41.2", .knochenGelenke), ("C43", .haut), ("C44.9", .haut),
              ("C50.9", .brust), ("C51", .nierenUnterleib), ("C53", .nierenUnterleib), ("C68", .nierenUnterleib),
              ("C69", .augeOhr), ("C70", .kopfNerven), ("C71.9", .kopfNerven), ("C72", .kopfNerven), ("C81", .blut),
              ("C92.0", .blut), ("C96", .blut), ("D50", .blut), ("D66", .blut), ("D46", nil), ("D77", .blut),
              ("F32", .kopfNerven), ("G12.2", .kopfNerven), ("G20", .kopfNerven), ("H40.1", .augeOhr), ("H90", .augeOhr),
              ("I10.90", .herz), ("I50", .herz), ("J44", .lunge), ("K50", .verdauung), ("L40", .haut), ("M05", .knochenGelenke),
              ("N18", .nierenUnterleib), ("O10", .nierenUnterleib),
          ] as [(String, TrialTopic?)])
    func icdBlocks(code: String, expected: TrialTopic?) {
        #expect(TrialTopic.forICD(code) == expected, "\(code)")
    }

    @Test("forICD: übrige C, D00–D48, A, B, E, P, Q, R, S, T, Z → nil",
          arguments: ["C27", "C42", "C45", "C49", "C73", "C77", "C78.6", "C79.3", "C80", "C97", "D00", "D48", "D78", "D89",
                      "A15", "B20", "E84", "E85", "P07", "Q21", "R52", "S72", "T81", "Z94", "U07"])
    func icdWithoutOrgan(code: String) {
        #expect(TrialTopic.forICD(code) == nil, "\(code)")
    }

    @Test("forICD: Schreibweisen und unlesbare Codes")
    func icdNormalization() {
        #expect(TrialTopic.forICD("c34.1") == .lunge)
        #expect(TrialTopic.forICD("  C50 ") == .brust)
        #expect(TrialTopic.forICD("C18-C20") == .verdauung)
        for code in ["", "C", "C5", "803", "586", "CXX", "C3A", "Ä12", "-C34", "C٣٤"] {
            #expect(TrialTopic.forICD(code) == nil, "\(code)")
        }
    }

    // MARK: - Regel

    private func condition(_ code: String, negated: Bool? = false, otherMalignancy: Bool? = nil, kind: String = "condition") -> Condition {
        Condition(kind: kind, negated: negated, label: code, codes: [Code(system: "ICD-10-GM", code: code)], otherMalignancy: otherMalignancy)
    }

    private func diagnosis(_ conditions: [Condition], type: String = "inclusion", category: String = "primary_diagnosis") -> Criterion {
        Criterion(id: "I1", type: type, category: category, logic: "any", conditions: conditions)
    }

    private func trial(mesh: [String] = [], ancestors: [String] = [], criteria: [Criterion] = []) -> TrialEntry {
        TrialEntry(nctId: "NCT00000009", title: "x", meshTerms: mesh, meshAncestors: ancestors, rules: RuleSet(criteria: criteria))
    }

    @Test("Genau ein MeSH-Kandidat → dieses Organ; mehrere → allgemein")
    func meshCandidates() {
        #expect(TrialTopic.forTrial(trial(mesh: ["Carcinoma, Non-Small-Cell Lung"], ancestors: ["Respiratory Tract Diseases", "Neoplasms"])) == .lunge)
        #expect(TrialTopic.forTrial(trial(ancestors: ["Mental Disorders"])) == .kopfNerven)
        #expect(TrialTopic.forTrial(trial(ancestors: ["Stomatognathic Diseases"])) == .verdauung)
        #expect(TrialTopic.forTrial(trial(ancestors: ["Otorhinolaryngologic Diseases"])) == .augeOhr)
        // mehrere MeSH-Bereiche, aber dasselbe Organ
        #expect(TrialTopic.forTrial(trial(ancestors: ["Urogenital Diseases", "Male Urogenital Diseases"])) == .nierenUnterleib)
        #expect(TrialTopic.forTrial(trial(ancestors: ["Nervous System Diseases", "Mental Disorders"])) == .kopfNerven)
        // verschiedene Organe (Basket-/Multiorgan-Studie)
        #expect(TrialTopic.forTrial(trial(ancestors: ["Respiratory Tract Diseases", "Digestive System Diseases"])) == .allgemein)
        #expect(TrialTopic.forTrial(trial(ancestors: ["Cardiovascular Diseases", "Hemic and Lymphatic Diseases"])) == .allgemein)
        // MeSH-Kandidat schlägt ICD und Haut-Hinweis
        #expect(TrialTopic.forTrial(trial(ancestors: ["Musculoskeletal Diseases", "Skin and Connective Tissue Diseases"],
                                          criteria: [diagnosis([condition("L40")])])) == .knochenGelenke)
    }

    @Test("Brust über MeSH-Begriff „Breast“ (Groß-/Kleinschreibung egal), nur aus mesh_terms")
    func breast() {
        #expect(TrialTopic.forTrial(trial(mesh: ["Breast Neoplasms"], ancestors: ["Skin and Connective Tissue Diseases"])) == .brust)
        #expect(TrialTopic.forTrial(trial(mesh: ["triple negative BREAST neoplasms"])) == .brust)
        #expect(TrialTopic.forTrial(trial(mesh: ["Breast Neoplasms"], ancestors: ["Digestive System Diseases"])) == .allgemein)
        // „Breast“ nur unter den Vorfahren zählt nicht
        #expect(TrialTopic.forTrial(trial(ancestors: ["Breast Diseases", "Skin and Connective Tissue Diseases"])) == .haut)
    }

    @Test("Ohne Kandidaten: ICD der Diagnose-Einschlusskriterien, dann Haut-Hinweis, sonst allgemein")
    func icdFallback() {
        #expect(TrialTopic.forTrial(trial(ancestors: ["Neoplasms"], criteria: [diagnosis([condition("C34")])])) == .lunge)
        #expect(TrialTopic.forTrial(trial(criteria: [diagnosis([condition("C50"), condition("C50.9")])])) == .brust)
        // mehrere Organe über ICD → allgemein (auch mit Haut-Hinweis)
        #expect(TrialTopic.forTrial(trial(ancestors: ["Skin and Connective Tissue Diseases"],
                                          criteria: [diagnosis([condition("C50"), condition("C16")])])) == .allgemein)
        // Codes ohne Organ werden verworfen
        #expect(TrialTopic.forTrial(trial(criteria: [diagnosis([condition("C78.6"), condition("C34")])])) == .lunge)
        #expect(TrialTopic.forTrial(trial(criteria: [diagnosis([condition("E84"), condition("803")])])) == .allgemein)
        // Haut-Hinweis nur ohne Kandidaten und ohne ICD-Organ
        #expect(TrialTopic.forTrial(trial(ancestors: ["Skin and Connective Tissue Diseases", "Immune System Diseases"])) == .haut)
        #expect(TrialTopic.forTrial(trial(ancestors: ["Skin and Connective Tissue Diseases"],
                                          criteria: [diagnosis([condition("Z94")])])) == .haut)
        #expect(TrialTopic.forTrial(trial()) == .allgemein)
        #expect(TrialTopic.forTrial(trial(ancestors: ["Neoplasms", "Infections"])) == .allgemein)
    }

    @Test("ICD-Rückfall ignoriert verneinte Bedingungen, andere Krebserkrankungen, Ausschluss und andere Kategorien")
    func icdFallbackFilters() {
        let ignored: [Criterion] = [
            diagnosis([condition("C34", negated: true)]),
            diagnosis([condition("C34", otherMalignancy: true)]),
            diagnosis([condition("C34")], type: "exclusion"),
            diagnosis([condition("C34")], category: "comorbidity"),
            diagnosis([condition("C34", kind: "biomarker")]),
        ]
        for (index, criterion) in ignored.enumerated() {
            #expect(TrialTopic.forTrial(trial(criteria: [criterion])) == .allgemein, "Fall \(index)")
        }
        #expect(TrialTopic.forTrial(trial(criteria: ignored + [diagnosis([condition("C61", negated: nil)])])) == .nierenUnterleib)
        #expect(TrialTopic.forTrial(trial(criteria: [diagnosis([condition("C34", otherMalignancy: false)])])) == .lunge)
    }

    @Test("Namen der Bereiche (nur Tests/Debug)")
    func accessibilityNames() {
        #expect(TrialTopic.allCases.count == 11)
        #expect(TrialTopic.lunge.accessibilityName == "Lunge")
        #expect(TrialTopic.brust.accessibilityName == "Brust")
        #expect(TrialTopic.allgemein.accessibilityName == "Allgemein")
        let names = TrialTopic.allCases.map(\.accessibilityName)
        #expect(Set(names).count == names.count)
        #expect(names.allSatisfy { !$0.isEmpty && $0.first?.isUppercase == true })
    }
}
