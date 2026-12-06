//  ProfileSection.swift
//  Studienfinder
//
//  Abschnitte des Gesundheitsprofils und Zuordnung der fehlenden Angaben der Engine zu diesen Abschnitten.

import Foundation
import StudienfinderCore

/// Abschnitte des Gesundheitsprofils (Profilübersicht und Sprungziel für „Angabe ergänzen“).
///
/// Öffnen eines Abschnitts von außen: `ProfileSectionEditor(model:section:)` in den bestehenden
/// `NavigationStack` schieben (der Editor legt keinen eigenen Stapel an). Fehlende Angaben aus den Ergebnissen
/// öffnet `PathNavigator` (Einzelfrage oder Editor des Abschnitts).
public enum ProfileSection: String, CaseIterable, Identifiable, Hashable, Sendable {
    /// Geburtsdatum, Geschlecht
    case basics
    /// Wohnort aus der Ortsliste des Katalogs (keine Standortberechtigung)
    case home
    /// Grunderkrankung: geführte Formulare Lungenkrebs, Brustkrebs, ALS oder Auswahl aus der Diagnosenliste
    case diagnosis
    /// Biomarker (EGFR, ALK, …, ER/PR/HER2, BRCA, …) und weitere Befunde
    case biomarkers
    /// Pflicht-Ausschlussfragen: Hirnmetastasen, HIV, Hepatitis B/C, Schwangerschaft/Stillzeit
    case exclusions
    /// Weitere Erkrankungen (Diagnosen-Checkliste)
    case otherConditions
    /// Bisherige und laufende Therapien
    case therapies
    /// Laborwerte und Messwerte
    case labs
    /// Leistungsstatus (ECOG)
    case performance
    /// Gebärfähigkeit, Wechseljahre
    case reproductive
    /// „Meine Diagnosen und Therapien sind vollständig“
    case completeness

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .basics: "Basisdaten"
        case .home: "Wohnort"
        case .diagnosis: "Erkrankung"
        case .biomarkers: "Biomarker"
        case .exclusions: "Pflichtfragen"
        case .otherConditions: "Weitere Erkrankungen"
        case .therapies: "Therapien"
        case .labs: "Laborwerte"
        case .performance: "Leistungsstatus"
        case .reproductive: "Schwangerschaft und Wechseljahre"
        case .completeness: "Vollständigkeit"
        }
    }

    /// Symbol der Station von „Mein Weg“ für die fünf Bereiche, die dort eine Station haben (Über Sie, Wohnort,
    /// Erkrankung, Befunde, Therapien); die übrigen Abschnitte behalten ihr SF Symbol (`systemImage`).
    var stationGlyph: StationIcon.Glyph? {
        switch self {
        case .basics: .person
        case .home: .home
        case .diagnosis: .clipboard
        case .biomarkers: .findings
        case .therapies: .therapies
        case .exclusions, .otherConditions, .labs, .performance, .reproductive, .completeness: nil
        }
    }

    /// SF Symbol (rein dekorativ; der Titel steht immer daneben). Für die Stationsbereiche zeigt „Alle Angaben“
    /// stattdessen `stationGlyph`.
    public var systemImage: String {
        switch self {
        case .basics: "person.text.rectangle"
        case .home: "mappin.and.ellipse"
        case .diagnosis: "stethoscope"
        case .biomarkers: "testtube.2"
        case .exclusions: "exclamationmark.shield"
        case .otherConditions: "list.bullet.clipboard"
        case .therapies: "pills"
        case .labs: "drop"
        case .performance: "figure.walk"
        case .reproductive: "heart.circle"
        case .completeness: "checkmark.seal"
        }
    }
}

// MARK: - Fehlende Angaben der Engine → Abschnitt

extension ProfileSection {
    /// Ordnet eine fehlende Angabe der Engine (`CriterionResult.missing` bzw. `CondResult.missing`, deutsche Texte
    /// aus `backend/studienfinder/matching/engine.py`) dem Profilabschnitt zu, in dem sie ergänzt wird.
    ///
    /// | Text der Engine | Abschnitt |
    /// |---|---|
    /// | „Geburtsdatum“, „Geschlecht“ | `.basics` |
    /// | „Vortherapien“, „Therapiebeginn“ | `.therapies` |
    /// | „Gewebeart (Histologie)“, „Grunderkrankung“, „Stadium (UICC_AJCC)“ u. a. Systeme | `.diagnosis` |
    /// | „Details zu {Profileintrag}“: Grunderkrankung, Metastasen, ALS-Hilfsmittel | `.diagnosis` |
    /// | „Details zu {Profileintrag}“: alle anderen Einträge | `.otherConditions` |
    /// | Krankheitsstatus („metastasiert“, „lokal fortgeschritten“, „Rezidiv“, „messbare Erkrankung (RECIST)“ …) | `.diagnosis` |
    /// | „Biomarker EGFR“, „Biomarker PD-L1 (Detailbefund)“, „Variante EGFR“, „Messwert …“, „Hormonrezeptorstatus (ER/PR)“ | `.biomarkers` |
    /// | „schwanger“, „stillend“ | `.exclusions` |
    /// | „gebärfähig“, „postmenopausal“ | `.reproductive` |
    /// | Laborwerte: „Hämoglobin (< 9 g/dL)“, „Thrombozyten (aktueller Wert)“, „Normbereich …“, „… in mg/dL“ | `.labs` |
    /// | Skalen mit „ECOG“ oder „Karnofsky“ (auch „Karnofsky-Index“) | `.performance` |
    /// | Skalen mit „ALSFRS“, „TRICALS“/„ENCALS“ | `.diagnosis` (ALS-Formular) |
    /// | Diagnose-Bezeichnungen aus den Kriterien (meist Englisch): Hirn-/ZNS-Metastasen, HIV, Hepatitis B/C, Schwangerschaft | `.exclusions` |
    /// | Tracheostoma, Gastrostoma/PEG, Beatmung | `.diagnosis` (ALS-Formular) |
    /// | andere Metastasen, Lungenkrebs/NSCLC, Brustkrebs, ALS | `.diagnosis` |
    /// | alle übrigen Diagnose-Bezeichnungen (z. B. „Interstitial lung disease“, „Other malignancy …“) | `.otherConditions` |
    ///
    /// Es gibt immer ein Ziel: Unbekannte Texte stammen fast immer aus Diagnose-Bedingungen und landen bei
    /// „Weitere Erkrankungen“.
    public static func forMissingLabel(_ label: String) -> ProfileSection {
        forMissingLabel(label, profile: nil)
    }

    /// Wie `forMissingLabel(_:)`. Mit Profil wird „Details zu {Bezeichnung}“ über den gemeinten Profileintrag
    /// zugeordnet (die Engine setzt dort die Bezeichnung des Eintrags ein); ohne Profil über Stichwörter.
    static func forMissingLabel(_ label: String, profile: Profile?) -> ProfileSection {
        let text = label.trimmingCharacters(in: .whitespacesAndNewlines)
        let lower = text.lowercased()

        let detailsPrefix = "Details zu "
        if text.hasPrefix(detailsPrefix) {
            return detailsSection(for: String(text.dropFirst(detailsPrefix.count)), profile: profile)
        }

        switch text {
        case "Geburtsdatum", "Geschlecht": return .basics
        case "Vortherapien", "Therapiebeginn": return .therapies
        case "Gewebeart (Histologie)", "Grunderkrankung": return .diagnosis
        case "Hormonrezeptorstatus (ER/PR)": return .biomarkers
        default: break
        }

        if let status = Terminology.reproductiveStatusDE.first(where: { $0.value == text })?.key {
            return status == "pregnant" || status == "breastfeeding" ? .exclusions : .reproductive
        }
        if Terminology.diseaseStatusDE.values.contains(text) || text.hasPrefix("Stadium (") {
            return .diagnosis
        }
        if text.hasPrefix("Biomarker ") || text.hasPrefix("Variante ") || text.hasPrefix("Messwert ") {
            return .biomarkers
        }
        if lower.contains("ecog") || lower.contains("karnofsky") {
            return .performance
        }
        if lower.contains("alsfrs") {
            return .diagnosis
        }
        if isLabLabel(text) {
            return .labs
        }
        if containsAny(lower, exclusionKeywords) {
            return .exclusions
        }
        if containsAny(lower, alsAidKeywords) {
            return .diagnosis
        }
        if containsAny(lower, otherMalignancyKeywords) {
            return .otherConditions
        }
        if containsAny(lower, metastasisKeywords) || containsAny(lower, primaryDiseaseKeywords) {
            return .diagnosis
        }
        return .otherConditions
    }

    /// Abschnitt des Profileintrags, zu dem die Engine Details braucht.
    private static func detailsSection(for entryLabel: String, profile: Profile?) -> ProfileSection {
        if let condition = profile?.conditions.first(where: { $0.label == entryLabel }) {
            if ProfileICD.isPrimary(condition) || ProfileICD.isSecondaryNeoplasm(condition)
                || ProfileCodedQuestion.alsAids.contains(where: { $0.matches(condition) }) {
                return .diagnosis
            }
            if ProfileCodedQuestion.exclusions.contains(where: { $0.matches(condition) }) {
                return .exclusions
            }
            return .otherConditions
        }
        return forMissingLabel(entryLabel, profile: nil) == .diagnosis ? .diagnosis : .otherConditions
    }

    /// Laborwert-Texte der Engine: „{Analyt}“, „{Analyt} (…)“, „{Analyt} in {Einheit}“, „Normbereich {Analyt}“.
    private static func isLabLabel(_ text: String) -> Bool {
        if text.hasPrefix("Normbereich ") { return true }
        return Terminology.analyteList.contains { analyte in
            let name = analyte.labelDE
            return text == name || text.hasPrefix(name + " (") || text.hasPrefix(name + " in ")
        }
    }

    private static func containsAny(_ text: String, _ keywords: [String]) -> Bool {
        keywords.contains { text.contains($0) }
    }

    private static let exclusionKeywords = [
        "brain metasta", "cns metasta", "(brain) metasta", "central nervous system metasta", "hirnmetasta",
        "leptomening", "carcinomatous meningitis", "hiv", "hepatitis b", "hepatitis c", "hbv infection",
        "hcv infection", "pregnan", "breastfeed", "breast-feed", "lactat", "schwanger", "stillzeit",
    ]
    private static let alsAidKeywords = [
        "tracheost", "gastrost", "peg tube", "feeding tube", "assisted ventilation", "mechanical ventilation",
        "invasive ventilation", "ventilator", "beatmung",
    ]
    private static let otherMalignancyKeywords = [
        "other malignan", "second malignan", "malignancy other", "malignancy (", "malignant neoplasm (any)",
        "active malignancy", "prior malignancy", "previous malignancy", "additional malignancy",
    ]
    private static let metastasisKeywords = ["metasta", "secondary malignant", "carcinomatosis"]
    private static let primaryDiseaseKeywords = [
        "lung cancer", "nsclc", "non-small cell", "non-small-cell", "small cell lung", "lungenkrebs",
        "lungenkarzinom", "bronchialkarzinom", "karzinom der lunge", "breast cancer", "breast carcinoma",
        "mammakarzinom", "brustkrebs", "amyotrophic", "lateralsklerose", "motor neuron", "motoneuron", "tricals",
        "encals",
    ]
}
