#if canImport(FoundationEssentials)
import FoundationEssentials
#else
import Foundation
#endif

/// Dreiwertiger Wahrheitswert (Kleene-Logik).
public enum TV: String, Codable, Sendable, Hashable, CaseIterable {
    case `true`
    case `false`
    case unknown

    /// Deutsche Anzeige (wie `TV.value` in engine.py).
    public var labelDE: String {
        switch self {
        case .true: return "erfüllt"
        case .false: return "nicht erfüllt"
        case .unknown: return "unbekannt"
        }
    }

    /// Kleene-NICHT
    public var negated: TV {
        switch self {
        case .true: return .false
        case .false: return .true
        case .unknown: return .unknown
        }
    }
}

/// Kleene-Logik wie engine.py (`t_and([])` = TRUE, `t_or([])` = UNKNOWN).
public enum Kleene {
    public static func not(_ v: TV) -> TV { v.negated }

    public static func and<S: Sequence>(_ values: S) -> TV where S.Element == TV {
        var allTrue = true
        for v in values {
            if v == .false { return .false }
            if v != .true { allTrue = false }
        }
        return allTrue ? .true : .unknown
    }

    public static func or<S: Sequence>(_ values: S) -> TV where S.Element == TV {
        var any = false
        var allFalse = true
        for v in values {
            any = true
            if v == .true { return .true }
            if v != .false { allFalse = false }
        }
        return any && allFalse ? .false : .unknown
    }
}

/// Ergebnis einer Bedingung.
public struct CondResult: Codable, Sendable, Hashable {
    public var value: TV
    /// Deutsche Begründung für die Erklärung in der App
    public var reason: String
    /// Welche Angabe im Profil fehlt (für „Bitte ergänzen“)
    public var missing: String?
    /// FALSE nur über die Vollständigkeitsannahme
    public var assumed: Bool

    public init(value: TV, reason: String, missing: String? = nil, assumed: Bool = false) {
        self.value = value
        self.reason = reason
        self.missing = missing
        self.assumed = assumed
    }

    init(_ value: TV, _ reason: String, _ missing: String? = nil, assumed: Bool = false) {
        self.init(value: value, reason: reason, missing: missing, assumed: assumed)
    }
}

public enum UnknownCause: String, Codable, Sendable, Hashable {
    case missingInfo = "missing_info"
    case notFormalizable = "not_formalizable"
    case unreviewed = "unreviewed"
}

/// Ergebnis eines Kriteriums.
public struct CriterionResult: Sendable, Hashable {
    public var criterion: Criterion
    /// Kriterium aus Sicht der Eignung erfüllt? (Ausschluss bereits invertiert)
    public var met: TV
    public var unknownCause: UnknownCause?
    public var conditions: [CondResult]
    /// Ergebnis der prüfbaren Bedingungen allein (ohne nicht formalisierten Rest); `nil` bei formalizability = none
    public var core: TV?

    public init(criterion: Criterion, met: TV, unknownCause: UnknownCause?, conditions: [CondResult] = [], core: TV? = nil) {
        self.criterion = criterion
        self.met = met
        self.unknownCause = unknownCause
        self.conditions = conditions
        self.core = core
    }

    /// Fehlende Angaben (sortiert, ohne Duplikate) der unbekannten Bedingungen.
    public var missing: [String] {
        Py.sorted(Set(conditions.compactMap { c -> String? in
            guard let m = c.missing, !m.isEmpty, c.value == .unknown else { return nil }
            return m
        }))
    }
}

/// Status je Studie.
public enum MatchStatus: String, CaseIterable, Codable, Sendable, Hashable {
    case eligible
    case possiblyEligible = "possibly_eligible"
    case notEligible = "not_eligible"
    case diagnosisMismatch = "diagnosis_mismatch"
    case areaMismatch = "area_mismatch"

    /// Deutsche Anzeige (STATUS_DE in engine.py).
    public var labelDE: String {
        switch self {
        case .eligible: return "passend"
        case .possiblyEligible: return "möglicherweise passend"
        case .notEligible: return "nicht passend"
        case .diagnosisMismatch: return "Grunderkrankung passt wahrscheinlich nicht"
        case .areaMismatch: return "anderer Krankheitsbereich"
        }
    }

    /// Sortierreihenfolge (STATUS_ORDER)
    public var order: Int {
        switch self {
        case .eligible: return 0
        case .possiblyEligible: return 1
        case .notEligible: return 2
        case .diagnosisMismatch: return 3
        case .areaMismatch: return 4
        }
    }
}

/// Nächstes rekrutierendes Zentrum.
public struct NearestSite: Codable, Sendable, Hashable {
    public var facility: String
    public var city: String
    /// Luftlinie, gerundet (Python `round`, Gleichstand zur geraden Zahl)
    public var km: Int

    public init(facility: String, city: String, km: Int) {
        self.facility = facility
        self.city = city
        self.km = km
    }
}

/// Ergebnis für eine Studie.
public struct TrialMatch: Sendable, Hashable, Identifiable {
    public var nctId: String
    public var title: String
    public var status: MatchStatus
    /// Kohorten-ID aus dem Katalog
    public var cohort: String?
    /// Ausgewertete Kriterien (gemeinsame + die der gewählten Kohorte)
    public var results: [CriterionResult]
    public var nearestSite: NearestSite?
    public var relevanceNote: String?

    public var id: String { nctId }

    public init(nctId: String, title: String, status: MatchStatus, cohort: String?, results: [CriterionResult],
                nearestSite: NearestSite? = nil, relevanceNote: String? = nil) {
        self.nctId = nctId
        self.title = title
        self.status = status
        self.cohort = cohort
        self.results = results
        self.nearestSite = nearestSite
        self.relevanceNote = relevanceNote
    }

    /// Trifft die Diagnose-Regel (Einschluss, primary_diagnosis) das Profil im Kern positiv?
    public var diagnosisConfirmed: Bool {
        results.contains { $0.criterion.type == "inclusion" && $0.criterion.category == "primary_diagnosis" && $0.core == .true }
    }

    public func count(_ v: TV) -> Int {
        results.reduce(0) { $0 + ($1.met == v ? 1 : 0) }
    }
}
