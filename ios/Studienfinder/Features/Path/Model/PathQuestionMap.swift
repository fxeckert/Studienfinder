//  PathQuestionMap.swift
//  Studienfinder
//
//  Fehlende Angabe der Engine (`CriterionResult.missing`) → Frage-ID des Wegs (Bauplan 5.8). Signatur eingefroren
//  (13.4). Grundlage ist `ProfileSection.forMissingLabel`; danach wird innerhalb des Abschnitts verfeinert.
//  nil heißt: keine passende Frage für dieses Profil – `PathQuestionSheet` öffnet dann den Detail-Editor des
//  Abschnitts (Rückfall).
//
//  Zuerst gilt: „Details zu …“ (Status oder Zeitraum eines Profileintrags unklar) → nil, weil keine Frage Status
//  und Datum eines Eintrags bearbeiten kann.
//
//  Behandlungen: „Vortherapien“ → `therapies.treated`, bei schon gespeicherten Behandlungen (ohne reine regelmäßige
//  Medikamente) `therapies.list`; „Therapiebeginn“ → `therapies.list` (Daten über „Bearbeiten“ ergänzen).
//  Ein „Nein“ bzw. „Keine weiteren Erkrankungen“ schreibt keine Vollständigkeit; deshalb hängt
//  `followUpQuestionIDs` die Vollständigkeitsfrage an, solange sie nicht bestätigt ist (R5, 14.1).

import Foundation
import StudienfinderCore
import ProfileStore

enum PathQuestionMap {
    static func questionID(forMissingLabel label: String, profile: Profile) -> String? {
        let text = label.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !text.hasPrefix("Details zu ") else { return nil }
        let context = PathContext(profile: profile, flow: QuestionFlowState(), placeName: nil)
        guard let id = candidate(for: text, context: context) else { return nil }
        return PathQuestionCatalog.canAsk(id, context) ? id : nil
    }

    /// Fragen, die im Einzelfrage-Modus nach der Frage zu einer fehlenden Angabe folgen: die Vollständigkeitsfrage
    /// der Behandlungen bzw. der Erkrankungen, solange sie nicht mit „Ja, vollständig“ beantwortet ist. Nur so kann
    /// ein „Nein“ das Kriterium klären (Vollständigkeitsannahme der Engine).
    static func followUpQuestionIDs(after questionID: String, profile: Profile) -> [String] {
        switch questionID {
        case "therapies.treated", "therapies.list":
            return profile.completeness?.therapies == true ? [] : ["therapies.complete"]
        case "disease.otherConditions":
            return profile.completeness?.conditions == true ? [] : ["disease.conditionsComplete"]
        default:
            return []
        }
    }

    /// Frage zum Text, noch ohne Prüfung der Anwendbarkeit.
    private static func candidate(for text: String, context: PathContext) -> String? {
        let lower = text.lowercased()
        switch ProfileSection.forMissingLabel(text, profile: context.profile) {
        case .basics:
            switch text {
            case "Geburtsdatum": return "about.birth"
            case "Geschlecht": return "about.sex"
            default: return nil
            }
        case .exclusions:
            if containsAny(lower, pregnancyKeywords) { return "about.pregnancy" }
            if containsAny(lower, brainKeywords) { return "findings.brain" }
            if containsAny(lower, infectionKeywords) { return "disease.infections" }
            return nil
        case .reproductive:
            return "about.childbearing"
        case .diagnosis:
            return diagnosisQuestion(text, lower: lower, context: context)
        case .biomarkers:
            return markerQuestion(text, context: context)
        case .labs:
            return "findings.labs"
        case .performance:
            return "findings.ecog"  // ECOG und Karnofsky (5.8); Anwendbarkeit prüft canAsk
        case .therapies:
            if text == "Therapiebeginn" { return "therapies.list" }
            return PathQuestionCatalog.treatmentLines(context.profile).isEmpty ? "therapies.treated" : "therapies.list"
        case .otherConditions:
            return "disease.otherConditions"
        case .home, .completeness:
            return nil
        }
    }

    private static func diagnosisQuestion(_ text: String, lower: String, context: PathContext) -> String? {
        if text == "Grunderkrankung" { return "disease.primary" }
        if text == "Gewebeart (Histologie)" { return "disease.histology" }
        if text.hasPrefix("Stadium (") { return "findings.stage" }
        if let key = Terminology.diseaseStatusDE.first(where: { $0.value == text })?.key {
            switch key {
            case "metastatic": return "findings.metastatic"
            case "locally_advanced": return "findings.locallyAdvanced"
            case "unresectable": return "findings.unresectable"
            case "measurable_disease": return "findings.measurable"
            case "progressive": return "findings.progressive"
            case "newly_diagnosed", "recurrent_or_relapsed": return "disease.course"
            case "refractory", "in_remission": return "disease.hemaResponse"
            // advanced, evaluable_disease, symptomatic: verwaltet das UI nicht (Detail-Editor, Follow-up 14.3)
            default: return nil
            }
        }
        if lower.contains("alsfrs") || lower.contains("tricals") || lower.contains("encals") { return "findings.alsfrs" }
        if containsAny(lower, alsAidKeywords) { return "disease.alsAids" }
        if containsAny(lower, metastasisKeywords) {
            return context.status(ProfileStatusQuestion.metastatic.key) == true ? "findings.sites" : "findings.metastatic"
        }
        return "disease.primary"
    }

    /// „Biomarker X“, „Variante X“, „Messwert X“ (auch mit Zusatz in Klammern) → `findings.marker.X`, wenn X für die
    /// Erkrankung geführt ist; „Hormonrezeptorstatus (ER/PR)“ → `findings.marker.ER`.
    private static func markerQuestion(_ text: String, context: PathContext) -> String? {
        if text == "Hormonrezeptorstatus (ER/PR)" { return PathQuestionCatalog.markerQuestionID("ER") }
        guard let prefix = ["Biomarker ", "Variante ", "Messwert "].first(where: text.hasPrefix) else { return nil }
        var name = String(text.dropFirst(prefix.count))
        if let bracket = name.range(of: " (") { name = String(name[..<bracket.lowerBound]) }
        let key = Terminology.normalizeMarker(name)
        guard let marker = context.guidedMarkers.first(where: { Terminology.normalizeMarker($0.marker) == key }) else {
            return nil
        }
        return PathQuestionCatalog.markerQuestionID(marker.marker)
    }

    private static func containsAny(_ text: String, _ keywords: [String]) -> Bool {
        keywords.contains { text.contains($0) }
    }

    private static let pregnancyKeywords = [
        "schwanger", "stillend", "stillzeit", "pregnan", "breastfeed", "breast-feed", "lactat",
    ]
    private static let brainKeywords = [
        "brain", "cns", "central nervous system", "hirnmetasta", "leptomening", "carcinomatous meningitis",
    ]
    private static let infectionKeywords = ["hiv", "hepatitis", "hbv", "hcv"]
    private static let alsAidKeywords = [
        "tracheost", "gastrost", "peg tube", "feeding tube", "ventilation", "ventilator", "beatmung",
    ]
    private static let metastasisKeywords = ["metasta", "secondary malignant", "carcinomatosis"]
}

extension PathQuestionCatalog {
    /// Darf die Frage für dieses Profil gestellt werden? Anwendbar – oder ein geführter Marker der Erkrankung, auch
    /// wenn die Weiche „Biomarker-Test“ noch offen ist (Einzelfrage aus einer Studie, 5.8).
    static func canAsk(_ id: String, _ context: PathContext) -> Bool {
        guard let question = question(id) else { return false }
        if question.isApplicable(context) { return true }
        return context.guidedMarkers.contains { markerQuestionID($0.marker) == id }
    }
}
