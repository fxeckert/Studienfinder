import Foundation
import StudienfinderCore

/// Organ-Bereich einer Studie für das (dekorative) Piktogramm auf Karte und Studienkopf.
///
/// Das Bild ist für VoiceOver ausgeblendet; die Erkrankung steht im Titel. Die Zuordnung ist deterministisch und nutzt
/// dieselbe Bereichslogik wie die Engine (`MatchingEngine.trialAreas`). Bei mehreren Organen (Basket- oder
/// Multiorgan-Studien) gilt `allgemein`, damit nie ein falsches Organ erscheint.
public enum TrialTopic: String, CaseIterable, Sendable, Hashable {
    case lunge, brust, blut, kopfNerven, herz, verdauung, haut, nierenUnterleib, knochenGelenke, augeOhr, allgemein

    /// Name des Bereichs (nur für Tests und Debug; das Bild selbst ist dekorativ).
    public var accessibilityName: String {
        switch self {
        case .lunge: "Lunge"
        case .brust: "Brust"
        case .blut: "Blut"
        case .kopfNerven: "Kopf und Nerven"
        case .herz: "Herz"
        case .verdauung: "Verdauung"
        case .haut: "Haut"
        case .nierenUnterleib: "Nieren und Unterleib"
        case .knochenGelenke: "Knochen und Gelenke"
        case .augeOhr: "Auge und Ohr"
        case .allgemein: "Allgemein"
        }
    }

    /// MeSH-Bereich (exakter String aus `MatchingEngine.trialAreas`) → Kandidat. Bereiche ohne Organbezug
    /// (Neoplasms, Infections, Stoffwechsel, …) fehlen absichtlich; „Skin and Connective Tissue Diseases“ ist nur ein
    /// schwacher Hinweis (siehe `forTrial`).
    static let meshAreaTopics: [String: TrialTopic] = [
        "Respiratory Tract Diseases": .lunge,
        "Cardiovascular Diseases": .herz,
        "Nervous System Diseases": .kopfNerven,
        "Mental Disorders": .kopfNerven,
        "Hemic and Lymphatic Diseases": .blut,
        "Digestive System Diseases": .verdauung,
        "Stomatognathic Diseases": .verdauung,
        "Urogenital Diseases": .nierenUnterleib,
        "Female Urogenital Diseases and Pregnancy Complications": .nierenUnterleib,
        "Male Urogenital Diseases": .nierenUnterleib,
        "Musculoskeletal Diseases": .knochenGelenke,
        "Eye Diseases": .augeOhr,
        "Otorhinolaryngologic Diseases": .augeOhr,
    ]

    static let skinArea = "Skin and Connective Tissue Diseases"

    /// Regel:
    /// 1. Kandidaten aus den MeSH-Bereichen der Studie (`meshAreaTopics`).
    /// 2. Enthält ein MeSH-Begriff „Breast“ (Groß-/Kleinschreibung egal), ist `brust` Kandidat
    ///    (Brust hängt in MeSH unter „Skin and Connective Tissue Diseases“).
    /// 3. Genau ein Kandidat → dieser; mehrere → `allgemein`.
    /// 4. Keine Kandidaten → ICD-Codes der Diagnose-Einschlusskriterien (`forICD`): genau ein Bereich → dieser,
    ///    mehrere → `allgemein`; sonst Haut-Hinweis → `haut`; sonst `allgemein`.
    public static func forTrial(_ trial: TrialEntry) -> TrialTopic {
        let areas = MatchingEngine.trialAreas(trial)
        var candidates = Set(areas.compactMap { meshAreaTopics[$0] })
        if trial.meshTerms.contains(where: { $0.range(of: "breast", options: .caseInsensitive) != nil }) {
            candidates.insert(.brust)
        }
        if let decided = decide(candidates) { return decided }

        let icdTopics = Set(primaryDiagnosisCodes(trial).compactMap(forICD))
        if let decided = decide(icdTopics) { return decided }
        return areas.contains(skinArea) ? .haut : .allgemein
    }

    /// ICD-10-GM-Code → Bereich; Vergleich über die ersten drei Zeichen (Buchstabe + zwei Ziffern).
    /// `nil` = kein Organbezug (z. B. Z-, R-, A/B-Codes, Metastasen C77–C80) oder unlesbarer Code.
    public static func forICD(_ code: String) -> TrialTopic? {
        let head = Array(code.trimmingCharacters(in: .whitespacesAndNewlines).uppercased().prefix(3))
        guard head.count == 3, let letter = head.first, letter.isASCII, letter.isLetter,
              head[1...2].allSatisfy({ $0.isASCII && $0.isNumber }),
              let number = Int(String(head[1...2]))
        else { return nil }
        switch letter {
        case "C":
            switch number {
            case 0...26: return .verdauung
            case 30...39: return .lunge
            case 40...41: return .knochenGelenke
            case 43...44: return .haut
            case 50: return .brust
            case 51...68: return .nierenUnterleib
            case 69: return .augeOhr
            case 70...72: return .kopfNerven
            case 81...96: return .blut
            default: return nil
            }
        case "D": return (50...77).contains(number) ? .blut : nil
        case "F", "G": return .kopfNerven
        case "H": return .augeOhr
        case "I": return .herz
        case "J": return .lunge
        case "K": return .verdauung
        case "L": return .haut
        case "M": return .knochenGelenke
        case "N", "O": return .nierenUnterleib
        default: return nil
        }
    }

    // MARK: - Hilfen

    private static func decide(_ topics: Set<TrialTopic>) -> TrialTopic? {
        switch topics.count {
        case 0: nil
        case 1: topics.first
        default: .allgemein
        }
    }

    /// Codes der Diagnose-Einschlusskriterien: `type == "inclusion"`, `category == "primary_diagnosis"`, Bedingungen mit
    /// `kind == "condition"`, nicht verneint, keine „andere Krebserkrankung“.
    static func primaryDiagnosisCodes(_ trial: TrialEntry) -> [String] {
        var codes: [String] = []
        for criterion in trial.rules.criteria where criterion.type == "inclusion" && criterion.category == "primary_diagnosis" {
            for condition in criterion.conditions
            where condition.kind == "condition" && condition.negated != true && condition.otherMalignancy != true {
                codes += (condition.codes ?? []).map(\.code)
            }
        }
        return codes
    }
}
