//  PathQuestionCatalogTests.swift
//  StudienfinderTests
//
//  Fragenkatalog (Bauplan 5.4, 12.1): Anwendbarkeit und Anzahl je Station für P1/P2/P3 und Mann/Frau, die
//  Options-Konvention `unknown` (5.3), `disease.onset` ohne Erkrankungsart, `diseaseDependentIDs`.

import Foundation
import Testing
import StudienfinderCore
import ProfileStore
@testable import Studienfinder

@MainActor
@Suite("Mein Weg: Fragenkatalog")
final class PathQuestionCatalogTests {
    private let environment = PathTestEnvironment("PathQuestionCatalogTests")

    deinit {
        environment.cleanUp()
    }

    private func ids(_ station: PathStation, _ context: PathContext) -> [String] {
        PathQuestionCatalog.applicable(station, context).map(\.id)
    }

    // MARK: Anwendbarkeit und Anzahl (Tabelle 5.4)

    @Test("P1 (NSCLC metastasiert): 4 · 7 · 13 · 3 · 1")
    func countsP1() async throws {
        let context = pathContext(try await environment.exampleProfile("P1"))
        #expect(ids(.aboutYou, context) == ["about.birth", "about.sex", "about.pregnancy", "about.childbearing"])
        #expect(ids(.disease, context) == [
            "disease.primary", "disease.lungType", "disease.histology", "disease.course", "disease.otherConditions",
            "disease.infections", "disease.conditionsComplete",
        ])
        let findings = ids(.findings, context)
        #expect(findings.count == 13, "Befunde: \(findings)")
        #expect((13...14).contains(findings.count))
        #expect(findings.filter { $0.hasPrefix("findings.marker.") }.count == 5)
        #expect(!findings.contains("findings.locallyAdvanced"), "Metastasiert: keine Frage nach „lokal fortgeschritten“")
        #expect(!findings.contains("findings.alsfrs"))
        #expect(ids(.therapies, context) == ["therapies.treated", "therapies.comedication", "therapies.complete"])
        #expect(ids(.home, context) == ["home.place"])
    }

    @Test("P2 (Brust metastasiert): 4 · 6 · 16 · 4 · 1")
    func countsP2() async throws {
        let context = pathContext(try await environment.exampleProfile("P2"))
        #expect(ids(.aboutYou, context).count == 4)
        #expect(ids(.disease, context).count == 6)
        #expect(!ids(.disease, context).contains("disease.lungType"))
        let findings = ids(.findings, context)
        #expect(findings.count == 16, "Befunde: \(findings)")
        #expect(findings.filter { $0.hasPrefix("findings.marker.") }.count == 7)
        #expect((3...4).contains(ids(.therapies, context).count))
        #expect(ids(.home, context).count == 1)
    }

    @Test("P3 (ALS, männlich): 2 · 6 · 6 · 5 · 1")
    func countsP3() async throws {
        let context = pathContext(try await environment.exampleProfile("P3"))
        #expect(ids(.aboutYou, context) == ["about.birth", "about.sex"])
        #expect(ids(.disease, context) == [
            "disease.primary", "disease.onset", "disease.otherConditions", "disease.infections", "disease.alsAids",
            "disease.conditionsComplete",
        ])
        #expect(ids(.findings, context) == [
            "findings.geneTested", "findings.marker.SOD1", "findings.marker.C9orf72", "findings.marker.FUS",
            "findings.labs", "findings.alsfrs",
        ])
        #expect(ids(.therapies, context) == [
            "therapies.treated", "therapies.list", "therapies.alsMeds", "therapies.comedication", "therapies.complete",
        ])
        #expect(ids(.home, context).count == 1)
    }

    @Test("ALS ohne Gentest: 3 Befund-Fragen")
    func alsWithoutGeneTest() async throws {
        var profile = try await environment.exampleProfile("P3")
        profile.biomarkers = []
        #expect(ids(.findings, pathContext(profile)) == ["findings.geneTested", "findings.labs", "findings.alsfrs"])
        let tested = pathContext(profile, flow: QuestionFlowState(gateAnswers: ["findings.geneTested": "yes"]))
        #expect(ids(.findings, tested).count == 6)
    }

    @Test("Mann 2, Frau 4 Fragen „Über Sie“; ohne Erkrankung keine Befunde")
    func sexAndEmptyProfile() {
        var female = Profile(id: "test")
        female.sex = "female"
        var male = Profile(id: "test")
        male.sex = "male"
        #expect(ids(.aboutYou, pathContext(female)).count == 4)
        #expect(ids(.aboutYou, pathContext(male)).count == 2)
        let empty = pathContext(Profile(id: "test"))
        #expect(ids(.aboutYou, empty).count == 4, "Ohne Angabe zum Geschlecht wie Frau")
        #expect(ids(.disease, empty) == [
            "disease.primary", "disease.otherConditions", "disease.infections", "disease.conditionsComplete",
        ])
        #expect(ids(.findings, empty).isEmpty)
        #expect(ids(.therapies, empty) == ["therapies.treated", "therapies.comedication", "therapies.complete"])
    }

    @Test("Metastasen Ja → Frage nach den Orten; Nein → lokal fortgeschritten und Operation")
    func metastaticDependents() async throws {
        let profile = try await environment.exampleProfile("P1")
        let context = pathContext(profile)
        let metastatic = try question("findings.metastatic")
        let no = applying(metastatic.write(choice(PathOption.no), context), to: profile)
        let after = ids(.findings, pathContext(no))
        #expect(!after.contains("findings.sites"))
        #expect(after.contains("findings.locallyAdvanced"))
        #expect(after.contains("findings.unresectable"))
    }

    // MARK: Options-Konvention (5.3)

    @Test("Jede Frage außer `therapies.list` hat eine Karte `unknown`; Options-IDs eindeutig und ohne Leerzeichen")
    func unknownOptionEverywhere() async throws {
        var contexts: [PathContext] = []
        for prefix in ["P1", "P2", "P3"] {
            let profile = try await environment.exampleProfile(prefix)
            contexts.append(pathContext(profile))
            contexts.append(pathContext(profile, flow: QuestionFlowState(gateAnswers: [
                "findings.molecularTested": "yes", "findings.geneTested": "yes", "therapies.treated": "yes",
            ])))
        }
        var female = Profile(id: "test")
        female.sex = "female"
        contexts.append(pathContext(female))
        var seen = Set<String>()
        for context in contexts {
            for question in PathQuestionCatalog.ordered where question.isApplicable(context) {
                seen.insert(question.id)
                let options = question.optionIDs(context)
                #expect(Set(options).count == options.count, "\(question.id): doppelte Options-IDs \(options)")
                #expect(options.allSatisfy { !$0.contains(" ") }, "\(question.id): \(options)")
                if question.id == "therapies.list" { continue }
                #expect(options.contains(PathOption.unknown), "\(question.id) hat keine Karte `unknown`")
            }
        }
        // Alle Fragen außer den Markern anderer Erkrankungen wurden geprüft.
        let unchecked = PathQuestionCatalog.ordered.map(\.id).filter { !seen.contains($0) }
        #expect(unchecked.allSatisfy { $0.hasPrefix("findings.marker.") || ["disease.hemaResponse", "findings.locallyAdvanced", "findings.unresectable"].contains($0) },
                "Nicht geprüft: \(unchecked)")
    }

    // MARK: Erkrankungsart

    @Test("`disease.onset` gilt nicht ohne Erkrankungsart (`diseaseKind == nil`)")
    func onsetNeedsKind() async throws {
        let onset = try question("disease.onset")
        #expect(!onset.isApplicable(pathContext(Profile(id: "test"))))
        // Nur Bluthochdruck, keine Grunderkrankung
        let als = try await environment.exampleProfile("P3")
        #expect(onset.isApplicable(pathContext(als)))
        var refuted = als
        if let index = ProfileICD.primaryIndex(in: refuted) {
            refuted.conditions[index].verification = "refuted"
        }
        #expect(!onset.isApplicable(pathContext(refuted)), "Widerlegte Grunderkrankung zählt nicht")
    }

    @Test("`diseaseDependentIDs` enthält genau die Liste aus 5.4")
    func diseaseDependentIDs() {
        let findings = PathQuestionCatalog.ordered.filter { $0.station == .findings }.map(\.id)
            .filter { $0 != "findings.labs" && $0 != "findings.ecog" }
        let expected = Set([
            "disease.lungType", "disease.histology", "disease.onset", "disease.course", "disease.hemaResponse",
            "disease.alsAids", "therapies.alsMeds",
        ] + findings)
        #expect(PathQuestionCatalog.diseaseDependentIDs == expected)
        #expect(!PathQuestionCatalog.diseaseDependentIDs.contains("findings.labs"))
        #expect(!PathQuestionCatalog.diseaseDependentIDs.contains("findings.ecog"))
        #expect(!PathQuestionCatalog.diseaseDependentIDs.contains("disease.otherConditions"))
        #expect(PathQuestionCatalog.diseaseDependentIDs.contains("findings.marker.EGFR"))
    }

    @Test("Katalog: eindeutige IDs, jede Frage hat Titel, Begleitsatz und Kurzlabel")
    func catalogShape() async throws {
        let ids = PathQuestionCatalog.ordered.map(\.id)
        #expect(Set(ids).count == ids.count)
        let context = pathContext(try await environment.exampleProfile("P1"))
        for question in PathQuestionCatalog.ordered {
            #expect(!question.shortLabel.isEmpty)
            #expect(!question.title(context).isEmpty)
            #expect(!question.companion(context).isEmpty)
        }
    }
}
