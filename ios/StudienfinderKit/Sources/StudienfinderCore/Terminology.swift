#if canImport(FoundationEssentials)
import FoundationEssentials
#else
import Foundation
#endif

/// Kontrollierte Vokabulare, die Backend (LLM-Schema) und Gerät (Matching) teilen.
/// Portierung von backend/studienfinder/terminology.py (plus Enums aus rules_schema.py für die UI).
public enum Terminology {
    // MARK: - Analyte und Einheiten

    /// Umrechnung *in* die kanonische Einheit eines Analyten.
    public enum UnitConversion: Sendable, Hashable {
        /// Wert × Faktor
        case factor(Double)
        /// Wert × slope + intercept
        case linear(slope: Double, intercept: Double)

        public func apply(_ v: Double) -> Double {
            switch self {
            case .factor(let f): return v * f
            case .linear(let s, let i): return v * s + i
            }
        }
    }

    public struct Analyte: Sendable, Hashable {
        public let key: String
        public let labelDE: String
        /// kanonische UCUM-Einheit
        public let unit: String
        public let loinc: [String]
        public let conversions: [String: UnitConversion]
    }

    private static let count: [String: UnitConversion] = [
        "10*9/L": .factor(1.0), "10*3/uL": .factor(1.0), "/nL": .factor(1.0), "/uL": .factor(0.001), "/mm3": .factor(0.001),
        "10*6/L": .factor(0.001),
    ]

    private static func a(_ key: String, _ label: String, _ unit: String, _ loinc: [String], _ conv: [String: UnitConversion] = [:]) -> Analyte {
        Analyte(key: key, labelDE: label, unit: unit, loinc: loinc, conversions: conv)
    }

    /// Analyte in der Reihenfolge von terminology.py.
    public static let analyteList: [Analyte] = [
        a("hemoglobin", "Hämoglobin", "g/dL", ["718-7", "20509-6", "30313-1"], ["g/L": .factor(0.1), "mmol/L": .factor(1.611)]),
        a("platelets", "Thrombozyten", "10*9/L", ["777-3", "26515-7"], count),
        a("anc", "Neutrophile (absolut)", "10*9/L", ["751-8", "26499-4"], count),
        a("wbc", "Leukozyten", "10*9/L", ["6690-2", "26464-8"], count),
        a("lymphocytes_abs", "Lymphozyten (absolut)", "10*9/L", ["731-0", "26474-7"], count),
        a("creatinine", "Kreatinin", "mg/dL", ["2160-0", "38483-4"], ["umol/L": .factor(1 / 88.42)]),
        a("creatinine_clearance", "Kreatinin-Clearance", "mL/min", ["2164-2"]),
        a("egfr", "eGFR", "mL/min/{1.73_m2}", ["62238-1", "98979-8", "33914-3"], ["mL/min": .factor(1.0)]),
        a("bilirubin_total", "Bilirubin gesamt", "mg/dL", ["1975-2", "42719-5"], ["umol/L": .factor(1 / 17.1)]),
        a("ast", "AST (GOT)", "U/L", ["1920-8"], ["ukat/L": .factor(60.0)]),
        a("alt", "ALT (GPT)", "U/L", ["1742-6"], ["ukat/L": .factor(60.0)]),
        a("alkaline_phosphatase", "Alkalische Phosphatase", "U/L", ["6768-6"], ["ukat/L": .factor(60.0)]),
        a("albumin", "Albumin", "g/dL", ["1751-7", "61151-7"], ["g/L": .factor(0.1)]),
        a("inr", "INR", "{INR}", ["6301-6", "34714-6"], ["1": .factor(1.0)]),
        a("aptt", "aPTT", "s", ["3173-2", "14979-9"]),
        a("hba1c", "HbA1c", "%", ["4548-4", "17856-6"], ["mmol/mol": .linear(slope: 0.09148, intercept: 2.152)]),
        a("glucose_fasting", "Nüchternglukose", "mg/dL", ["1558-6"], ["mmol/L": .factor(18.016)]),
        a("potassium", "Kalium", "mmol/L", ["2823-3", "6298-4"], ["meq/L": .factor(1.0)]),
        a("sodium", "Natrium", "mmol/L", ["2951-2", "2947-0"], ["meq/L": .factor(1.0)]),
        a("calcium", "Calcium", "mg/dL", ["17861-6", "49765-1"], ["mmol/L": .factor(4.008)]),
        a("magnesium", "Magnesium", "mmol/L", ["19123-9", "2601-3"], ["mg/dL": .factor(0.4114)]),
        a("tsh", "TSH", "m[IU]/L", ["3016-3", "11580-8"], ["u[IU]/mL": .factor(1.0)]),
        a("ldh", "LDH", "U/L", ["2532-0", "14804-9"]),
        a("lipase", "Lipase", "U/L", ["3040-3"]),
        a("psa", "PSA", "ng/mL", ["2857-1"], ["ug/L": .factor(1.0)]),
        a("testosterone", "Testosteron", "ng/dL", ["2986-8"], ["nmol/L": .factor(28.84), "ng/mL": .factor(100.0)]),
        a("ldl_cholesterol", "LDL-Cholesterin", "mg/dL", ["13457-7", "2089-1", "18262-6"], ["mmol/L": .factor(38.67)]),
        a("triglycerides", "Triglyzeride", "mg/dL", ["2571-8"], ["mmol/L": .factor(88.57)]),
        a("nt_probnp", "NT-proBNP", "pg/mL", ["33762-6"], ["ng/L": .factor(1.0)]),
        a("crp", "CRP", "mg/L", ["1988-5", "30522-7"], ["mg/dL": .factor(10.0)]),
        a("uacr", "Albumin/Kreatinin-Quotient (Urin)", "mg/g", ["9318-7", "14959-1"], ["mg/mmol": .factor(8.84)]),
        a("cd4_count", "CD4-Zellen", "/uL", ["24467-3"], ["10*9/L": .factor(1000.0)]),
        a("hiv_viral_load", "HIV-Viruslast", "{copies}/mL", ["20447-9"]),
        a("hbv_dna", "HBV-DNA", "[IU]/mL", ["42595-9"]),
        a("m_protein_serum", "M-Protein (Serum)", "g/dL", ["33358-3"], ["g/L": .factor(0.1)]),
        a("lvef", "Linksventrikuläre Ejektionsfraktion", "%", ["10230-1", "18043-0"]),
        a("qtc", "QTc-Zeit", "ms", ["8636-3", "8634-8"]),
        a("bmi", "BMI", "kg/m2", ["39156-5"]),
        a("body_weight", "Körpergewicht", "kg", ["29463-7"], ["g": .factor(0.001), "[lb_av]": .factor(0.4536)]),
        a("systolic_bp", "Blutdruck systolisch", "mm[Hg]", ["8480-6"]),
        a("diastolic_bp", "Blutdruck diastolisch", "mm[Hg]", ["8462-4"]),
        a("heart_rate", "Herzfrequenz", "/min", ["8867-4"]),
        a("oxygen_saturation", "Sauerstoffsättigung", "%", ["59408-5", "2708-6"]),
        a("fev1_percent_predicted", "FEV1 (% Soll)", "%", ["20150-9"]),
        a("vital_capacity_percent_predicted", "Vitalkapazität (% Soll, FVC/SVC)", "%", ["19876-2"]),
    ]

    public static let analytes: [String: Analyte] = Dictionary(uniqueKeysWithValues: analyteList.map { ($0.key, $0) })

    /// Sortierte Analyt-Schlüssel + "other" (wie ANALYTE_KEYS).
    public static let analyteKeys: [String] = Py.sorted(analyteList.map(\.key)) + ["other"]

    /// LOINC → Analyt-Schlüssel
    public static let loincToAnalyte: [String: String] = {
        var out: [String: String] = [:]
        for a in analyteList { for code in a.loinc { out[code] = a.key } }
        return out
    }()

    /// Schreibvarianten → UCUM (Schlüssel kleingeschrieben).
    public static let unitAliases: [String: String] = [
        "g/dl": "g/dL", "mg/dl": "mg/dL", "µmol/l": "umol/L", "umol/l": "umol/L", "μmol/l": "umol/L",
        "mmol/l": "mmol/L", "g/l": "g/L", "mg/l": "mg/L", "u/l": "U/L", "iu/l": "U/L", "x10^9/l": "10*9/L",
        "10^9/l": "10*9/L", "x 10^9/l": "10*9/L", "gpt/l": "10*9/L", "/µl": "/uL", "/ul": "/uL", "/mm³": "/mm3",
        "cells/mm3": "/mm3", "cells/ul": "/uL", "10^3/ul": "10*3/uL", "x10^3/ul": "10*3/uL", "/nl": "/nL",
        "ml/min/1.73m2": "mL/min/{1.73_m2}", "ml/min/1.73 m2": "mL/min/{1.73_m2}", "ml/min/1.73m²": "mL/min/{1.73_m2}",
        "ml/min": "mL/min", "msec": "ms", "kg/m²": "kg/m2", "mmhg": "mm[Hg]", "ng/ml": "ng/mL", "pg/ml": "pg/mL",
        "ng/l": "ng/L", "mmol/mol": "mmol/mol", "%": "%", "percent": "%", "sec": "s", "seconds": "s",
    ]

    public static func normalizeUnit(_ unit: String?) -> String? {
        guard let unit else { return nil }
        let u = Py.strip(unit)
        return unitAliases[Py.lower(u)] ?? u
    }

    /// Rechnet einen Wert in die kanonische Einheit des Analyten um. `nil` = nicht umrechenbar.
    public static func toCanonical(_ analyteKey: String, _ value: Double, _ unit: String?) -> Double? {
        let u = normalizeUnit(unit)
        guard let analyte = analytes[analyteKey] else { return value }
        if u == nil || u == analyte.unit || normalizeUnit(analyte.unit) == u { return value }
        guard let conv = analyte.conversions[u!] else { return nil }
        return conv.apply(value)
    }

    /// Mod-10-Prüfziffer eines LOINC-Codes.
    public static func loincCheckDigitOK(_ code: String) -> Bool {
        guard !code.isEmpty, let dash = code.firstIndex(of: "-") else { return false }
        let body = code[..<dash], check = code[code.index(after: dash)...]
        guard !body.isEmpty, body.allSatisfy({ $0.isASCII && $0.isNumber }), check.count == 1,
              let checkDigit = Int(check) else { return false }
        var total = 0
        for (i, ch) in body.reversed().enumerated() {
            var d = Int(String(ch))!
            if i % 2 == 0 {
                d *= 2
                if d > 9 { d -= 9 }
            }
            total += d
        }
        return (10 - total % 10) % 10 == checkDigit
    }

    // MARK: - Leistungsstatus

    /// ECOG-Stufe → Karnofsky-Intervall (Reihenfolge 0…5 wie in Python).
    public static let ecogToKPS: [(ecog: Int, lo: Int, hi: Int)] = [(0, 90, 100), (1, 70, 80), (2, 50, 60), (3, 30, 40), (4, 10, 20), (5, 0, 0)]

    public static func kpsToEcog(_ kps: Double) -> Int {
        for e in ecogToKPS where Double(e.lo) <= kps && kps <= Double(e.hi) { return e.ecog }
        return kps > 100 ? 0 : 4
    }

    // MARK: - Therapien

    public static let therapyClasses: [String] = [
        "systemic_anticancer_therapy", "chemotherapy", "immunotherapy", "immune_checkpoint_inhibitor",
        "pd1_pdl1_inhibitor", "ctla4_inhibitor",
        "targeted_therapy", "tyrosine_kinase_inhibitor", "egfr_tki", "alk_tki", "her2_tki",
        "her2_targeted", "anti_her2_antibody", "cdk46_inhibitor", "parp_inhibitor",
        "endocrine_therapy", "aromatase_inhibitor", "antiestrogen",
        "antibody_drug_conjugate", "cell_therapy", "bispecific_antibody",
        "radiotherapy", "surgery", "stem_cell_transplant", "autologous_stem_cell_transplant",
        "allogeneic_stem_cell_transplant", "investigational_agent", "systemic_corticosteroids", "immunosuppressants",
        "anticoagulants", "gene_therapy", "specific_substance", "drug_class_other", "other",
    ]

    /// Kind → Eltern (Mehrfach-Eltern erlaubt).
    public static let therapyParents: [String: [String]] = [
        "chemotherapy": ["systemic_anticancer_therapy"],
        "immunotherapy": ["systemic_anticancer_therapy"],
        "immune_checkpoint_inhibitor": ["immunotherapy"],
        "pd1_pdl1_inhibitor": ["immune_checkpoint_inhibitor"],
        "ctla4_inhibitor": ["immune_checkpoint_inhibitor"],
        "cell_therapy": ["immunotherapy"],
        "bispecific_antibody": ["immunotherapy"],
        "targeted_therapy": ["systemic_anticancer_therapy"],
        "tyrosine_kinase_inhibitor": ["targeted_therapy"],
        "egfr_tki": ["tyrosine_kinase_inhibitor"],
        "alk_tki": ["tyrosine_kinase_inhibitor"],
        "her2_tki": ["tyrosine_kinase_inhibitor", "her2_targeted"],
        "her2_targeted": ["targeted_therapy"],
        "anti_her2_antibody": ["her2_targeted"],
        "cdk46_inhibitor": ["targeted_therapy"],
        "parp_inhibitor": ["targeted_therapy"],
        "endocrine_therapy": ["systemic_anticancer_therapy"],
        "aromatase_inhibitor": ["endocrine_therapy"],
        "antiestrogen": ["endocrine_therapy"],
        "antibody_drug_conjugate": ["systemic_anticancer_therapy"],
        "autologous_stem_cell_transplant": ["stem_cell_transplant"],
        "allogeneic_stem_cell_transplant": ["stem_cell_transplant"],
    ]

    /// Klassen, eng genug, dass „z. B. Wirkstoff X“ jeden Wirkstoff der Klasse meint.
    public static let fineTherapyClasses: Set<String> = [
        "pd1_pdl1_inhibitor", "ctla4_inhibitor", "tyrosine_kinase_inhibitor", "egfr_tki", "alk_tki", "her2_tki",
        "her2_targeted", "anti_her2_antibody", "cdk46_inhibitor", "parp_inhibitor", "aromatase_inhibitor",
        "antiestrogen",
    ]

    /// ATC-Präfix → Therapieklassen (ein Code bekommt die Klassen ALLER passenden Präfixe).
    public static let atcClassPrefixes: [(prefix: String, classes: [String])] = [
        ("L01FF", ["pd1_pdl1_inhibitor"]), ("L01FX04", ["ctla4_inhibitor"]),
        ("L01FD", ["anti_her2_antibody"]), ("L01FD03", ["antibody_drug_conjugate"]), ("L01FD04", ["antibody_drug_conjugate"]),
        ("L01FE", ["targeted_therapy"]), ("L01FG", ["targeted_therapy"]),
        ("L01EA", ["tyrosine_kinase_inhibitor"]), ("L01EB", ["egfr_tki"]), ("L01ED", ["alk_tki"]),
        ("L01EH", ["her2_tki"]), ("L01EJ", ["tyrosine_kinase_inhibitor"]), ("L01EK", ["tyrosine_kinase_inhibitor"]),
        ("L01EL", ["tyrosine_kinase_inhibitor"]), ("L01EN", ["tyrosine_kinase_inhibitor"]),
        ("L01EX", ["tyrosine_kinase_inhibitor"]), ("L01EF", ["cdk46_inhibitor"]),
        ("L01E", ["targeted_therapy"]), ("L01XK", ["parp_inhibitor"]), ("L01XX", ["targeted_therapy"]),
        ("L01A", ["chemotherapy"]), ("L01B", ["chemotherapy"]), ("L01C", ["chemotherapy"]), ("L01D", ["chemotherapy"]),
        ("L01XA", ["chemotherapy"]),
        ("L01XL", ["cell_therapy"]),
        ("L01", ["systemic_anticancer_therapy"]),
        ("L02BG", ["aromatase_inhibitor"]), ("L02BA", ["antiestrogen"]),
        ("L02", ["endocrine_therapy"]),
        ("H02", ["systemic_corticosteroids"]),
        ("L04", ["immunosuppressants"]),
        ("B01AA", ["anticoagulants"]), ("B01AB", ["anticoagulants"]), ("B01AE", ["anticoagulants"]), ("B01AF", ["anticoagulants"]),
    ]

    public static func therapyClassClosure(_ classes: Set<String>) -> Set<String> {
        var out = Set<String>()
        var stack = Array(classes)
        while let c = stack.popLast() {
            if out.contains(c) { continue }
            out.insert(c)
            stack.append(contentsOf: therapyParents[c] ?? [])
        }
        return out
    }

    public static func classesFromATC(_ atcCodes: [String]) -> Set<String> {
        var out = Set<String>()
        for code in atcCodes {
            let u = Py.upper(code)
            for entry in atcClassPrefixes where Py.startsWith(u, entry.prefix) {
                out.formUnion(entry.classes)
            }
        }
        return therapyClassClosure(out)
    }

    // MARK: - Histologie

    public static let histologyTypes: [String] = [
        "adenocarcinoma", "squamous_cell_carcinoma", "adenosquamous_carcinoma", "large_cell_carcinoma",
        "non_small_cell_carcinoma_nos", "small_cell_carcinoma", "large_cell_neuroendocrine_carcinoma",
        "neuroendocrine_carcinoma", "neuroendocrine_tumor", "mixed_neuroendocrine_non_neuroendocrine",
        "sarcomatoid_carcinoma", "ductal_carcinoma", "lobular_carcinoma", "melanoma", "other",
    ]

    /// Gruppen für Kriterien; Werte = sicher enthaltene Typen.
    public static let histologyGroups: [String: Set<String>] = [
        "non_squamous": ["adenocarcinoma", "large_cell_carcinoma"],
        "neuroendocrine": ["small_cell_carcinoma", "large_cell_neuroendocrine_carcinoma", "neuroendocrine_carcinoma",
                           "neuroendocrine_tumor", "mixed_neuroendocrine_non_neuroendocrine"],
        "non_small_cell": ["adenocarcinoma", "squamous_cell_carcinoma", "adenosquamous_carcinoma", "large_cell_carcinoma",
                           "non_small_cell_carcinoma_nos", "large_cell_neuroendocrine_carcinoma", "sarcomatoid_carcinoma"],
    ]

    /// Typen mit offener Gruppenzugehörigkeit (→ „unbekannt“ statt „nein“).
    public static let histologyAmbiguous: [String: Set<String>] = [
        "non_squamous": ["adenosquamous_carcinoma", "non_small_cell_carcinoma_nos", "sarcomatoid_carcinoma",
                         "large_cell_neuroendocrine_carcinoma"],
        "non_small_cell": ["mixed_neuroendocrine_non_neuroendocrine"],
    ]

    /// Alle zulässigen Histologie-Werte (Typen + Gruppen), wie HISTOLOGY_VALUES.
    public static let histologyValues: [String] = histologyTypes + Py.sorted(histologyGroups.keys)

    /// Werte, die ein Profil tragen kann (ohne Gruppen) – für Auswahllisten.
    public static var profileHistologyValues: [String] { histologyTypes }

    /// ICD-O-3-Morphologie → eigene Kategorie (Pipeline-intern).
    public static let icdo3ToHistology: [String: String] = [
        "8140/3": "adenocarcinoma", "8070/3": "squamous_cell_carcinoma", "8071/3": "squamous_cell_carcinoma",
        "8072/3": "squamous_cell_carcinoma", "8560/3": "adenosquamous_carcinoma", "8012/3": "large_cell_carcinoma",
        "8046/3": "non_small_cell_carcinoma_nos", "8041/3": "small_cell_carcinoma",
        "8013/3": "large_cell_neuroendocrine_carcinoma", "8246/3": "neuroendocrine_carcinoma",
        "8240/3": "neuroendocrine_tumor", "8150/3": "neuroendocrine_tumor", "8244/3": "mixed_neuroendocrine_non_neuroendocrine",
        "8033/3": "sarcomatoid_carcinoma", "8500/3": "ductal_carcinoma", "8520/3": "lobular_carcinoma",
        "8720/3": "melanoma",
    ]

    public static let histologyDE: [String: String] = [
        "adenocarcinoma": "Adenokarzinom", "squamous_cell_carcinoma": "Plattenepithelkarzinom",
        "adenosquamous_carcinoma": "adenosquamöses Karzinom", "large_cell_carcinoma": "großzelliges Karzinom",
        "non_small_cell_carcinoma_nos": "nicht-kleinzelliges Karzinom, nicht näher bezeichnet",
        "small_cell_carcinoma": "kleinzelliges Karzinom", "large_cell_neuroendocrine_carcinoma": "großzelliges neuroendokrines Karzinom",
        "neuroendocrine_carcinoma": "neuroendokrines Karzinom", "neuroendocrine_tumor": "neuroendokriner Tumor",
        "mixed_neuroendocrine_non_neuroendocrine": "gemischter neuroendokriner/nicht-neuroendokriner Tumor",
        "sarcomatoid_carcinoma": "sarkomatoides Karzinom", "ductal_carcinoma": "duktales Karzinom (NST)",
        "lobular_carcinoma": "lobuläres Karzinom", "melanoma": "Melanom", "other": "andere Gewebeart",
        "non_squamous": "nicht-plattenepithelial", "neuroendocrine": "neuroendokrin", "non_small_cell": "nicht-kleinzellig",
    ]

    // MARK: - Biomarker

    public static let biomarkerAliases: [String: String] = [
        // Protein-/Rezeptorstatus (IHC/ISH) – bewusst getrennt von den Genen (ESR1, ERBB2, CD274)
        "HER2": "HER2", "HER-2": "HER2", "HER2/NEU": "HER2", "PD-L1": "PD-L1", "PDL1": "PD-L1",
        "ER": "ER", "ESTROGEN RECEPTOR": "ER", "OESTROGEN RECEPTOR": "ER", "PR": "PR", "PGR": "PR",
        "PROGESTERONE RECEPTOR": "PR", "HR": "HR", "HORMONE RECEPTOR": "HR",
        "MSI": "MSI", "MSI-H": "MSI", "DMMR": "MMR", "MMR": "MMR", "TMB": "TMB",
        // Gene (HGNC)
        "ESR1": "ESR1", "ERBB2": "ERBB2", "CD274": "CD274", "C-MET": "MET", "MET": "MET", "KRAS": "KRAS",
        "EGFR": "EGFR", "ALK": "ALK", "ROS1": "ROS1", "RET": "RET", "BRAF": "BRAF", "NTRK": "NTRK",
        "BRCA": "BRCA", "BRCA1": "BRCA1", "BRCA2": "BRCA2", "PIK3CA": "PIK3CA", "FLT3": "FLT3",
        "IDH1": "IDH1", "IDH2": "IDH2", "NPM1": "NPM1", "SOD1": "SOD1", "C9ORF72": "C9ORF72", "FUS": "FUS",
        "TTR": "TTR",
    ]

    public static func normalizeMarker(_ marker: String) -> String {
        let m = Py.upper(Py.strip(marker))
        return biomarkerAliases[m] ?? m
    }

    /// Kriterium verlangt X → welche Profilbefunde erfüllen das?
    public static let biomarkerResultSatisfies: [String: Set<String>] = [
        "positive": ["positive", "mutated", "amplified", "fusion_rearrangement", "overexpressed", "high"],
        "mutated": ["mutated", "positive", "fusion_rearrangement"],
        "amplified": ["amplified"],
        "fusion_rearrangement": ["fusion_rearrangement"],
        "overexpressed": ["overexpressed", "positive", "amplified", "high"],
        "negative": ["negative", "wildtype", "low"],
        "wildtype": ["wildtype", "negative"],
        "low": ["low"],
        "high": ["high"],
        "deleted": ["deleted"],
    ]

    /// Befunde, die ein Kriterium *sicher* nicht erfüllen (sonst „unbekannt“).
    public static let biomarkerResultContradicts: [String: Set<String>] = [
        "positive": ["negative", "wildtype"],
        "mutated": ["wildtype", "negative"],
        "amplified": ["negative", "wildtype"],
        "fusion_rearrangement": ["negative", "wildtype"],
        "overexpressed": ["negative"],
        "negative": ["positive", "mutated", "amplified", "fusion_rearrangement", "overexpressed", "high"],
        "wildtype": ["mutated", "positive", "fusion_rearrangement", "amplified"],
        "low": ["positive", "amplified", "overexpressed", "high"],
        "high": ["low", "negative"],
        "deleted": ["wildtype"],
    ]

    // MARK: - Enums des Regelformats (rules_schema.py) und deutsche Bezeichnungen für die UI

    public static let codeSystems = ["ICD-10-GM", "ORPHA", "OTHER"]
    public static let stageSystems = [
        "UICC_AJCC", "TNM_T", "TNM_N", "TNM_M", "ANN_ARBOR", "FIGO", "ISS_RISS", "BCLC", "BARCELONA", "RAI_BINET",
        "GLEASON_ISUP", "CHILD_PUGH_CLASS", "CKD_STAGE", "GOLD", "OTHER",
    ]
    public static let diseaseStatuses = [
        "metastatic", "locally_advanced", "advanced", "unresectable", "recurrent_or_relapsed", "refractory",
        "progressive", "measurable_disease", "evaluable_disease", "newly_diagnosed", "in_remission",
        "symptomatic", "other",
    ]
    public static let biomarkerResults = [
        "positive", "negative", "mutated", "wildtype", "amplified", "fusion_rearrangement", "overexpressed",
        "low", "high", "deleted", "other",
    ]
    public static let scoreScales = [
        "ECOG", "KARNOFSKY", "LANSKY", "NYHA", "ALSFRS_R", "EDSS", "MMSE", "MOCA", "CDR", "CHILD_PUGH_SCORE",
        "MELD", "HAMD", "MADRS", "PHQ9", "CHA2DS2_VASC", "MRC_DYSPNEA", "OTHER",
    ]
    public static let reproductiveStatuses = ["pregnant", "breastfeeding", "childbearing_potential", "postmenopausal"]
    public static let categories = [
        "demographics", "primary_diagnosis", "disease_stage_status", "biomarker", "prior_therapy",
        "concomitant_medication", "laboratory", "clinical_measurement", "performance_functional_status",
        "comorbidity", "infection", "reproductive", "allergy_intolerance", "consent_compliance",
        "study_participation", "lifestyle_substance", "other",
    ]

    /// Deutsche Bezeichnungen der Krankheitsstatus (wie in der Engine).
    public static let diseaseStatusDE: [String: String] = [
        "metastatic": "metastasiert", "locally_advanced": "lokal fortgeschritten", "advanced": "fortgeschritten",
        "unresectable": "nicht operabel", "recurrent_or_relapsed": "Rezidiv", "refractory": "refraktär",
        "progressive": "Progress dokumentiert", "measurable_disease": "messbare Erkrankung (RECIST)",
        "evaluable_disease": "beurteilbare Erkrankung", "newly_diagnosed": "neu diagnostiziert",
        "in_remission": "in Remission", "symptomatic": "symptomatisch",
    ]

    /// Deutsche Bezeichnungen der Fortpflanzungsstatus (wie in der Engine).
    public static let reproductiveStatusDE: [String: String] = [
        "pregnant": "schwanger", "breastfeeding": "stillend", "childbearing_potential": "gebärfähig", "postmenopausal": "postmenopausal",
    ]

    /// Vergleichsoperatoren für die Anzeige.
    public static let comparatorDE: [String: String] = ["lt": "<", "le": "≤", "gt": ">", "ge": "≥", "eq": "=", "between": "zwischen"]
}
