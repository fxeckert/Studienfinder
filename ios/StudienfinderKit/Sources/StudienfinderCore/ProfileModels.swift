#if canImport(FoundationEssentials)
import FoundationEssentials
#else
import Foundation
#endif

// Patientenprofil – JSON-Form wie backend/fixtures/patients/*.json und conformance/profiles/*.json.
// Optionale Felder sind optional, unbekannte Schlüssel werden ignoriert. Beim erneuten Kodieren werden dieselben
// Schlüssel geschrieben (auch explizite `null`-Werte bleiben erhalten); Datumsangaben bleiben Strings
// („2026“, „2026-11“, „2026-11-28“), weil die Engine Teildaten wie Python auswertet.

public struct Profile: Codable, Sendable, Hashable, Identifiable {
    public var id: String
    public var fictional: Bool?
    public var descriptionDe: String?
    public var birthDate: String?
    /// "female" | "male"
    public var sex: String?
    public var home: Home?
    public var completeness: Completeness?
    public var conditions: [ProfileCondition]
    public var biomarkers: [ProfileBiomarker]
    public var observations: [ProfileObservation]
    public var scores: [ProfileScore]
    public var therapies: [ProfileTherapy]
    public var reproductive: Reproductive
    var jsonKeys = JSONKeyState()

    public init(id: String, fictional: Bool? = nil, descriptionDe: String? = nil, birthDate: String? = nil, sex: String? = nil,
                home: Home? = nil, completeness: Completeness? = nil, conditions: [ProfileCondition] = [],
                biomarkers: [ProfileBiomarker] = [], observations: [ProfileObservation] = [], scores: [ProfileScore] = [],
                therapies: [ProfileTherapy] = [], reproductive: Reproductive = Reproductive()) {
        self.id = id
        self.fictional = fictional
        self.descriptionDe = descriptionDe
        self.birthDate = birthDate
        self.sex = sex
        self.home = home
        self.completeness = completeness
        self.conditions = conditions
        self.biomarkers = biomarkers
        self.observations = observations
        self.scores = scores
        self.therapies = therapies
        self.reproductive = reproductive
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: AnyKey.self)
        var st = JSONKeyState()
        id = try c.req("id")
        fictional = try c.opt("fictional", &st)
        descriptionDe = try c.opt("description_de", &st)
        birthDate = try c.opt("birth_date", &st)
        sex = try c.opt("sex", &st)
        home = try c.opt("home", &st)
        completeness = try c.opt("completeness", &st)
        conditions = try c.def("conditions", &st, [])
        biomarkers = try c.def("biomarkers", &st, [])
        observations = try c.def("observations", &st, [])
        scores = try c.def("scores", &st, [])
        therapies = try c.def("therapies", &st, [])
        if c.has("reproductive") && !c.isNull("reproductive") {
            reproductive = try c.req("reproductive")
        } else {
            reproductive = Reproductive()
            if c.isNull("reproductive") { st.nulls.insert("reproductive") } else { st.absent.insert("reproductive") }
        }
        jsonKeys = st
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: AnyKey.self)
        let st = jsonKeys
        try c.put(id, "id")
        try c.put(fictional, "fictional", st)
        try c.put(descriptionDe, "description_de", st)
        try c.put(birthDate, "birth_date", st)
        try c.put(sex, "sex", st)
        try c.put(home, "home", st)
        try c.put(completeness, "completeness", st)
        try c.putDefault(conditions, "conditions", st)
        try c.putDefault(biomarkers, "biomarkers", st)
        try c.putDefault(observations, "observations", st)
        try c.putDefault(scores, "scores", st)
        try c.putDefault(therapies, "therapies", st)
        if reproductive.isEmpty && st.absent.contains("reproductive") {
            // fehlte ursprünglich
        } else if reproductive.isEmpty && st.nulls.contains("reproductive") {
            try c.encodeNil(forKey: AnyKey("reproductive"))
        } else {
            try c.put(reproductive, "reproductive")
        }
    }
}

public struct Home: Codable, Sendable, Hashable {
    public var city: String?
    public var lat: Double
    public var lon: Double
    var jsonKeys = JSONKeyState()

    public init(city: String? = nil, lat: Double, lon: Double) {
        self.city = city
        self.lat = lat
        self.lon = lon
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: AnyKey.self)
        var st = JSONKeyState()
        city = try c.opt("city", &st)
        lat = try c.req("lat")
        lon = try c.req("lon")
        jsonKeys = st
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: AnyKey.self)
        try c.put(city, "city", jsonKeys)
        try c.put(lat, "lat")
        try c.put(lon, "lon")
    }
}

/// Hat der Patient den Abschnitt als vollständig bestätigt? Nur dann gilt Fehlendes als „nicht vorhanden“.
/// Fehlende oder `null`-Angaben gelten als `false` (Python: `.get()` falsy); beim Kodieren bleiben sie fehlend bzw.
/// `null`, solange der Wert `false` ist.
public struct Completeness: Codable, Sendable, Hashable {
    public var conditions: Bool
    public var therapies: Bool
    var jsonKeys = JSONKeyState()

    public init(conditions: Bool = false, therapies: Bool = false) {
        self.conditions = conditions
        self.therapies = therapies
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: AnyKey.self)
        var st = JSONKeyState()
        conditions = try c.def("conditions", &st, false)
        therapies = try c.def("therapies", &st, false)
        jsonKeys = st
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: AnyKey.self)
        try putFlag(&c, conditions, "conditions")
        try putFlag(&c, therapies, "therapies")
    }

    /// `true` immer schreiben; `false` nur, wenn der Schlüssel ursprünglich mit Wert vorhanden war (oder neu angelegt).
    private func putFlag(_ c: inout KeyedEncodingContainer<AnyKey>, _ value: Bool, _ key: String) throws {
        if value {
            try c.put(value, key)
        } else if jsonKeys.nulls.contains(key) {
            try c.encodeNil(forKey: AnyKey(key))
        } else if !jsonKeys.absent.contains(key) {
            try c.put(value, key)
        }
    }
}

/// Code aus einem Codesystem ("ICD-10-GM", "ORPHA", "OTHER").
public struct Code: Codable, Sendable, Hashable {
    public var system: String
    public var code: String
    public var display: String?
    var jsonKeys = JSONKeyState()

    public init(system: String, code: String, display: String? = nil) {
        self.system = system
        self.code = code
        self.display = display
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: AnyKey.self)
        var st = JSONKeyState()
        system = try c.req("system")
        code = try c.req("code")
        display = try c.opt("display", &st)
        jsonKeys = st
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: AnyKey.self)
        try c.put(system, "system")
        try c.put(code, "code")
        try c.put(display, "display", jsonKeys)
    }
}

public struct ProfileCondition: Codable, Sendable, Hashable {
    public var label: String?
    /// Grunderkrankung (Primärdiagnose)
    public var primary: Bool?
    public var codes: [Code]
    /// "active" | "resolved" | "remission" | "inactive"
    public var clinicalStatus: String?
    /// "confirmed" | "refuted" | …
    public var verification: String?
    public var onsetDate: String?
    public var abatementDate: String?
    public var stages: [ProfileStage]?
    /// z. B. ["metastatic": true, "measurable_disease": true]
    public var diseaseStatus: [String: Bool]?
    /// Wert aus `Terminology.histologyValues`
    public var histology: String?
    var jsonKeys = JSONKeyState()

    public init(label: String? = nil, primary: Bool? = nil, codes: [Code] = [], clinicalStatus: String? = nil,
                verification: String? = nil, onsetDate: String? = nil, abatementDate: String? = nil,
                stages: [ProfileStage]? = nil, diseaseStatus: [String: Bool]? = nil, histology: String? = nil) {
        self.label = label
        self.primary = primary
        self.codes = codes
        self.clinicalStatus = clinicalStatus
        self.verification = verification
        self.onsetDate = onsetDate
        self.abatementDate = abatementDate
        self.stages = stages
        self.diseaseStatus = diseaseStatus
        self.histology = histology
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: AnyKey.self)
        var st = JSONKeyState()
        label = try c.opt("label", &st)
        primary = try c.opt("primary", &st)
        codes = try c.def("codes", &st, [])
        clinicalStatus = try c.opt("clinical_status", &st)
        verification = try c.opt("verification", &st)
        onsetDate = try c.opt("onset_date", &st)
        abatementDate = try c.opt("abatement_date", &st)
        stages = try c.opt("stages", &st)
        // disease_status: Einträge mit `null` merken (Python: Schlüssel vorhanden, Wert falsy)
        if let raw: [String: JSONValue] = try c.opt("disease_status", &st) {
            var out: [String: Bool] = [:]
            for (k, v) in raw {
                switch v {
                case .bool(let b): out[k] = b
                case .null: st.nulls.insert("disease_status." + k)
                default:
                    throw DecodingError.dataCorruptedError(forKey: AnyKey("disease_status"), in: c,
                                                           debugDescription: "disease_status.\(k) ist kein Wahrheitswert")
                }
            }
            diseaseStatus = out
        }
        histology = try c.opt("histology", &st)
        jsonKeys = st
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: AnyKey.self)
        let st = jsonKeys
        try c.put(label, "label", st)
        try c.put(primary, "primary", st)
        try c.putDefault(codes, "codes", st)
        try c.put(clinicalStatus, "clinical_status", st)
        try c.put(verification, "verification", st)
        try c.put(onsetDate, "onset_date", st)
        try c.put(abatementDate, "abatement_date", st)
        try c.put(stages, "stages", st)
        if let ds = diseaseStatus {
            var raw: [String: JSONValue] = ds.mapValues { .bool($0) }
            for k in st.nulls where k.hasPrefix("disease_status.") {
                let key = String(k.dropFirst("disease_status.".count))
                if raw[key] == nil { raw[key] = .null }
            }
            try c.put(raw, "disease_status")
        } else if st.nulls.contains("disease_status") {
            try c.encodeNil(forKey: AnyKey("disease_status"))
        }
        try c.put(histology, "histology", st)
    }

    /// Python: `status in disease_status` (auch mit Wert `null`).
    func diseaseStatusHasKey(_ key: String) -> Bool {
        diseaseStatus?[key] != nil || jsonKeys.nulls.contains("disease_status." + key)
    }
}

public struct ProfileStage: Codable, Sendable, Hashable {
    /// z. B. "UICC_AJCC", "TNM_M"
    public var system: String
    public var value: String

    public init(system: String, value: String) {
        self.system = system
        self.value = value
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: AnyKey.self)
        system = try c.req("system")
        value = try c.req("value")
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: AnyKey.self)
        try c.put(system, "system")
        try c.put(value, "value")
    }
}

public struct ProfileBiomarker: Codable, Sendable, Hashable {
    public var marker: String
    /// "positive", "negative", "mutated", "wildtype", "amplified", "fusion_rearrangement", "overexpressed", "low", "high", "deleted"
    public var result: String
    public var variant: String?
    public var value: Double?
    public var unit: String?
    var jsonKeys = JSONKeyState()

    public init(marker: String, result: String, variant: String? = nil, value: Double? = nil, unit: String? = nil) {
        self.marker = marker
        self.result = result
        self.variant = variant
        self.value = value
        self.unit = unit
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: AnyKey.self)
        var st = JSONKeyState()
        marker = try c.req("marker")
        result = try c.req("result")
        variant = try c.opt("variant", &st)
        value = try c.opt("value", &st)
        unit = try c.opt("unit", &st)
        jsonKeys = st
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: AnyKey.self)
        try c.put(marker, "marker")
        try c.put(result, "result")
        try c.put(variant, "variant", jsonKeys)
        try c.put(value, "value", jsonKeys)
        try c.put(unit, "unit", jsonKeys)
    }
}

public struct ProfileObservation: Codable, Sendable, Hashable {
    /// Schlüssel aus `Terminology.analyteKeys`
    public var analyte: String
    public var value: Double
    public var unit: String?
    public var date: String?
    public var refLow: Double?
    public var refHigh: Double?
    public var loinc: String?
    var jsonKeys = JSONKeyState()

    public init(analyte: String, value: Double, unit: String? = nil, date: String? = nil, refLow: Double? = nil,
                refHigh: Double? = nil, loinc: String? = nil) {
        self.analyte = analyte
        self.value = value
        self.unit = unit
        self.date = date
        self.refLow = refLow
        self.refHigh = refHigh
        self.loinc = loinc
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: AnyKey.self)
        var st = JSONKeyState()
        analyte = try c.req("analyte")
        value = try c.req("value")
        unit = try c.opt("unit", &st)
        date = try c.opt("date", &st)
        refLow = try c.opt("ref_low", &st)
        refHigh = try c.opt("ref_high", &st)
        loinc = try c.opt("loinc", &st)
        jsonKeys = st
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: AnyKey.self)
        let st = jsonKeys
        try c.put(analyte, "analyte")
        try c.put(value, "value")
        try c.put(unit, "unit", st)
        try c.put(date, "date", st)
        try c.put(refLow, "ref_low", st)
        try c.put(refHigh, "ref_high", st)
        try c.put(loinc, "loinc", st)
    }
}

public struct ProfileScore: Codable, Sendable, Hashable {
    /// "ECOG", "KARNOFSKY", "ALSFRS_R", …
    public var scale: String
    public var value: Double
    public var date: String?
    var jsonKeys = JSONKeyState()

    public init(scale: String, value: Double, date: String? = nil) {
        self.scale = scale
        self.value = value
        self.date = date
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: AnyKey.self)
        var st = JSONKeyState()
        scale = try c.req("scale")
        value = try c.req("value")
        date = try c.opt("date", &st)
        jsonKeys = st
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: AnyKey.self)
        try c.put(scale, "scale")
        try c.put(value, "value")
        try c.put(date, "date", jsonKeys)
    }
}

public struct ProfileTherapy: Codable, Sendable, Hashable {
    public var label: String?
    /// Werte aus `Terminology.therapyClasses`
    public var therapyClasses: [String]
    /// INN-Namen
    public var substances: [String]
    public var atcCodes: [String]
    public var startDate: String?
    public var endDate: String?
    /// Therapielinie (1, 2, …)
    public var line: Int?
    /// z. B. "metastatic", "adjuvant"
    public var setting: String?
    /// "progressed" | "intolerant" | "responded"
    public var outcome: String?
    var jsonKeys = JSONKeyState()

    public init(label: String? = nil, therapyClasses: [String] = [], substances: [String] = [], atcCodes: [String] = [],
                startDate: String? = nil, endDate: String? = nil, line: Int? = nil, setting: String? = nil, outcome: String? = nil) {
        self.label = label
        self.therapyClasses = therapyClasses
        self.substances = substances
        self.atcCodes = atcCodes
        self.startDate = startDate
        self.endDate = endDate
        self.line = line
        self.setting = setting
        self.outcome = outcome
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: AnyKey.self)
        var st = JSONKeyState()
        label = try c.opt("label", &st)
        therapyClasses = try c.def("therapy_classes", &st, [])
        substances = try c.def("substances", &st, [])
        atcCodes = try c.def("atc_codes", &st, [])
        startDate = try c.opt("start_date", &st)
        endDate = try c.opt("end_date", &st)
        line = try c.optFlexInt("line", &st)
        setting = try c.opt("setting", &st)
        outcome = try c.opt("outcome", &st)
        jsonKeys = st
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: AnyKey.self)
        let st = jsonKeys
        try c.put(label, "label", st)
        try c.putDefault(therapyClasses, "therapy_classes", st)
        try c.putDefault(substances, "substances", st)
        try c.putDefault(atcCodes, "atc_codes", st)
        try c.put(startDate, "start_date", st)
        try c.put(endDate, "end_date", st)
        try c.put(line, "line", st)
        try c.put(setting, "setting", st)
        try c.put(outcome, "outcome", st)
    }
}

/// Fortpflanzungsstatus. JSON: `{"pregnant": false, "breastfeeding": false, "childbearing_potential": true, "postmenopausal": true}`
/// (nur bekannte Angaben; fehlender Schlüssel = keine Angabe).
public struct Reproductive: Codable, Sendable, Hashable {
    public var pregnant: Bool?
    public var breastfeeding: Bool?
    public var childbearingPotential: Bool?
    public var postmenopausal: Bool?
    var jsonKeys = JSONKeyState()

    public static let statuses = ["pregnant", "breastfeeding", "childbearing_potential", "postmenopausal"]

    public init(pregnant: Bool? = nil, breastfeeding: Bool? = nil, childbearingPotential: Bool? = nil, postmenopausal: Bool? = nil) {
        self.pregnant = pregnant
        self.breastfeeding = breastfeeding
        self.childbearingPotential = childbearingPotential
        self.postmenopausal = postmenopausal
    }

    /// Zugriff über den Status-Code aus dem Regelformat ("pregnant", "breastfeeding", "childbearing_potential", "postmenopausal").
    public subscript(status: String) -> Bool? {
        get {
            switch status {
            case "pregnant": return pregnant
            case "breastfeeding": return breastfeeding
            case "childbearing_potential": return childbearingPotential
            case "postmenopausal": return postmenopausal
            default: return nil
            }
        }
        set {
            switch status {
            case "pregnant": pregnant = newValue
            case "breastfeeding": breastfeeding = newValue
            case "childbearing_potential": childbearingPotential = newValue
            case "postmenopausal": postmenopausal = newValue
            default: break
            }
        }
    }

    public var isEmpty: Bool {
        pregnant == nil && breastfeeding == nil && childbearingPotential == nil && postmenopausal == nil && jsonKeys.nulls.isEmpty
    }

    /// Python: `status in reproductive` (auch mit Wert `null`).
    func hasKey(_ status: String) -> Bool { self[status] != nil || jsonKeys.nulls.contains(status) }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: AnyKey.self)
        var st = JSONKeyState()
        pregnant = try c.opt("pregnant", &st)
        breastfeeding = try c.opt("breastfeeding", &st)
        childbearingPotential = try c.opt("childbearing_potential", &st)
        postmenopausal = try c.opt("postmenopausal", &st)
        jsonKeys = st
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: AnyKey.self)
        try c.put(pregnant, "pregnant", jsonKeys)
        try c.put(breastfeeding, "breastfeeding", jsonKeys)
        try c.put(childbearingPotential, "childbearing_potential", jsonKeys)
        try c.put(postmenopausal, "postmenopausal", jsonKeys)
    }
}
