//  ProfileLabCatalog.swift
//  Studienfinder
//
//  Laborwerte und Messwerte für das Formular: Analyte aus `Terminology.analyteList` (Schlüssel, kanonische Einheit,
//  umrechenbare Einheiten) mit laienverständlichen Namen, Einheiten in deutscher Schreibweise und Normgrenzen.

import Foundation
import StudienfinderCore

struct ProfileLabUnit: Identifiable, Hashable, Sendable {
    /// UCUM-Schreibweise der Engine, z. B. "umol/L"
    let code: String
    /// Anzeige, z. B. "µmol/l"
    let title: String

    var id: String { code }
}

struct ProfileAnalyte: Identifiable, Hashable, Sendable {
    enum Limit: Hashable, Sendable {
        case none
        /// oberer Normwert (für Kriterien wie „≤ 3 × ONG“)
        case upper
        /// unterer Normwert
        case lower
    }

    let key: String
    let name: String
    let units: [ProfileLabUnit]
    let limit: Limit
    /// In der Liste „Häufige Werte“ zuerst zeigen
    let isCommon: Bool

    var id: String { key }
    var defaultUnit: String? { units.first?.code }
}

enum ProfileLabCatalog {
    /// Laienverständliche Namen; ohne Eintrag gilt der Name der Engine.
    private static let names: [String: String] = [
        "hemoglobin": "Hämoglobin (Hb)",
        "platelets": "Thrombozyten (Blutplättchen)",
        "anc": "Neutrophile Granulozyten (absolut)",
        "wbc": "Leukozyten (weiße Blutkörperchen)",
        "egfr": "eGFR (geschätzte Nierenfunktion)",
        "bilirubin_total": "Bilirubin (gesamt)",
        "alkaline_phosphatase": "Alkalische Phosphatase (AP)",
        "glucose_fasting": "Nüchternblutzucker",
        "lvef": "Pumpleistung des Herzens (LVEF)",
        "qtc": "QTc-Zeit (EKG)",
        "systolic_bp": "Blutdruck, oberer Wert (systolisch)",
        "diastolic_bp": "Blutdruck, unterer Wert (diastolisch)",
        "heart_rate": "Puls (Herzfrequenz)",
        "fev1_percent_predicted": "FEV1 (% vom Sollwert)",
        "vital_capacity_percent_predicted": "Vitalkapazität (% vom Sollwert)",
    ]

    /// Reihenfolge der häufigen Werte im Formular.
    private static let commonKeys = [
        "hemoglobin", "platelets", "anc", "wbc", "creatinine", "egfr", "creatinine_clearance", "bilirubin_total",
        "ast", "alt", "alkaline_phosphatase", "albumin", "lvef", "vital_capacity_percent_predicted", "body_weight",
    ]

    private static let upperLimitKeys: Set<String> = [
        "creatinine", "bilirubin_total", "ast", "alt", "alkaline_phosphatase", "ldh", "lipase",
    ]
    private static let lowerLimitKeys: Set<String> = ["lvef"]

    /// Einheiten in deutscher Schreibweise.
    private static let unitTitles: [String: String] = [
        "g/dL": "g/dl", "g/L": "g/l", "mmol/L": "mmol/l", "mg/dL": "mg/dl", "mg/L": "mg/l", "umol/L": "µmol/l",
        "/nL": "/nl (= Tsd./µl)", "10*9/L": "G/l (10⁹/l)", "10*3/uL": "Tsd./µl", "/uL": "/µl", "/mm3": "/mm³",
        "10*6/L": "10⁶/l", "U/L": "U/l", "ukat/L": "µkat/l", "mL/min/{1.73_m2}": "ml/min/1,73 m²", "mL/min": "ml/min",
        "{INR}": "INR (ohne Einheit)", "1": "ohne Einheit", "s": "Sekunden", "%": "%", "mmol/mol": "mmol/mol",
        "meq/L": "mval/l", "m[IU]/L": "mU/l", "u[IU]/mL": "µU/ml", "ng/mL": "ng/ml", "ug/L": "µg/l", "ng/dL": "ng/dl",
        "nmol/L": "nmol/l", "pg/mL": "pg/ml", "ng/L": "ng/l", "mg/g": "mg/g", "mg/mmol": "mg/mmol",
        "{copies}/mL": "Kopien/ml", "[IU]/mL": "IU/ml", "ms": "ms", "kg/m2": "kg/m²", "kg": "kg", "g": "g",
        "[lb_av]": "lb", "mm[Hg]": "mmHg", "/min": "pro Minute",
    ]

    /// Angebotene Einheiten, wenn die Liste der Engine zu lang oder ungewohnt wäre (deutsche Labore zuerst);
    /// sonst die kanonische Einheit, dann alle umrechenbaren.
    private static let preferredUnits: [String: [String]] = [
        "platelets": ["/nL", "10*9/L", "/uL"],
        "anc": ["/nL", "10*9/L", "/uL"],
        "wbc": ["/nL", "10*9/L", "/uL"],
        "lymphocytes_abs": ["/nL", "10*9/L", "/uL"],
        "creatinine": ["mg/dL", "umol/L"],
        "bilirubin_total": ["mg/dL", "umol/L"],
        "body_weight": ["kg"],
    ]

    static let analytes: [ProfileAnalyte] = {
        let all = Terminology.analyteList.map { analyte in
            ProfileAnalyte(
                key: analyte.key,
                name: names[analyte.key] ?? analyte.labelDE,
                units: units(for: analyte),
                limit: upperLimitKeys.contains(analyte.key) ? .upper : (lowerLimitKeys.contains(analyte.key) ? .lower : .none),
                isCommon: commonKeys.contains(analyte.key)
            )
        }
        let common = commonKeys.compactMap { key in all.first { $0.key == key } }
        return common + all.filter { !$0.isCommon }
    }()

    static var common: [ProfileAnalyte] { analytes.filter(\.isCommon) }
    static var others: [ProfileAnalyte] { analytes.filter { !$0.isCommon } }

    static func analyte(_ key: String) -> ProfileAnalyte? {
        analytes.first { $0.key == key }
    }

    static func name(_ key: String) -> String {
        analyte(key)?.name ?? key
    }

    static func unitTitle(_ code: String?) -> String {
        guard let code else { return "" }
        return unitTitles[code] ?? code
    }

    /// Werte, die älter sind, wertet die Engine nicht aus (`max_obs_age_days`).
    static let maxAgeDays = 180

    private static func units(for analyte: Terminology.Analyte) -> [ProfileLabUnit] {
        let codes = preferredUnits[analyte.key] ?? [analyte.unit] + analyte.conversions.keys.sorted()
        return codes.map { ProfileLabUnit(code: $0, title: unitTitle($0)) }
    }
}
