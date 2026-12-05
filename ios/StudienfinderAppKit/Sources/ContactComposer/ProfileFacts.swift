import Foundation
import StudienfinderCore

/// Klartext-Angaben aus dem Profil für die Kontakt-Vorlage: nur Bezeichnungen, nie Codes.
///
/// Alle Zugriffe auf das Profil liegen hier, damit die Vorlage genau die gewählten Felder enthält.
struct ProfileFacts {
    let profile: Profile
    let refDate: CalendarDate
    let placeName: String?

    /// Wert einer Profilzeile oder `nil`, wenn das Profil dazu nichts enthält.
    func value(for field: ContactField) -> String? {
        switch field {
        case .age: age
        case .sex: sex
        case .diagnosis: diagnosis
        case .stage: stage
        case .biomarkers: biomarkers
        case .priorTherapies: priorTherapies
        case .performanceStatus: performanceStatus
        case .place: place
        case .openCriteria: nil  // stammt aus dem Studienergebnis, nicht aus dem Profil
        }
    }

    // MARK: - Felder

    private var age: String? {
        guard let birth = PartialDate(profile.birthDate) else { return nil }
        guard let month = birth.month, let day = birth.day else {
            let years = refDate.year - birth.year
            return years >= 0 ? "etwa \(years) Jahre" : nil
        }
        let hadBirthday = (refDate.month, refDate.day) >= (month, day)
        let years = refDate.year - birth.year - (hadBirthday ? 0 : 1)
        return years >= 0 ? "\(years) Jahre" : nil
    }

    private var sex: String? {
        guard let sex = profile.sex?.trimmed.lowercased(), !sex.isEmpty, sex != "unknown" else { return nil }
        return switch sex {
        case "female": "weiblich"
        case "male": "männlich"
        case "other", "diverse", "divers": "divers"
        default: sex
        }
    }

    private var diagnosis: String? {
        let parts = mainConditions.compactMap { condition -> String? in
            guard var text = Self.name(of: condition) else { return nil }
            if let histology = condition.histology, histology != "other",
               let histologyName = Terminology.histologyDE[histology],
               !text.localizedCaseInsensitiveContains(histologyName) {
                text += " (Gewebeart: \(histologyName))"
            }
            if let onset = PartialDate(condition.onsetDate) {
                text += ", seit \(onset.monthYear)"
            }
            return text
        }
        return Self.joined(parts)
    }

    private var stage: String? {
        var parts: [String] = []
        for condition in mainConditions {
            let stages = (condition.stages ?? []).map(Self.stageText)
            if !stages.isEmpty { parts.append(stages.joined(separator: ", ")) }
            let flags = Self.diseaseStatusOrder.compactMap { key, label in
                condition.diseaseStatus?[key] == true ? label : nil
            }
            if !flags.isEmpty { parts.append(flags.joined(separator: ", ")) }
        }
        let metastases = profile.conditions.filter { Self.isSecondaryNeoplasm($0) && Self.isAsserted($0) }
            .compactMap(Self.name(of:))
        if !metastases.isEmpty { parts.append("Metastasen: " + metastases.joined(separator: ", ")) }
        let refuted = profile.conditions.filter { Self.isSecondaryNeoplasm($0) && Self.isRefuted($0) }
            .compactMap(Self.name(of:))
        parts += refuted.map { "keine \($0)" }
        return Self.joined(parts)
    }

    private var biomarkers: String? {
        let parts = profile.biomarkers.map { marker -> String in
            var text = "\(marker.marker) \(Self.biomarkerResultDE[marker.result] ?? marker.result)"
            var details: [String] = []
            if let variant = marker.variant?.trimmed, !variant.isEmpty { details.append(variant) }
            if let value = marker.value { details.append(Self.quantity(value, unit: marker.unit)) }
            if !details.isEmpty { text += " (\(details.joined(separator: ", ")))" }
            return text
        }
        return Self.joined(parts)
    }

    private var priorTherapies: String? {
        if profile.therapies.isEmpty {
            // Nur „keine“, wenn die Vollständigkeit ausdrücklich bestätigt ist.
            return profile.completeness?.therapies == true ? "keine" : nil
        }
        let parts = profile.therapies.map { therapy -> String in
            let name = Self.therapyName(therapy)
            var details: [String] = []
            if let line = therapy.line, !name.localizedCaseInsensitiveContains("Linie") { details.append("\(line). Linie") }
            if let period = Self.period(start: therapy.startDate, end: therapy.endDate) { details.append(period) }
            return details.isEmpty ? name : "\(name) (\(details.joined(separator: ", ")))"
        }
        return Self.joined(parts)
    }

    /// Nur Leistungs- und Funktionsskalen; andere Skalen (z. B. Depressions- oder Demenztests) gehören nicht hierher.
    private var performanceStatus: String? {
        var latest: [String: ProfileScore] = [:]
        for score in profile.scores where Self.performanceScales.contains(score.scale) {
            if let current = latest[score.scale],
               PartialDate.sortKey(score.date) < PartialDate.sortKey(current.date) {
                continue
            }
            latest[score.scale] = score
        }
        let parts = Self.performanceScales.compactMap { scale -> String? in
            guard let score = latest[scale] else { return nil }
            let value = Self.number(score.value)
            var text = switch scale {
            case "KARNOFSKY": "Karnofsky-Index \(value) %"
            case "LANSKY": "Lansky-Index \(value) %"
            case "ALSFRS_R": "ALSFRS-R \(value) von 48"
            default: "\(scale) \(value)"
            }
            if let date = PartialDate(score.date) { text += " (\(date.monthYear))" }
            return text
        }
        return Self.joined(parts)
    }

    private static let performanceScales = ["ECOG", "KARNOFSKY", "LANSKY", "ALSFRS_R"]

    private var place: String? {
        let name = (placeName ?? profile.home?.city)?.trimmed
        return name?.isEmpty == false ? name : nil
    }

    // MARK: - Diagnosen

    /// Hauptdiagnosen (`primary`); fehlt die Markierung, alle aktuellen Diagnosen außer Metastasen.
    private var mainConditions: [ProfileCondition] {
        let primary = profile.conditions.filter { $0.primary == true && Self.isAsserted($0) }
        if !primary.isEmpty { return primary }
        return profile.conditions.filter { condition in
            Self.isAsserted(condition) && !Self.isSecondaryNeoplasm(condition)
                && !["resolved", "inactive"].contains(condition.clinicalStatus ?? "")
        }
    }

    private static func name(of condition: ProfileCondition) -> String? {
        let name = (condition.label ?? condition.codes.first?.display)?.trimmed
        return name?.isEmpty == false ? name : nil
    }

    private static func isRefuted(_ condition: ProfileCondition) -> Bool {
        condition.verification == "refuted"
    }

    private static func isAsserted(_ condition: ProfileCondition) -> Bool {
        !["refuted", "entered-in-error"].contains(condition.verification ?? "")
    }

    /// Absiedlungen (ICD-10-GM C77–C79); nur zur Einordnung, der Code erscheint nie im Text.
    private static func isSecondaryNeoplasm(_ condition: ProfileCondition) -> Bool {
        condition.codes.contains { code in
            code.system == "ICD-10-GM" && ["C77", "C78", "C79"].contains { code.code.uppercased().hasPrefix($0) }
        }
    }

    private static func stageText(_ stage: ProfileStage) -> String {
        switch stage.system {
        case "UICC_AJCC":
            return "UICC \(stage.value)"
        case "TNM_T", "TNM_N", "TNM_M":
            let letter = String(stage.system.suffix(1))
            return stage.value.uppercased().contains(letter) ? stage.value : letter + stage.value
        default:
            return "\(stage.system.replacingOccurrences(of: "_", with: " ")) \(stage.value)"
        }
    }

    /// Krankheitsstatus in der Reihenfolge und mit den Bezeichnungen der Engine.
    private static let diseaseStatusOrder: [(key: String, label: String)] = Terminology.diseaseStatuses
        .compactMap { key in Terminology.diseaseStatusDE[key].map { (key, $0) } }

    // MARK: - Biomarker und Therapien

    private static let biomarkerResultDE: [String: String] = [
        "positive": "positiv", "negative": "negativ", "mutated": "mutiert", "wildtype": "Wildtyp",
        "amplified": "amplifiziert", "fusion_rearrangement": "Fusion/Rearrangement",
        "overexpressed": "überexprimiert", "low": "niedrig", "high": "hoch", "deleted": "deletiert",
        "other": "anderer Befund",
    ]

    private static func therapyName(_ therapy: ProfileTherapy) -> String {
        if let label = therapy.label?.trimmed, !label.isEmpty { return label }
        let substances = therapy.substances.map { $0.prefix(1).uppercased() + $0.dropFirst() }
        if !substances.isEmpty { return substances.joined(separator: " + ") }
        let classes = therapy.therapyClasses.compactMap { therapyClassDE[$0] }
        if !classes.isEmpty { return classes.joined(separator: ", ") }
        return "Therapie"
    }

    private static let therapyClassDE: [String: String] = [
        "systemic_anticancer_therapy": "systemische Krebstherapie", "chemotherapy": "Chemotherapie",
        "immunotherapy": "Immuntherapie", "immune_checkpoint_inhibitor": "Checkpoint-Inhibitor",
        "pd1_pdl1_inhibitor": "PD-1/PD-L1-Inhibitor", "ctla4_inhibitor": "CTLA-4-Inhibitor",
        "targeted_therapy": "zielgerichtete Therapie", "tyrosine_kinase_inhibitor": "Tyrosinkinase-Inhibitor",
        "egfr_tki": "EGFR-Tyrosinkinase-Inhibitor", "alk_tki": "ALK-Inhibitor",
        "her2_tki": "HER2-Tyrosinkinase-Inhibitor", "her2_targeted": "HER2-gerichtete Therapie",
        "anti_her2_antibody": "Anti-HER2-Antikörper", "cdk46_inhibitor": "CDK4/6-Inhibitor",
        "parp_inhibitor": "PARP-Inhibitor", "endocrine_therapy": "endokrine Therapie",
        "aromatase_inhibitor": "Aromatasehemmer", "antiestrogen": "Antiöstrogen",
        "antibody_drug_conjugate": "Antikörper-Wirkstoff-Konjugat", "cell_therapy": "Zelltherapie",
        "bispecific_antibody": "bispezifischer Antikörper", "radiotherapy": "Strahlentherapie",
        "surgery": "Operation", "stem_cell_transplant": "Stammzelltransplantation",
        "autologous_stem_cell_transplant": "autologe Stammzelltransplantation",
        "allogeneic_stem_cell_transplant": "allogene Stammzelltransplantation",
        "investigational_agent": "Prüfpräparat", "systemic_corticosteroids": "Kortison (systemisch)",
        "immunosuppressants": "Immunsuppressiva", "anticoagulants": "Gerinnungshemmer",
        "gene_therapy": "Gentherapie",
    ]

    private static func period(start: String?, end: String?) -> String? {
        switch (PartialDate(start), PartialDate(end)) {
        case let (start?, end?):
            start.monthYear == end.monthYear ? start.monthYear : "\(start.monthYear)–\(end.monthYear)"
        case let (start?, nil): "seit \(start.monthYear)"
        case let (nil, end?): "bis \(end.monthYear)"
        case (nil, nil): nil
        }
    }

    // MARK: - Formatierung

    private static let german = Locale(identifier: "de_DE")

    static func number(_ value: Double) -> String {
        value.formatted(.number.locale(german).grouping(.never))
    }

    private static func quantity(_ value: Double, unit: String?) -> String {
        guard let unit = unit?.trimmed, !unit.isEmpty else { return number(value) }
        return "\(number(value)) \(unit)"
    }

    private static func joined(_ parts: [String]) -> String? {
        parts.isEmpty ? nil : parts.joined(separator: "; ")
    }
}

/// Datum aus dem Profil, auch unvollständig („2018“, „2026-10“, „2026-10-20“).
struct PartialDate {
    let year: Int
    let month: Int?
    let day: Int?

    init?(_ iso: String?) {
        guard let iso else { return nil }
        let parts = iso.prefix(10).split(separator: "-").map { Int($0) }
        guard let first = parts.first, let year = first, (1...9999).contains(year) else { return nil }
        self.year = year
        month = parts.count > 1 ? parts[1].flatMap { (1...12).contains($0) ? $0 : nil } : nil
        day = month != nil && parts.count > 2 ? parts[2].flatMap { (1...31).contains($0) ? $0 : nil } : nil
    }

    /// „10/2026“ bzw. „2018“, wenn der Monat fehlt.
    var monthYear: String {
        guard let month else { return String(year) }
        return (month < 10 ? "0" : "") + "\(month)/\(year)"
    }

    /// Sortierschlüssel; fehlende Daten zählen als ältester Stand.
    static func sortKey(_ iso: String?) -> (Int, Int, Int) {
        guard let date = PartialDate(iso) else { return (0, 0, 0) }
        return (date.year, date.month ?? 0, date.day ?? 0)
    }
}

extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}
