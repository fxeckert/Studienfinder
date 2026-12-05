//  ProfileBiomarkerCatalog.swift
//  Studienfinder
//
//  Geführte Biomarker je Erkrankung mit festen Antwortmöglichkeiten, die genau auf die Befundwerte der Engine
//  abbilden (`result` aus `Terminology.biomarkerResults`, Varianten in der Schreibweise der Fixtures).

import Foundation
import StudienfinderCore

/// Antwortmöglichkeit eines geführten Biomarkers.
struct ProfileMarkerChoice: Identifiable, Hashable, Sendable {
    enum Detail: Hashable, Sendable {
        /// keine Zusatzangabe
        case none
        /// optionaler Anteil in % (ER, PR)
        case optionalPercent
        /// Pflichtwert in %, der den Befund bestimmt (PD-L1: < 1 % negativ, 1–49 % positiv, ≥ 50 % hoch)
        case percentDeterminesResult
        /// optionale Freitext-Variante; leer → `variant` der Auswahl
        case variantText
    }

    let id: String
    let title: String
    let result: String
    let variant: String?
    var detail: Detail = .none
}

/// Geführter Biomarker (eine Zeile im Formular).
struct ProfileGuidedMarker: Identifiable, Hashable, Sendable {
    /// gespeicherter Markername, z. B. "EGFR"
    let marker: String
    let title: String
    let help: String?
    let choices: [ProfileMarkerChoice]

    var id: String { marker }

    func choice(id: String?) -> ProfileMarkerChoice? {
        guard let id else { return nil }
        return choices.first { $0.id == id }
    }
}

enum ProfileBiomarkerCatalog {
    // MARK: Lungenkrebs

    static let egfr = ProfileGuidedMarker(
        marker: "EGFR", title: "EGFR", help: "Genveränderung im Tumor (Molekularpathologie).",
        choices: [
            ProfileMarkerChoice(id: "wildtype", title: "Keine Mutation", result: "wildtype", variant: nil),
            ProfileMarkerChoice(id: "ex19del", title: "Mutation: Exon-19-Deletion", result: "mutated", variant: "exon 19 deletion"),
            ProfileMarkerChoice(id: "l858r", title: "Mutation: L858R", result: "mutated", variant: "L858R"),
            ProfileMarkerChoice(id: "ex20ins", title: "Mutation: Exon-20-Insertion", result: "mutated", variant: "exon 20 insertion"),
            ProfileMarkerChoice(id: "other", title: "Andere Mutation", result: "mutated", variant: "other", detail: .variantText),
            ProfileMarkerChoice(id: "mutated", title: "Mutation, Art nicht bekannt", result: "mutated", variant: nil),
        ])

    static let alk = fusionMarker("ALK")
    static let ros1 = fusionMarker("ROS1")

    static let kras = ProfileGuidedMarker(
        marker: "KRAS", title: "KRAS", help: nil,
        choices: [
            ProfileMarkerChoice(id: "wildtype", title: "Keine Mutation", result: "wildtype", variant: nil),
            ProfileMarkerChoice(id: "g12c", title: "Mutation: G12C", result: "mutated", variant: "G12C"),
            ProfileMarkerChoice(id: "other", title: "Andere KRAS-Mutation", result: "mutated", variant: "other", detail: .variantText),
            ProfileMarkerChoice(id: "mutated", title: "Mutation, Art nicht bekannt", result: "mutated", variant: nil),
        ])

    static let pdl1 = ProfileGuidedMarker(
        marker: "PD-L1", title: "PD-L1", help: "Anteil der Tumorzellen mit PD-L1 (TPS) in Prozent.",
        choices: [
            ProfileMarkerChoice(id: "value", title: "Wert in Prozent bekannt", result: "positive", variant: nil, detail: .percentDeterminesResult),
            ProfileMarkerChoice(id: "high", title: "Hoch (mindestens 50 %), Wert nicht bekannt", result: "high", variant: nil),
            ProfileMarkerChoice(id: "positive", title: "Positiv, Wert nicht bekannt", result: "positive", variant: nil),
            ProfileMarkerChoice(id: "negative", title: "Negativ (unter 1 %)", result: "negative", variant: nil),
        ])

    // MARK: Brustkrebs

    static let er = receptorMarker("ER", title: "Östrogenrezeptor (ER)")
    static let pr = receptorMarker("PR", title: "Progesteronrezeptor (PR)")

    static let her2 = ProfileGuidedMarker(
        marker: "HER2", title: "HER2", help: "Steht im Befund als IHC-Wert (0, 1+, 2+, 3+) und ggf. ISH-Ergebnis.",
        choices: [
            ProfileMarkerChoice(id: "ihc0", title: "Negativ (IHC 0)", result: "negative", variant: "IHC 0"),
            ProfileMarkerChoice(id: "low1", title: "HER2-low: IHC 1+", result: "low", variant: "IHC 1+"),
            ProfileMarkerChoice(id: "low2", title: "HER2-low: IHC 2+, ISH negativ", result: "low", variant: "IHC 2+, ISH negative"),
            ProfileMarkerChoice(id: "low", title: "HER2-low, Wert nicht bekannt", result: "low", variant: nil),
            ProfileMarkerChoice(id: "ihc3", title: "Positiv: IHC 3+", result: "overexpressed", variant: "IHC 3+"),
            ProfileMarkerChoice(id: "ish", title: "Positiv: ISH positiv (amplifiziert)", result: "amplified", variant: "ISH positive"),
            ProfileMarkerChoice(id: "positive", title: "Positiv, Art nicht bekannt", result: "positive", variant: nil),
            ProfileMarkerChoice(id: "negative", title: "Negativ, Wert nicht bekannt", result: "negative", variant: nil),
        ])

    static let brca1 = brcaMarker("BRCA1")
    static let brca2 = brcaMarker("BRCA2")
    static let pik3ca = mutationMarker("PIK3CA", help: nil)
    static let esr1 = mutationMarker("ESR1", help: "Oft im Blut bestimmt (Flüssigbiopsie).")

    // MARK: ALS

    static let sod1 = geneMarker("SOD1")
    static let c9orf72 = ProfileGuidedMarker(
        marker: "C9orf72", title: "C9orf72", help: nil,
        choices: [
            ProfileMarkerChoice(id: "negative", title: "Keine Repeat-Expansion", result: "negative", variant: nil),
            ProfileMarkerChoice(id: "positive", title: "Repeat-Expansion nachgewiesen", result: "positive", variant: nil),
        ])
    static let fus = geneMarker("FUS")

    /// Geführte Biomarker je Erkrankung.
    static func guidedMarkers(for kind: ProfileDiseaseKind?) -> [ProfileGuidedMarker] {
        switch kind {
        case .lungCancer?: [egfr, alk, ros1, kras, pdl1]
        case .breastCancer?: [er, pr, her2, brca1, brca2, pik3ca, esr1]
        case .als?: [sod1, c9orf72, fus]
        case .other?, nil: []
        }
    }

    /// PD-L1-Befund aus dem Prozentwert.
    static func pdl1Result(for percent: Double) -> String {
        if percent < 1 { return "negative" }
        if percent < 50 { return "positive" }
        return "high"
    }

    // MARK: Weitere Biomarker (freie Liste)

    /// Vorschläge für die freie Liste.
    static let commonMarkers = [
        "BRAF", "MET", "RET", "NTRK", "ERBB2", "HER2", "MSI", "MMR", "TMB", "PD-L1", "IDH1", "IDH2", "FLT3", "NPM1",
        "BRCA1", "BRCA2", "PIK3CA", "ESR1", "KRAS", "EGFR", "ALK", "ROS1", "SOD1", "C9orf72", "FUS", "TTR",
    ]

    /// Deutsche Namen der Befundwerte.
    static func resultTitle(_ result: String) -> String {
        switch result {
        case "positive": "positiv"
        case "negative": "negativ"
        case "mutated": "Mutation nachgewiesen"
        case "wildtype": "keine Mutation (Wildtyp)"
        case "amplified": "amplifiziert"
        case "fusion_rearrangement": "Fusion oder Umlagerung"
        case "overexpressed": "überexprimiert"
        case "low": "niedrig"
        case "high": "hoch"
        case "deleted": "Deletion"
        case "other": "anderer Befund"
        default: result
        }
    }

    // MARK: Bausteine

    private static func fusionMarker(_ marker: String) -> ProfileGuidedMarker {
        ProfileGuidedMarker(
            marker: marker, title: marker, help: nil,
            choices: [
                ProfileMarkerChoice(id: "negative", title: "Negativ", result: "negative", variant: nil),
                ProfileMarkerChoice(id: "fusion", title: "Positiv (Fusion oder Umlagerung)", result: "fusion_rearrangement", variant: nil),
            ])
    }

    private static func receptorMarker(_ marker: String, title: String) -> ProfileGuidedMarker {
        ProfileGuidedMarker(
            marker: marker, title: title, help: nil,
            choices: [
                ProfileMarkerChoice(id: "positive", title: "Positiv", result: "positive", variant: nil, detail: .optionalPercent),
                ProfileMarkerChoice(id: "negative", title: "Negativ", result: "negative", variant: nil, detail: .optionalPercent),
            ])
    }

    private static func brcaMarker(_ marker: String) -> ProfileGuidedMarker {
        ProfileGuidedMarker(
            marker: marker, title: marker, help: nil,
            choices: [
                ProfileMarkerChoice(id: "wildtype", title: "Keine krankhafte Veränderung", result: "wildtype", variant: nil),
                ProfileMarkerChoice(id: "germline", title: "Veränderung, vererbt (Keimbahn)", result: "mutated", variant: "germline"),
                ProfileMarkerChoice(id: "somatic", title: "Veränderung nur im Tumor (somatisch)", result: "mutated", variant: "somatic"),
                ProfileMarkerChoice(id: "mutated", title: "Veränderung, Art nicht bekannt", result: "mutated", variant: nil),
            ])
    }

    private static func mutationMarker(_ marker: String, help: String?) -> ProfileGuidedMarker {
        ProfileGuidedMarker(
            marker: marker, title: marker, help: help,
            choices: [
                ProfileMarkerChoice(id: "wildtype", title: "Keine Mutation", result: "wildtype", variant: nil),
                ProfileMarkerChoice(id: "mutated", title: "Mutation nachgewiesen", result: "mutated", variant: nil),
            ])
    }

    private static func geneMarker(_ marker: String) -> ProfileGuidedMarker {
        ProfileGuidedMarker(
            marker: marker, title: marker, help: nil,
            choices: [
                ProfileMarkerChoice(id: "wildtype", title: "Keine Veränderung", result: "wildtype", variant: nil),
                ProfileMarkerChoice(id: "mutated", title: "Veränderung nachgewiesen", result: "mutated", variant: nil),
            ])
    }
}
