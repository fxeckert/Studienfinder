#if canImport(FoundationEssentials)
import FoundationEssentials
#else
import Foundation
#endif
import StudienfinderCore

// Konformitätsläufer Python ↔ Swift: führt alle Fälle aus conformance/*.json aus (erzeugt mit
// `cd backend && uv run studienfinder conformance`) und vergleicht exakt – inklusive deutscher Begründungstexte.

public struct ConformanceFailure: Sendable {
    /// z. B. "match", "ranking", "criterion", "unit.icd_matches"
    public let category: String
    public let caseID: String
    public let diffs: [String]
}

public struct ConformanceCategoryResult: Sendable {
    public let name: String
    public internal(set) var total = 0
    public internal(set) var passed = 0
    public var failed: Int { total - passed }
}

public struct ConformanceReport: Sendable {
    public internal(set) var categories: [ConformanceCategoryResult] = []
    public internal(set) var failures: [ConformanceFailure] = []

    public init() {}

    public var total: Int { categories.reduce(0) { $0 + $1.total } }
    public var passed: Int { categories.reduce(0) { $0 + $1.passed } }
    public var allPassed: Bool { total > 0 && total == passed }

    public func failures(in categoryPrefix: String) -> [ConformanceFailure] {
        failures.filter { $0.category == categoryPrefix || $0.category.hasPrefix(categoryPrefix + ".") }
    }

    /// Lesbare Zusammenfassung mit den ersten Abweichungen.
    public func summary(maxFailures: Int = 10, maxDiffsPerCase: Int = 8) -> String {
        var lines: [String] = []
        let width = max(10, categories.map(\.name.count).max() ?? 10)
        for c in categories {
            let mark = c.passed == c.total ? "ok  " : "FAIL"
            lines.append("\(mark) \(c.name)\(String(repeating: " ", count: width - c.name.count))  \(c.passed)/\(c.total)")
        }
        let hundredths = total == 0 ? 0 : Int((Double(passed) / Double(total) * 10_000).rounded())
        let decimals = hundredths % 100 < 10 ? "0\(hundredths % 100)" : "\(hundredths % 100)"
        lines.append("Gesamt: \(passed)/\(total) Fälle bestanden (\(hundredths / 100).\(decimals) %)")
        if !failures.isEmpty {
            lines.append("")
            lines.append("Erste Abweichungen (\(min(maxFailures, failures.count)) von \(failures.count)):")
            for f in failures.prefix(maxFailures) {
                lines.append("✗ [\(f.category)] \(f.caseID)")
                for d in f.diffs.prefix(maxDiffsPerCase) { lines.append(d.split(separator: "\n", omittingEmptySubsequences: false).map { "    " + $0 }.joined(separator: "\n")) }
                if f.diffs.count > maxDiffsPerCase { lines.append("    … \(f.diffs.count - maxDiffsPerCase) weitere Unterschiede") }
            }
        }
        return lines.joined(separator: "\n")
    }
}

public enum ConformanceError: Error, CustomStringConvertible {
    case missingFile(String)
    case invalid(String)

    public var description: String {
        switch self {
        case .missingFile(let f): return "Datei fehlt: \(f)"
        case .invalid(let m): return "Ungültige Konformitätsdaten: \(m)"
        }
    }
}

public enum ConformanceRunner {
    // MARK: - Verzeichnis finden

    /// Sucht `conformance/` (mit match-cases.json) ab `start` aufwärts.
    public static func locateDirectory(from start: URL) -> URL? {
        var dir = start.standardizedFileURL
        for _ in 0..<12 {
            let candidate = dir.appendingPathComponent("conformance")
            if FileManager.default.fileExists(atPath: candidate.appendingPathComponent("match-cases.json").path) { return candidate }
            if dir.lastPathComponent == "conformance",
               FileManager.default.fileExists(atPath: dir.appendingPathComponent("match-cases.json").path) { return dir }
            let parent = dir.deletingLastPathComponent()
            if parent.path == dir.path { break }
            dir = parent
        }
        return nil
    }

    // MARK: - Gesamtlauf

    public static func run(directory: URL) throws -> ConformanceReport {
        try run(Context(directory: directory))
    }

    public static func run(_ ctx: Context) throws -> ConformanceReport {
        var report = ConformanceReport()
        try runMatchCases(ctx, &report)
        try runRankingCases(ctx, &report)
        try runCriterionCases(ctx, &report)
        try runUnitCases(ctx, &report)
        return report
    }

    /// Geladene Studien und Profile (gemeinsam genutzt).
    public final class Context: @unchecked Sendable {
        public let trials: [TrialEntry]
        public let trialsByID: [String: TrialEntry]
        private let load: (String) throws -> Data
        private var profiles: [String: Profile] = [:]

        /// - Parameter load: liefert den Inhalt einer Datei der Suite, z. B. `profiles/P1-nsclc-egfr.json`.
        ///   Im Browser gibt es keinen Ordner; dort liegen die Dateien im Speicher.
        public init(load: @escaping (String) throws -> Data) throws {
            self.load = load
            trials = try StudienfinderJSON.decodeTrials(from: load("trials.json"))
            trialsByID = Dictionary(trials.map { ($0.nctId, $0) }, uniquingKeysWith: { a, _ in a })
        }

        public convenience init(directory: URL) throws {
            try self.init { name in
                let url = directory.appendingPathComponent(name)
                guard let data = try? Data(contentsOf: url) else { throw ConformanceError.missingFile(url.path) }
                return data
            }
        }

        public func profile(_ id: String) throws -> Profile {
            if let p = profiles[id] { return p }
            let p = try StudienfinderJSON.decodeProfile(from: load("profiles/\(id).json"))
            profiles[id] = p
            return p
        }

        func data(_ name: String) throws -> Data { try load(name) }

        func loadJSON(_ name: String) throws -> JSONValue {
            try StudienfinderJSON.decoder().decode(JSONValue.self, from: load(name))
        }
    }

    public static func runMatchCases(_ ctx: Context, _ report: inout ConformanceReport) throws {
        guard let cases = try ctx.loadJSON("match-cases.json").arrayValue else {
            throw ConformanceError.invalid("match-cases.json ist keine Liste")
        }
        var cat = ConformanceCategoryResult(name: "match")
        for c in cases {
            guard let pid = c["profile"]?.stringValue, let nct = c["nct_id"]?.stringValue, let refS = c["ref_date"]?.stringValue,
                  let ref = CalendarDate(iso: refS), let expected = c["expected"] else {
                throw ConformanceError.invalid("match-case ohne profile/nct_id/ref_date/expected")
            }
            let downgrade = c["downgrade_unreviewed"]?.boolValue ?? true
            let caseID = "\(pid) × \(nct)\(downgrade ? "" : " (ohne Herabstufung)")"
            cat.total += 1
            guard let trial = ctx.trialsByID[nct] else {
                report.failures.append(ConformanceFailure(category: "match", caseID: caseID, diffs: ["Studie \(nct) fehlt in trials.json"]))
                continue
            }
            let profile = try ctx.profile(pid)
            let m = MatchingEngine.match(profile: profile, trial: trial, refDate: ref, downgradeUnreviewed: downgrade)
            var diffs: [String] = []
            JSONDiff.diff(expected: expected, actual: serialize(m), path: "", into: &diffs)
            if diffs.isEmpty { cat.passed += 1 } else { report.failures.append(ConformanceFailure(category: "match", caseID: caseID, diffs: diffs)) }
        }
        report.categories.append(cat)
    }

    // MARK: - ranking-cases.json

    public static func runRankingCases(_ ctx: Context, _ report: inout ConformanceReport) throws {
        guard let cases = try ctx.loadJSON("ranking-cases.json").arrayValue else {
            throw ConformanceError.invalid("ranking-cases.json ist keine Liste")
        }
        var cat = ConformanceCategoryResult(name: "ranking")
        for c in cases {
            guard let pid = c["profile"]?.stringValue, let refS = c["ref_date"]?.stringValue, let ref = CalendarDate(iso: refS),
                  let order = c["order"]?.arrayValue?.compactMap(\.stringValue) else {
                throw ConformanceError.invalid("ranking-case ohne profile/ref_date/order")
            }
            cat.total += 1
            let profile = try ctx.profile(pid)
            let ranked = MatchingEngine.rank(ctx.trials.map { MatchingEngine.match(profile: profile, trial: $0, refDate: ref) }).map(\.nctId)
            if ranked == order {
                cat.passed += 1
            } else {
                var diffs: [String] = []
                for i in 0..<max(ranked.count, order.count) {
                    let e = i < order.count ? order[i] : "–", a = i < ranked.count ? ranked[i] : "–"
                    if e != a { diffs.append("Platz \(i + 1): erwartet \(e), erhalten \(a)") }
                }
                report.failures.append(ConformanceFailure(category: "ranking", caseID: pid, diffs: diffs))
            }
        }
        report.categories.append(cat)
    }

    // MARK: - criterion-cases.json

    struct CriterionCase: Decodable {
        let profile: Profile
        let refDate: String
        let downgradeUnreviewed: Bool
        let criterion: Criterion
        enum CodingKeys: String, CodingKey {
            case profile, criterion
            case refDate = "ref_date"
            case downgradeUnreviewed = "downgrade_unreviewed"
        }
    }

    public static func runCriterionCases(_ ctx: Context, _ report: inout ConformanceReport) throws {
        let data = try ctx.data("criterion-cases.json")
        let typed = try StudienfinderJSON.decoder().decode([CriterionCase].self, from: data)
        guard let raw = try StudienfinderJSON.decoder().decode(JSONValue.self, from: data).arrayValue, raw.count == typed.count else {
            throw ConformanceError.invalid("criterion-cases.json")
        }
        var cat = ConformanceCategoryResult(name: "criterion")
        for (i, c) in typed.enumerated() {
            cat.total += 1
            guard let ref = CalendarDate(iso: c.refDate), let expected = raw[i]["expected"] else {
                throw ConformanceError.invalid("criterion-case \(i)")
            }
            let r = MatchingEngine.evaluate(criterion: c.criterion, profile: c.profile, refDate: ref, downgradeUnreviewed: c.downgradeUnreviewed)
            var diffs: [String] = []
            JSONDiff.diff(expected: expected, actual: serialize(r), path: "", into: &diffs)
            if diffs.isEmpty {
                cat.passed += 1
            } else {
                let kinds = c.criterion.conditions.map(\.kind).joined(separator: ",")
                report.failures.append(ConformanceFailure(category: "criterion",
                                                          caseID: "#\(i) \(c.profile.id) \(c.criterion.type) [\(kinds)]", diffs: diffs))
            }
        }
        report.categories.append(cat)
    }

    // MARK: - unit-cases.json

    public static func runUnitCases(_ ctx: Context, _ report: inout ConformanceReport) throws {
        let u = try ctx.loadJSON("unit-cases.json")
        guard case .object = u else { throw ConformanceError.invalid("unit-cases.json ist kein Objekt") }
        func list(_ key: String) throws -> [JSONValue] {
            guard let l = u[key]?.arrayValue else { throw ConformanceError.invalid("unit-cases.\(key)") }
            return l
        }
        func check(_ name: String, _ cases: [JSONValue], _ body: (JSONValue) -> (id: String, expected: String, actual: String)) {
            var cat = ConformanceCategoryResult(name: "unit.\(name)")
            for c in cases {
                cat.total += 1
                let r = body(c)
                if r.expected == r.actual {
                    cat.passed += 1
                } else {
                    report.failures.append(ConformanceFailure(category: "unit.\(name)", caseID: r.id,
                                                              diffs: ["erwartet: \(r.expected)\nerhalten: \(r.actual)"]))
                }
            }
            report.categories.append(cat)
        }
        func s(_ v: JSONValue?) -> String { v?.stringValue ?? "" }
        func strs(_ v: JSONValue?) -> [String] { v?.arrayValue?.compactMap(\.stringValue) ?? [] }
        func show(_ xs: [String]) -> String { "[" + xs.map { "\"\($0)\"" }.joined(separator: ", ") + "]" }
        func sortedPy(_ xs: Set<String>) -> [String] { xs.sorted { $0.unicodeScalars.lexicographicallyPrecedes($1.unicodeScalars) } }
        func bool(_ v: JSONValue?) -> String { v?.boolValue.map { $0 ? "True" : "False" } ?? "?" }

        check("icd_matches", try list("icd_matches")) { c in
            ("\(s(c["criterion"])) ~ \(s(c["profile"]))", bool(c["result"]),
             MatchingEngine.icdMatches(s(c["criterion"]), s(c["profile"])) ? "True" : "False")
        }
        check("is_secondary_neoplasm", try list("is_secondary_neoplasm")) { c in
            (s(c["code"]), bool(c["result"]), MatchingEngine.isSecondaryNeoplasm(s(c["code"])) ? "True" : "False")
        }
        check("stage_matches", try list("stage_matches")) { c in
            ("\(s(c["criterion"])) ~ \(s(c["profile"]))", bool(c["result"]),
             MatchingEngine.stageMatches(s(c["criterion"]), s(c["profile"])) ? "True" : "False")
        }
        check("variant_satisfies", try list("variant_satisfies")) { c in
            ("\(s(c["marker"])) \(show(strs(c["alts"]))) vs \"\(s(c["profile_variant"]))\"", s(c["result"]),
             MatchingEngine.variantSatisfies(marker: s(c["marker"]), alternatives: strs(c["alts"]), profileVariant: s(c["profile_variant"])).rawValue)
        }
        check("classes_from_atc", try list("classes_from_atc")) { c in
            (s(c["atc"]), show(strs(c["classes"])), show(sortedPy(Terminology.classesFromATC([s(c["atc"])]))))
        }
        check("therapy_class_closure", try list("therapy_class_closure")) { c in
            (show(strs(c["classes"])), show(strs(c["closure"])), show(sortedPy(Terminology.therapyClassClosure(Set(strs(c["classes"]))))))
        }
        check("normalize_marker", try list("normalize_marker")) { c in
            (s(c["marker"]), s(c["normalized"]), Terminology.normalizeMarker(s(c["marker"])))
        }
        check("to_canonical", try list("to_canonical")) { c in
            let value = c["value"]?.doubleValue ?? .nan
            let unit = c["unit"]?.stringValue
            let expected: String
            switch c["result"] {
            case .number(let n): expected = "\(n)"
            case .string(let str): expected = str
            default: expected = "None"
            }
            let actual = Terminology.toCanonical(s(c["analyte"]), value, unit).map { "\($0)" } ?? "None"
            return ("\(s(c["analyte"])) \(value) \(unit ?? "None")", expected, actual)
        }
        check("normalize_unit", try list("normalize_unit")) { c in
            (s(c["unit"]), c["normalized"]?.stringValue ?? "None", Terminology.normalizeUnit(c["unit"]?.stringValue) ?? "None")
        }
        check("setting_groups", try list("setting_groups")) { c in
            ("\"\(s(c["text"]))\"", show(strs(c["groups"])), show(sortedPy(MatchingEngine.settingGroups(s(c["text"])))))
        }
        check("parse_date", try list("parse_date")) { c in
            ("\"\(s(c["text"]))\"", c["result"]?.stringValue ?? "None", MatchingEngine.parseDate(s(c["text"]))?.iso ?? "None")
        }
        check("icd_areas", try list("icd_areas")) { c in
            (s(c["code"]), show(strs(c["areas"])), show(sortedPy(MatchingEngine.icdAreas(s(c["code"])))))
        }

        // Kleene-Logik
        guard let k = u["kleene"] else { throw ConformanceError.invalid("unit-cases.kleene") }
        func tv(_ v: JSONValue?) -> TV { TV(rawValue: s(v)) ?? .unknown }
        var kleene: [JSONValue] = []
        for c in k["not"]?.arrayValue ?? [] { kleene.append(.object(["op": .string("not"), "a": c["a"] ?? .null, "result": c["result"] ?? .null])) }
        for op in ["and", "or"] {
            for c in k[op]?.arrayValue ?? [] {
                kleene.append(.object(["op": .string(op), "a": c["a"] ?? .null, "b": c["b"] ?? .null, "result": c["result"] ?? .null]))
            }
        }
        if let e = k["empty"] {
            kleene.append(.object(["op": .string("and"), "empty": .bool(true), "result": e["and"] ?? .null]))
            kleene.append(.object(["op": .string("or"), "empty": .bool(true), "result": e["or"] ?? .null]))
        }
        check("kleene", kleene) { c in
            let op = s(c["op"])
            let args: [TV] = c["empty"] != nil ? [] : (op == "not" ? [tv(c["a"])] : [tv(c["a"]), tv(c["b"])])
            let r: TV = op == "not" ? Kleene.not(args[0]) : op == "and" ? Kleene.and(args) : Kleene.or(args)
            return ("\(op)(\(args.map(\.rawValue).joined(separator: ", ")))", s(c["result"]), r.rawValue)
        }
    }

    // MARK: - Serialisierung (wie conformance.py)

    public static func serialize(_ r: CondResult) -> JSONValue {
        .object(["value": .string(r.value.rawValue), "reason": .string(r.reason),
                 "missing": r.missing.map { .string($0) } ?? .null, "assumed": .bool(r.assumed)])
    }

    public static func serialize(_ r: CriterionResult) -> JSONValue {
        .object(["id": .string(r.criterion.id), "met": .string(r.met.rawValue),
                 "unknown_cause": r.unknownCause.map { .string($0.rawValue) } ?? .null,
                 "core": r.core.map { .string($0.rawValue) } ?? .null,
                 "conditions": .array(r.conditions.map(serialize))])
    }

    public static func serialize(_ m: TrialMatch) -> JSONValue {
        let site: JSONValue = m.nearestSite.map {
            .object(["facility": .string($0.facility), "city": .string($0.city), "km": .number(Double($0.km))])
        } ?? .null
        return .object(["nct_id": .string(m.nctId), "status": .string(m.status.rawValue), "cohort": m.cohort.map { .string($0) } ?? .null,
                        "relevance_note": m.relevanceNote.map { .string($0) } ?? .null, "nearest_site": site,
                        "diagnosis_confirmed": .bool(m.diagnosisConfirmed), "results": .array(m.results.map(serialize))])
    }
}

// MARK: - JSON-Vergleich

#if !canImport(FoundationEssentials)
extension JSONValue {
    /// Aus `JSONSerialization`-Objekten (NSNumber-Wahrheitswerte werden erkannt).
    public init(jsonObject any: Any) {
        switch any {
        case is NSNull: self = .null
        case let s as String: self = .string(s)
        case let n as NSNumber:
            if CFGetTypeID(n) == CFBooleanGetTypeID() { self = .bool(n.boolValue) } else { self = .number(n.doubleValue) }
        case let a as [Any]: self = .array(a.map { JSONValue(jsonObject: $0) })
        case let d as [String: Any]: self = .object(d.mapValues { JSONValue(jsonObject: $0) })
        default: self = .string("\(any)")
        }
    }
}
#endif

enum JSONDiff {
    static func render(_ v: JSONValue) -> String {
        switch v {
        case .null: return "null"
        case .bool(let b): return b ? "true" : "false"
        case .number(let d): return d.rounded() == d && abs(d) < 1e15 ? String(Int64(d)) : String(d)
        case .string(let s): return "\"\(s)\""
        case .array(let a): return "[" + a.map(render).joined(separator: ", ") + "]"
        case .object(let o): return "{" + o.keys.sorted().map { "\"\($0)\": \(render(o[$0]!))" }.joined(separator: ", ") + "}"
        }
    }

    static func diff(expected: JSONValue, actual: JSONValue, path: String, into diffs: inout [String], limit: Int = 50) {
        guard diffs.count < limit else { return }
        switch (expected, actual) {
        case (.object(let e), .object(let a)):
            for key in Set(e.keys).union(a.keys).sorted() {
                let p = path.isEmpty ? key : "\(path).\(key)"
                switch (e[key], a[key]) {
                case let (ev?, av?): diff(expected: ev, actual: av, path: p, into: &diffs, limit: limit)
                case let (ev?, nil): diffs.append("\(p): fehlt (erwartet \(render(ev)))")
                case let (nil, av?): diffs.append("\(p): unerwartet \(render(av))")
                default: break
                }
            }
        case (.array(let e), .array(let a)):
            if e.count != a.count {
                diffs.append("\(path): \(e.count) Einträge erwartet, \(a.count) erhalten\n  erwartet: \(ids(e))\n  erhalten: \(ids(a))")
                return
            }
            for i in e.indices {
                var label = "\(path)[\(i)]"
                if case .string(let id)? = e[i]["id"] { label += "(\(id))" }
                diff(expected: e[i], actual: a[i], path: label, into: &diffs, limit: limit)
            }
        case (.number(let e), .number(let a)):
            if e != a { diffs.append("\(path)\n  erwartet: \(render(expected))\n  erhalten: \(render(actual))") }
        default:
            if expected != actual { diffs.append("\(path)\n  erwartet: \(render(expected))\n  erhalten: \(render(actual))") }
        }
    }

    private static func ids(_ a: [JSONValue]) -> String {
        a.map { v in v["id"].flatMap(\.stringValue) ?? render(v) }.joined(separator: ", ")
    }
}
