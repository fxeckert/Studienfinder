//  PathQuestionMapTests.swift
//  StudienfinderTests
//
//  Fehlende Angaben der Engine → Frage (Bauplan 5.8, 12.1): Goldtabelle aller `missing`-Texte, die die Engine für
//  die fiktiven Beispiele P1–P3 über die 25 Snapshot-Studien liefert, plus „Details zu …“ → nil und Einzelfälle.

import Foundation
import Testing
import StudienfinderCore
import ProfileStore
@testable import Studienfinder

@MainActor
@Suite("Mein Weg: Fehlende Angaben → Frage")
final class PathQuestionMapTests {
    private let environment = PathTestEnvironment("PathQuestionMapTests")

    deinit {
        environment.cleanUp()
    }

    /// Erwartete Frage je Engine-Text (nil = Detail-Editor als Rückfall). Geprüft gegen Tabelle 5.8: Laborwerte →
    /// `findings.labs`; NYHA/PND/ACR/Shaffer → weitere Erkrankungen; Marker nur, wenn für die Erkrankung geführt;
    /// Status ohne passende Frage (fortgeschritten, refraktär bei soliden Tumoren und ALS) → nil; Stadium und ECOG
    /// bei ALS → nil; TRICALS/ALSFRS nur bei ALS.
    static let gold: [String: [String: String?]] = [
        "P1-nsclc-egfr": [
            "ACR revised functional class for RA (Hochberg 1992), class IV": "disease.otherConditions",
            "ALSFRS-R progression rate since onset (points per month) = (48 - screening ALSFRS-R) / months since first paresis": nil,
            "Alkalische Phosphatase (> 2.5 xULN)": "findings.labs",
            "BMI (≤ 35 kg/m2)": "findings.labs",
            "BMI (≥ 17 kg/m2)": "findings.labs",
            "BMI (≥ 30 kg/m2)": "findings.labs",
            "BMI (≥ 40 kg/m2)": "findings.labs",
            "Biomarker Anti-EPO antibody": nil,
            "Biomarker BRAF": nil,
            "Biomarker BRCA1": nil,
            "Biomarker BRCA2": nil,
            "Biomarker C9ORF72": nil,
            "Biomarker CFTR": nil,
            "Biomarker ER": nil,
            "Biomarker ERBB2": nil,
            "Biomarker FLT3": nil,
            "Biomarker FUS": nil,
            "Biomarker HBsAg": nil,
            "Biomarker HER2": nil,
            "Biomarker MET": nil,
            "Biomarker NTRK": nil,
            "Biomarker NTRK1": nil,
            "Biomarker NTRK2": nil,
            "Biomarker NTRK3": nil,
            "Biomarker PD-L1 (Detailbefund)": "findings.marker.PD-L1",
            "Biomarker PR": nil,
            "Biomarker RET": nil,
            "Biomarker SOD1": nil,
            "Biomarker del(5q)": nil,
            "Blutdruck diastolisch (> 90 mm[Hg])": "findings.labs",
            "Blutdruck diastolisch (≥ 100 mm[Hg])": "findings.labs",
            "Blutdruck systolisch (> 140 mm[Hg])": "findings.labs",
            "Blutdruck systolisch (≥ 160 mm[Hg])": "findings.labs",
            "Congestive heart failure NYHA class III or IV": "disease.otherConditions",
            "FEV1 (% Soll) (40–90 %)": "findings.labs",
            "Heart failure NYHA class II or greater": "disease.otherConditions",
            "Heart failure NYHA class II or higher": "disease.otherConditions",
            "Hormonrezeptorstatus (ER/PR)": nil,
            "Kreatinin-Clearance (< 50 mL/min)": "findings.labs",
            "Körpergewicht (≥ 45 kg)": "findings.labs",
            "Linksventrikuläre Ejektionsfraktion (< 1 xLLN)": "findings.labs",
            "Linksventrikuläre Ejektionsfraktion (< 35 %)": "findings.labs",
            "Linksventrikuläre Ejektionsfraktion (< 50 %)": "findings.labs",
            "Linksventrikuläre Ejektionsfraktion (≥ 50 %)": "findings.labs",
            "NT-proBNP (< 10000 pg/mL)": "findings.labs",
            "NT-proBNP (≥ 600 pg/mL)": "findings.labs",
            "NYHA class III or IV": "disease.otherConditions",
            "NYHA class IV": "disease.otherConditions",
            "Polyneuropathy Disability (PND) score IV": "disease.otherConditions",
            "QTc-Zeit (> 450 ms)": "findings.labs",
            "QTc-Zeit (> 470 ms)": "findings.labs",
            "QTc-Zeit (> 480 ms)": "findings.labs",
            "QTc-Zeit (> 500 ms)": "findings.labs",
            "QTc-Zeit (≤ 470 ms)": "findings.labs",
            "Shaffer gonioscopic angle grade (all four quadrants)": "disease.otherConditions",
            "Stadium (FIGO)": "findings.stage",
            "Stadium (OTHER)": "findings.stage",
            "TRICALS Risk Profile score (ENCALS model)": nil,
            "Vitalkapazität (% Soll, FVC/SVC) (≥ 50 %)": "findings.labs",
            "Vitalkapazität (% Soll, FVC/SVC) (≥ 60 %)": "findings.labs",
            "refraktär": nil,
        ],
        "P2-mamma-hr-pos": [
            "ACR revised functional class for RA (Hochberg 1992), class IV": "disease.otherConditions",
            "ALSFRS-R progression rate since onset (points per month) = (48 - screening ALSFRS-R) / months since first paresis": nil,
            "Albumin (< 3 g/dL)": "findings.labs",
            "Alkalische Phosphatase (> 2.5 xULN)": "findings.labs",
            "BMI (≤ 35 kg/m2)": "findings.labs",
            "BMI (≥ 17 kg/m2)": "findings.labs",
            "BMI (≥ 30 kg/m2)": "findings.labs",
            "BMI (≥ 40 kg/m2)": "findings.labs",
            "Biomarker ALK": nil,
            "Biomarker Anti-EPO antibody": nil,
            "Biomarker BRAF": nil,
            "Biomarker C9ORF72": nil,
            "Biomarker CFTR": nil,
            "Biomarker EGFR": nil,
            "Biomarker ER (Detailbefund)": "findings.marker.ER",
            "Biomarker ERBB2": nil,
            "Biomarker FLT3": nil,
            "Biomarker FUS": nil,
            "Biomarker HBsAg": nil,
            "Biomarker KRAS": nil,
            "Biomarker MET": nil,
            "Biomarker NTRK": nil,
            "Biomarker NTRK1": nil,
            "Biomarker NTRK2": nil,
            "Biomarker NTRK3": nil,
            "Biomarker PD-L1": nil,
            "Biomarker PR (Detailbefund)": "findings.marker.PR",
            "Biomarker RET": nil,
            "Biomarker ROS1": nil,
            "Biomarker SOD1": nil,
            "Biomarker del(5q)": nil,
            "Blutdruck diastolisch (> 90 mm[Hg])": "findings.labs",
            "Blutdruck diastolisch (≥ 100 mm[Hg])": "findings.labs",
            "Blutdruck systolisch (> 140 mm[Hg])": "findings.labs",
            "Blutdruck systolisch (≥ 160 mm[Hg])": "findings.labs",
            "Congestive heart failure NYHA class III or IV": "disease.otherConditions",
            "FEV1 (% Soll) (40–90 %)": "findings.labs",
            "Heart failure NYHA class II or greater": "disease.otherConditions",
            "Heart failure NYHA class II or higher": "disease.otherConditions",
            "Kreatinin-Clearance (< 50 mL/min)": "findings.labs",
            "Körpergewicht (> 40 kg)": "findings.labs",
            "Körpergewicht (≥ 45 kg)": "findings.labs",
            "NT-proBNP (< 10000 pg/mL)": "findings.labs",
            "NT-proBNP (≥ 600 pg/mL)": "findings.labs",
            "NYHA class III or IV": "disease.otherConditions",
            "NYHA class IV": "disease.otherConditions",
            "Normbereich Linksventrikuläre Ejektionsfraktion": "findings.labs",
            "Polyneuropathy Disability (PND) score IV": "disease.otherConditions",
            "QTc-Zeit (> 450 ms)": "findings.labs",
            "QTc-Zeit (> 470 ms)": "findings.labs",
            "QTc-Zeit (> 480 ms)": "findings.labs",
            "QTc-Zeit (> 500 ms)": "findings.labs",
            "QTc-Zeit (≤ 470 ms)": "findings.labs",
            "Shaffer gonioscopic angle grade (all four quadrants)": "disease.otherConditions",
            "Stadium (FIGO)": "findings.stage",
            "Stadium (OTHER)": "findings.stage",
            "TRICALS Risk Profile score (ENCALS model)": nil,
            "Vitalkapazität (% Soll, FVC/SVC) (≥ 50 %)": "findings.labs",
            "Vitalkapazität (% Soll, FVC/SVC) (≥ 60 %)": "findings.labs",
            "eGFR (< 30 mL/min/{1.73_m2})": "findings.labs",
            "refraktär": nil,
        ],
        "P3-als": [
            "ACR revised functional class for RA (Hochberg 1992), class IV": "disease.otherConditions",
            "ALSFRS-R progression rate since onset (points per month) = (48 - screening ALSFRS-R) / months since first paresis": "findings.alsfrs",
            "ALT (GPT) (> 3 xULN)": "findings.labs",
            "ALT (GPT) (≥ 3 xULN)": "findings.labs",
            "AST (GOT) (> 3 xULN)": "findings.labs",
            "AST (GOT) (≥ 3 xULN)": "findings.labs",
            "Albumin (< 3 g/dL)": "findings.labs",
            "Alkalische Phosphatase (> 2.5 xULN)": "findings.labs",
            "Bilirubin gesamt (> 1.5 xULN)": "findings.labs",
            "Bilirubin gesamt (≥ 2 xULN)": "findings.labs",
            "Biomarker ALK": nil,
            "Biomarker Anti-EPO antibody": nil,
            "Biomarker BRAF": nil,
            "Biomarker BRCA1": nil,
            "Biomarker BRCA2": nil,
            "Biomarker CFTR": nil,
            "Biomarker EGFR": nil,
            "Biomarker ER": nil,
            "Biomarker ERBB2": nil,
            "Biomarker FLT3": nil,
            "Biomarker HBsAg": nil,
            "Biomarker HER2": nil,
            "Biomarker KRAS": nil,
            "Biomarker MET": nil,
            "Biomarker NTRK": nil,
            "Biomarker NTRK1": nil,
            "Biomarker NTRK2": nil,
            "Biomarker NTRK3": nil,
            "Biomarker PD-L1": nil,
            "Biomarker PR": nil,
            "Biomarker RET": nil,
            "Biomarker ROS1": nil,
            "Biomarker del(5q)": nil,
            "Congestive heart failure NYHA class III or IV": "disease.otherConditions",
            "ECOG performance status": nil,
            "ECOG performance status 0-1": nil,
            "ECOG performance status 0-2": nil,
            "FEV1 (% Soll) (40–90 %)": "findings.labs",
            "Gewebeart (Histologie)": nil,
            "Heart failure NYHA class II or greater": "disease.otherConditions",
            "Heart failure NYHA class II or higher": "disease.otherConditions",
            "Hormonrezeptorstatus (ER/PR)": nil,
            "Hämoglobin (< 11 g/dL)": "findings.labs",
            "Hämoglobin (< 9 g/dL)": "findings.labs",
            "Karnofsky performance status >= 70%": nil,
            "Kreatinin-Clearance (< 50 mL/min)": "findings.labs",
            "Körpergewicht (> 40 kg)": "findings.labs",
            "Körpergewicht (≥ 45 kg)": "findings.labs",
            "Linksventrikuläre Ejektionsfraktion (< 1 xLLN)": "findings.labs",
            "Linksventrikuläre Ejektionsfraktion (< 35 %)": "findings.labs",
            "Linksventrikuläre Ejektionsfraktion (< 50 %)": "findings.labs",
            "Linksventrikuläre Ejektionsfraktion (≥ 50 %)": "findings.labs",
            "NT-proBNP (< 10000 pg/mL)": "findings.labs",
            "NT-proBNP (≥ 600 pg/mL)": "findings.labs",
            "NYHA class III or IV": "disease.otherConditions",
            "NYHA class IV": "disease.otherConditions",
            "Neutrophile (absolut) (< 0.5 10*9/L)": "findings.labs",
            "Neutrophile (absolut) (< 1.5 10*9/L)": "findings.labs",
            "Polyneuropathy Disability (PND) score IV": "disease.otherConditions",
            "QTc-Zeit (> 450 ms)": "findings.labs",
            "QTc-Zeit (> 470 ms)": "findings.labs",
            "QTc-Zeit (> 480 ms)": "findings.labs",
            "QTc-Zeit (> 500 ms)": "findings.labs",
            "QTc-Zeit (≤ 470 ms)": "findings.labs",
            "Rezidiv": nil,
            "Shaffer gonioscopic angle grade (all four quadrants)": "disease.otherConditions",
            "Stadium (FIGO)": nil,
            "Stadium (OTHER)": nil,
            "Stadium (UICC_AJCC)": nil,
            "TRICALS Risk Profile score (ENCALS model)": "findings.alsfrs",
            "eGFR (< 30 mL/min/{1.73_m2})": "findings.labs",
            "fortgeschritten": nil,
            "messbare Erkrankung (RECIST)": nil,
            "metastasiert": nil,
            "neu diagnostiziert": nil,
            "refraktär": nil,
        ],
    ]

    @Test("Goldtabelle: alle fehlenden Angaben von P1–P3 über die 25 Studien")
    func goldTable() async throws {
        let source = try await environment.startedModel()
        for example in source.examples {
            let model = try await environment.startedModel()
            await model.completeOnboarding(example: example)
            #expect(model.matches.count == 25, "\(example.id): \(model.matches.count) Studien")
            let profile = try #require(model.profile)
            let labels = Set(model.matches.flatMap { $0.results.flatMap(\.missing) })
            let expected = try #require(Self.gold[example.id], "Goldtabelle für \(example.id) fehlt")
            let expectedLabels = Set(expected.keys)
            #expect(labels == expectedLabels,
                    "\(example.id): neu \(labels.subtracting(expectedLabels).sorted()), weg \(expectedLabels.subtracting(labels).sorted())")
            for label in labels.sorted() {
                let actual = PathQuestionMap.questionID(forMissingLabel: label, profile: profile)
                let wanted = expected[label] ?? nil
                #expect(actual == wanted, "\(example.id) „\(label)“: \(actual ?? "nil") statt \(wanted ?? "nil")")
                if let actual {
                    #expect(PathQuestionCatalog.canAsk(actual, pathContext(profile)), "\(actual) nicht anwendbar")
                }
            }
        }
    }

    @Test("„Details zu …“ → nil, auch wenn der Rest eine Frage hätte")
    func detailsPrefix() async throws {
        let p1 = try await environment.exampleProfile("P1")
        #expect(PathQuestionMap.questionID(forMissingLabel: "Details zu Hirnmetastasen", profile: p1) == nil)
        #expect(PathQuestionMap.questionID(forMissingLabel: "Details zu Bluthochdruck", profile: p1) == nil)
        #expect(PathQuestionMap.questionID(forMissingLabel: "Details zu Grunderkrankung", profile: p1) == nil)
        #expect(PathQuestionMap.questionID(forMissingLabel: "", profile: p1) == nil)
    }

    @Test("Einzelfälle aus Tabelle 5.8")
    func singleRows() async throws {
        let p1 = try await environment.exampleProfile("P1")
        let p2 = try await environment.exampleProfile("P2")
        let p3 = try await environment.exampleProfile("P3")
        let empty = Profile(id: "test")
        func id(_ label: String, _ profile: Profile) -> String? {
            PathQuestionMap.questionID(forMissingLabel: label, profile: profile)
        }
        #expect(id("Geburtsdatum", empty) == "about.birth")
        #expect(id("Geschlecht", empty) == "about.sex")
        #expect(id("Grunderkrankung", empty) == "disease.primary")
        #expect(id("Geburtsdatum", p3) == "about.birth")
        #expect(id("Gewebeart (Histologie)", p1) == "disease.histology")
        #expect(id("Gewebeart (Histologie)", p3) == nil, "ALS: keine Gewebeart")
        #expect(id("Stadium (UICC_AJCC)", p1) == "findings.stage")
        #expect(id("Hormonrezeptorstatus (ER/PR)", p2) == "findings.marker.ER")
        #expect(id("Biomarker EGFR", p1) == "findings.marker.EGFR")
        #expect(id("Biomarker EGFR", p2) == nil, "EGFR wird bei Brustkrebs nicht geführt")
        #expect(id("Biomarker SOD1", p3) == "findings.marker.SOD1")
        #expect(id("ECOG performance status 0-1", p1) == "findings.ecog")
        #expect(id("Karnofsky performance status >= 70%", p1) == "findings.ecog")
        #expect(id("ECOG performance status 0-1", p3) == nil, "ALS: keine ECOG-Frage")
        #expect(id("TRICALS Risk Profile score (ENCALS model)", p3) == "findings.alsfrs")
        #expect(id("Kreatinin-Clearance (< 50 mL/min)", p1) == "findings.labs")
        #expect(id("Kreatinin-Clearance (< 50 mL/min)", empty) == nil, "Ohne Erkrankung keine Befunde: Detail-Editor")
    }
}
