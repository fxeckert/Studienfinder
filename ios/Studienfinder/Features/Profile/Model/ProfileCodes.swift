//  ProfileCodes.swift
//  Studienfinder
//
//  Hilfen für Diagnosecodes, die Antwort „Ja / Nein / Weiß nicht“ und Fragen, die als (verneinte) Diagnose
//  gespeichert werden (Pflicht-Ausschlussfragen, PEG/Tracheostoma bei ALS).

import Foundation
import StudienfinderCore

// MARK: - Codes

/// Codesysteme und Vergleich von ICD-10-GM-Codes (hierarchisch über Präfixe, wie die Engine).
enum ProfileICD {
    static let system = "ICD-10-GM"
    static let orphaSystem = "ORPHA"

    static func normalized(_ code: String) -> String {
        code.trimmingCharacters(in: .whitespaces).uppercased().replacingOccurrences(of: " ", with: "")
    }

    static func code(_ value: String) -> Code {
        Code(system: system, code: value)
    }

    /// ICD-10-GM-Codes einer Diagnose.
    static func codes(of condition: ProfileCondition) -> [String] {
        condition.codes.filter { $0.system == system }.map(\.code)
    }

    /// Trägt die Diagnose einen ICD-10-GM-Code, der mit einem der Präfixe beginnt (C34 trifft C34.1)?
    static func condition(_ condition: ProfileCondition, hasAnyPrefix prefixes: [String]) -> Bool {
        codes(of: condition).contains { code in
            let value = normalized(code)
            return prefixes.contains { value.hasPrefix(normalized($0)) }
        }
    }

    /// C77–C79: Metastasen (sekundäre Neubildungen).
    static func isSecondaryNeoplasm(_ condition: ProfileCondition) -> Bool {
        codes(of: condition).contains { code in
            let category = String(normalized(code).prefix(3))
            return category >= "C77" && category <= "C79"
        }
    }

    static func isRefuted(_ condition: ProfileCondition) -> Bool {
        condition.verification == "refuted"
    }

    static func isPrimary(_ condition: ProfileCondition) -> Bool {
        condition.primary == true
    }

    /// Index der Grunderkrankung (`primary == true`).
    static func primaryIndex(in profile: Profile) -> Int? {
        profile.conditions.firstIndex(where: isPrimary)
    }
}

// MARK: - Ja / Nein / Weiß nicht

/// Antwort auf eine Ja/Nein-Frage. „Weiß nicht“ lässt das Kriterium offen (keine Angabe im Profil).
enum ProfileAnswer: String, CaseIterable, Identifiable, Hashable, Sendable {
    case yes
    case no
    case unknown

    var id: String { rawValue }

    var title: String {
        switch self {
        case .yes: "Ja"
        case .no: "Nein"
        case .unknown: "Weiß nicht"
        }
    }

    init(_ value: Bool?) {
        switch value {
        case true?: self = .yes
        case false?: self = .no
        case nil: self = .unknown
        }
    }

    var boolValue: Bool? {
        switch self {
        case .yes: true
        case .no: false
        case .unknown: nil
        }
    }
}

// MARK: - Fragen, die als Diagnose gespeichert werden

/// Ja/Nein/Weiß-nicht-Frage, deren Antwort als Diagnose im Profil steht:
/// Ja = bestätigte, aktive Diagnose; Nein = verneinte Diagnose (`verification: "refuted"`); Weiß nicht = kein Eintrag.
struct ProfileCodedQuestion: Identifiable, Hashable, Sendable {
    let id: String
    /// Bezeichnung des Profileintrags (eigener, laienverständlicher Text)
    let label: String
    let question: String
    let help: String?
    /// Codes für „Ja“
    let confirmedCodes: [String]
    /// Codes für „Nein“ (breiter, damit die Verneinung alle Kriterien-Varianten trifft)
    let refutedCodes: [String]
    /// Präfixe, an denen ein vorhandener Eintrag erkannt wird
    let recognizedPrefixes: [String]

    func matches(_ condition: ProfileCondition) -> Bool {
        !ProfileICD.isPrimary(condition) && ProfileICD.condition(condition, hasAnyPrefix: recognizedPrefixes)
    }

    func answer(in profile: Profile) -> ProfileAnswer {
        let entries = profile.conditions.filter(matches)
        guard !entries.isEmpty else { return .unknown }
        return entries.contains { !ProfileICD.isRefuted($0) } ? .yes : .no
    }

    /// Schreibt die Antwort ins Profil. Unveränderte Antworten lassen vorhandene Einträge (mit Datum usw.) stehen.
    func apply(_ answer: ProfileAnswer, to profile: inout Profile) {
        guard answer != self.answer(in: profile) else { return }
        profile.conditions.removeAll(where: matches)
        switch answer {
        case .yes:
            profile.conditions.append(ProfileCondition(
                label: label,
                codes: confirmedCodes.map(ProfileICD.code),
                clinicalStatus: "active",
                verification: "confirmed"
            ))
        case .no:
            profile.conditions.append(ProfileCondition(
                label: label,
                codes: refutedCodes.map(ProfileICD.code),
                verification: "refuted"
            ))
        case .unknown:
            break
        }
    }
}

extension ProfileCodedQuestion {
    static let brainMetastases = ProfileCodedQuestion(
        id: "brain_metastases",
        label: "Hirnmetastasen",
        question: "Wurden bei Ihnen Metastasen im Gehirn festgestellt?",
        help: "Auch wenn sie bereits behandelt wurden.",
        confirmedCodes: ["C79.3"],
        refutedCodes: ["C79.3"],
        recognizedPrefixes: ["C79.3"]
    )

    static let hiv = ProfileCodedQuestion(
        id: "hiv",
        label: "HIV-Infektion",
        question: "Haben Sie eine HIV-Infektion?",
        help: nil,
        confirmedCodes: ["B24", "Z21"],
        refutedCodes: ["B24", "Z21"],
        recognizedPrefixes: ["B20", "B21", "B22", "B23", "B24", "Z21"]
    )

    static let hepatitisB = ProfileCodedQuestion(
        id: "hepatitis_b",
        label: "Hepatitis B",
        question: "Haben Sie eine Hepatitis B?",
        help: "Gemeint ist eine bestehende Infektion mit dem Hepatitis-B-Virus. Eine Impfung zählt nicht.",
        confirmedCodes: ["B18.1"],
        refutedCodes: ["B18.1", "B18.0", "B16"],
        recognizedPrefixes: ["B16", "B18.0", "B18.1"]
    )

    static let hepatitisC = ProfileCodedQuestion(
        id: "hepatitis_c",
        label: "Hepatitis C",
        question: "Haben Sie eine Hepatitis C?",
        help: "Gemeint ist eine bestehende Infektion mit dem Hepatitis-C-Virus.",
        confirmedCodes: ["B18.2"],
        refutedCodes: ["B18.2", "B17.1"],
        recognizedPrefixes: ["B17.1", "B18.2"]
    )

    /// Pflicht-Ausschlussfragen (ohne Schwangerschaft/Stillzeit, die im Fortpflanzungsstatus stehen).
    static let exclusions: [ProfileCodedQuestion] = [brainMetastases, hiv, hepatitisB, hepatitisC]

    static let gastrostomy = ProfileCodedQuestion(
        id: "gastrostomy",
        label: "Ernährungssonde (PEG)",
        question: "Haben Sie eine Ernährungssonde durch die Bauchdecke (PEG)?",
        help: nil,
        confirmedCodes: ["Z93.1"],
        refutedCodes: ["Z93.1"],
        recognizedPrefixes: ["Z93.1"]
    )

    static let tracheostomy = ProfileCodedQuestion(
        id: "tracheostomy",
        label: "Tracheostoma",
        question: "Haben Sie ein Tracheostoma (Öffnung der Luftröhre am Hals)?",
        help: nil,
        confirmedCodes: ["Z93.0"],
        refutedCodes: ["Z93.0"],
        recognizedPrefixes: ["Z93.0"]
    )

    static let ventilation = ProfileCodedQuestion(
        id: "ventilation",
        label: "Dauerhafte Beatmung",
        question: "Sind Sie dauerhaft auf ein Beatmungsgerät angewiesen?",
        help: "Zum Beispiel über ein Tracheostoma oder viele Stunden am Tag über eine Maske.",
        confirmedCodes: ["Z99.1"],
        refutedCodes: ["Z99.1"],
        recognizedPrefixes: ["Z99.1"]
    )

    /// Hilfsmittel im ALS-Formular.
    static let alsAids: [ProfileCodedQuestion] = [gastrostomy, tracheostomy, ventilation]

    /// Alle Fragen, deren Einträge nicht in „Weitere Erkrankungen“ erscheinen.
    static let all: [ProfileCodedQuestion] = exclusions + alsAids
}
