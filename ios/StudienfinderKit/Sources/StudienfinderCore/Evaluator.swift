#if canImport(FoundationEssentials)
import FoundationEssentials
#else
import Foundation
#endif

/// Fehlendes oder unbrauchbares Feld in einer Bedingung – genau dort, wo die Python-Referenz mit
/// KeyError/TypeError abbrechen würde. Swift wertet die Bedingung dann als UNBEKANNT.
struct MalformedCondition: Error {
    let detail: String
}

@inline(__always)
private func req<T>(_ v: T?, _ field: String) throws -> T {
    guard let v else { throw MalformedCondition(detail: field) }
    return v
}

/// Python `d.get(key, default)` für einen String, der ausgegeben wird: explizites `null` → „None“.
@inline(__always)
private func pyGet(_ v: String?, _ key: String, _ st: JSONKeyState, _ fallback: String) -> String {
    v ?? (st.nulls.contains(key) ? "None" : fallback)
}

/// Wertet Bedingungen und Kriterien gegen ein Profil aus (Portierung der Klasse `Evaluator` aus engine.py).
struct Evaluator {
    let p: Profile
    let ref: CalendarDate
    let refOrd: Int
    let maxObsAgeDays = 180
    let downgradeUnreviewed: Bool
    let completeConditions: Bool
    let completeTherapies: Bool

    // Vorberechnet pro Profil
    private let therapySubstances: [Set<String>]
    private let therapyATCs: [[String]]
    private let therapyClassSets: [Set<String>]
    private let biomarkerKeys: [String]
    private let scoresByDate: [ProfileScore]
    /// Codes je Profildiagnose (parallel zu `p.conditions`)
    private let conditionCodes: [EngineFn.NormalizedCodes]
    /// `profile_areas(profile)` – hängt nur vom Profil ab
    let profileAreas: Set<String>?

    init(profile: Profile, refDate: CalendarDate, downgradeUnreviewed: Bool = true) {
        p = profile
        ref = refDate
        refOrd = refDate.ordinal
        self.downgradeUnreviewed = downgradeUnreviewed
        completeConditions = profile.completeness?.conditions ?? false
        completeTherapies = profile.completeness?.therapies ?? false
        therapySubstances = profile.therapies.map { Set($0.substances.map(Py.lower)) }
        let atcs = profile.therapies.map { $0.atcCodes.map(Py.upper) }
        therapyATCs = atcs
        therapyClassSets = zip(profile.therapies, atcs).map { t, a in
            Terminology.therapyClassClosure(Set(t.therapyClasses)).union(Terminology.classesFromATC(a))
        }
        biomarkerKeys = profile.biomarkers.map { Terminology.normalizeMarker($0.marker) }
        scoresByDate = Evaluator.sortedByDateDescending(profile.scores) { $0.date ?? "" }
        conditionCodes = profile.conditions.map { EngineFn.NormalizedCodes($0.codes) }
        profileAreas = EngineFn.profileAreas(profile)
    }

    /// Python `sorted(xs, key=date, reverse=True)` – stabil, Gleichstand behält die Originalreihenfolge.
    static func sortedByDateDescending<T>(_ xs: [T], _ key: (T) -> String) -> [T] {
        let keyed = xs.enumerated().map { (i: $0.offset, k: key($0.element), v: $0.element) }
        return keyed.sorted { a, b in
            if Py.less(b.k, a.k) { return true }
            if Py.less(a.k, b.k) { return false }
            return a.i < b.i
        }.map(\.v)
    }

    @inline(__always)
    private func daysSince(_ d: CalendarDate) -> Int { refOrd - d.ordinal }

    // MARK: - Einstieg

    func condition(_ c: Condition) -> CondResult {
        let label = c.label ?? c.kind
        if !c.decodingIssues.isEmpty {
            return CondResult(.unknown, "„\(label)“: Bedingung fehlerhaft codiert – nicht automatisch prüfbar")
        }
        var r: CondResult
        do {
            switch c.kind {
            case "age": r = try age(c)
            case "sex": r = try sex(c)
            case "condition": r = try conditionKind(c)
            case "stage": r = try stage(c)
            case "disease_status": r = try diseaseStatus(c)
            case "biomarker": r = try biomarker(c)
            case "observation": r = try observation(c)
            case "score": r = try score(c)
            case "therapy": r = try therapy(c)
            case "reproductive_status": r = try reproductiveStatus(c)
            default:
                return CondResult(.unknown, "„\(label)“: Bedingungsart „\(c.kind)“ nicht automatisch prüfbar")
            }
        } catch {
            return CondResult(.unknown, "„\(label)“: Bedingung unvollständig – nicht automatisch prüfbar")
        }
        if c.negated == true {
            r = CondResult(r.value.negated, "NICHT[\(r.reason)]", r.missing, assumed: r.assumed)
        }
        return r
    }

    // MARK: - Hilfen

    private func compare(_ op: String?, _ x: Double, _ v: Double?, _ vh: Double?) throws -> Bool {
        let op = try req(op, "comparator")
        let v = try req(v, "value")
        return try req(EngineFn.compare(op, x, v, vh), "comparator")
    }

    /// `fmt_threshold(c, unit)`
    private func fmtThreshold(_ c: Condition, _ unitOverride: String? = nil) throws -> String {
        let unit = unitOverride ?? (c.unit ?? "")
        let op = try req(c.comparator, "comparator")
        let v = try req(c.value, "value")
        if op == "between" {
            let vh = try req(c.valueHigh, "value_high")
            return Py.strip("\(Py.g(v))–\(Py.g(vh)) \(unit)")
        }
        let sym = try req(EngineFn.opDE[op], "comparator")
        return Py.strip("\(sym) \(Py.g(v)) \(unit)")
    }

    private func windowDays(_ tw: TimeWindow) throws -> Double {
        if try req(tw.relation, "time_window.relation") == "at_screening" { return Double(EngineFn.atScreeningDays) }
        let amount = try req(tw.amount, "time_window.amount")
        let factor: Double
        switch try req(tw.unit, "time_window.unit") {
        case "days": factor = 1
        case "weeks": factor = 7
        case "months": factor = 30.44
        case "years": factor = 365.25
        default: throw MalformedCondition(detail: "time_window.unit")
        }
        return amount * factor
    }

    /// „4 Wochen“, „1 Monat“
    private func fmtWindow(_ tw: TimeWindow) throws -> String {
        if try req(tw.relation, "time_window.relation") == "at_screening" { return "\(EngineFn.atScreeningDays) Tagen (Screening)" }
        let (one, many): (String, String)
        switch try req(tw.unit, "time_window.unit") {
        case "days": (one, many) = ("Tag", "Tagen")
        case "weeks": (one, many) = ("Woche", "Wochen")
        case "months": (one, many) = ("Monat", "Monaten")
        case "years": (one, many) = ("Jahr", "Jahren")
        default: throw MalformedCondition(detail: "time_window.unit")
        }
        let amount = try req(tw.amount, "time_window.amount")
        return "\(Py.g(amount)) \(amount == 1 ? one : many)"
    }

    /// Python: `c.get("time_window")` truthy
    private func timeWindow(_ c: Condition) -> TimeWindow? {
        guard let tw = c.timeWindow, !tw.isEmptyObject else { return nil }
        return tw
    }

    // MARK: - age, sex

    private func age(_ c: Condition) throws -> CondResult {
        guard let bd = EngineFn.parseDate(p.birthDate) else {
            return CondResult(.unknown, "Geburtsdatum fehlt", "Geburtsdatum")
        }
        let unitCode = try req(c.unit, "unit")
        let years = Double(daysSince(bd)) / 365.25
        let age = years * (unitCode == "months" ? 12 : 1)
        let ok = try compare(c.comparator, age, c.value, c.valueHigh)
        let unit = unitCode == "months" ? "Monate" : "Jahre"
        return CondResult(ok ? .true : .false, "Alter \(Py.f0(age)) \(unit), gefordert \(try fmtThreshold(c, unit))")
    }

    private func sex(_ c: Condition) throws -> CondResult {
        guard let sex = p.sex, !sex.isEmpty else {
            return CondResult(.unknown, "Geschlecht fehlt", "Geschlecht")
        }
        let values = try req(c.values, "values")
        return CondResult(values.contains(sex) ? .true : .false, "Geschlecht \(sex)")
    }

    // MARK: - condition

    private func conditionKind(_ c: Condition) throws -> CondResult {
        // Python: c.get("label", "Diagnose") – explizites null bleibt None
        let labelValue: String? = c.label ?? (c.jsonKeys.nulls.contains("label") ? nil : "Diagnose")
        let label = Py.str(labelValue)
        let inc = c.histologyInclude ?? [], exc = c.histologyExclude ?? []
        guard let codes = c.codes, !codes.isEmpty else {
            if !inc.isEmpty || !exc.isEmpty { return histologyOnly(label, inc, exc) }
            return CondResult(.unknown, "„\(label)“ ohne Codierung – nicht automatisch prüfbar")
        }
        var hits: [(v: TV, pc: ProfileCondition)] = []
        var comparable = false
        var histologyMismatch = false
        let otherMalignancy = c.otherMalignancy ?? false
        let critCodes = EngineFn.NormalizedCodes(codes)
        for (pc, pcCodes) in zip(p.conditions, conditionCodes) {
            if otherMalignancy && belongsToPrimary(pc) { continue }
            guard let m = EngineFn.diseaseCodeMatch(critCodes, pcCodes) else { continue }
            comparable = true
            if m == .false { continue }
            if pc.verification == "refuted" {
                hits.append((.false, pc))
                continue
            }
            let statusOK = clinicalStatusOK(try req(c.clinicalStatus, "clinical_status"), pc)
            let twOK: TV
            if let tw = timeWindow(c) { twOK = try conditionTimeOK(tw, pc) } else { twOK = .true }
            let histOK = EngineFn.histologyCheck(inc, exc, pc.histology)
            histologyMismatch = histologyMismatch || histOK == .false
            hits.append((Kleene.and([m, statusOK, twOK, histOK]), pc))
        }
        if let pos = hits.first(where: { $0.v == .true }) {
            return CondResult(.true, "„\(label)“: im Profil (\(pyGet(pos.pc.label, "label", pos.pc.jsonKeys, "")))")
        }
        if let unk = hits.first(where: { $0.v == .unknown }) {
            let pc = unk.pc
            let pcLabel = pyGet(pc.label, "label", pc.jsonKeys, "")
            if (!inc.isEmpty || !exc.isEmpty) && EngineFn.histologyCheck(inc, exc, pc.histology) == .unknown {
                return CondResult(.unknown, "„\(label)“: Gewebeart bei „\(pcLabel)“ nicht angegeben oder nicht eindeutig",
                                  "Gewebeart (Histologie)")
            }
            return CondResult(.unknown, "„\(label)“: Profileintrag „\(pcLabel)“ passt evtl. (Details prüfen)",
                              "Details zu \(pyGet(pc.label, "label", pc.jsonKeys, "Diagnose"))")
        }
        if hits.contains(where: { $0.pc.verification == "refuted" }) {
            return CondResult(.false, "„\(label)“: laut Profil ausgeschlossen")
        }
        if !hits.isEmpty && histologyMismatch {
            let h0 = hits[0].pc.histology
            let key = Py.truthy(h0) ? h0! : ""
            let hist = Terminology.histologyDE[key] ?? Py.str(h0)
            return CondResult(.false, "„\(label)“: Gewebeart \(hist) passt nicht")
        }
        if !hits.isEmpty {
            return CondResult(.false, "„\(label)“: im Profil, aber Status/Zeitraum passt nicht")
        }
        if !comparable && !p.conditions.isEmpty {
            let systems = Py.sorted(Set(codes.map(\.system))).joined(separator: ", ")
            return CondResult(.unknown, "„\(label)“: nur als \(systems) codiert – mit Profil nicht vergleichbar")
        }
        if completeConditions {
            return CondResult(.false, "„\(label)“: nicht im Profil (Diagnosen als vollständig bestätigt)", assumed: true)
        }
        return CondResult(.unknown, "„\(label)“: keine Angabe", labelValue)
    }

    /// Bedingung schränkt nur die Gewebeart der Grunderkrankung ein.
    private func histologyOnly(_ label: String, _ inc: [String], _ exc: [String]) -> CondResult {
        guard let pc = primaryConditions().first else {
            return CondResult(.unknown, "„\(label)“: Grunderkrankung nicht im Profil", "Grunderkrankung")
        }
        let v = EngineFn.histologyCheck(inc, exc, pc.histology)
        let want = !inc.isEmpty ? EngineFn.fmtHistology(inc) : "nicht " + EngineFn.fmtHistology(exc)
        if v == .unknown {
            let missing: String? = (!Py.truthy(pc.histology) || pc.histology == "other") ? "Gewebeart (Histologie)" : nil
            return CondResult(.unknown, "„\(label)“: Gewebeart \(missing != nil ? "fehlt" : "nicht eindeutig zuordenbar") (gefordert \(want))",
                              missing)
        }
        let h = pc.histology ?? ""
        let hist = Terminology.histologyDE[h] ?? h
        return CondResult(v, "Gewebeart \(hist), gefordert \(want)")
    }

    private func belongsToPrimary(_ pc: ProfileCondition) -> Bool {
        if pc.primary == true { return true }
        return pc.codes.contains { $0.system == "ICD-10-GM" && EngineFn.isSecondaryNeoplasm($0.code) }
    }

    private func clinicalStatusOK(_ wanted: String, _ pc: ProfileCondition) -> TV {
        if wanted == "any" { return .true }
        guard let status = pc.clinicalStatus, !status.isEmpty else { return .unknown }
        if wanted == "active" { return status == "active" ? .true : .false }
        return ["resolved", "remission", "inactive"].contains(status) ? .true : .false
    }

    private func conditionTimeOK(_ tw: TimeWindow, _ pc: ProfileCondition) throws -> TV {
        let refDay = pc.clinicalStatus == "resolved" ? EngineFn.parseDate(pc.abatementDate) : nil
        let onset = EngineFn.parseDate(pc.onsetDate)
        guard let anchor = refDay ?? onset else { return .unknown }
        let days = daysSince(anchor)
        let relation = try req(tw.relation, "time_window.relation")
        if relation == "at_screening" {
            guard let onset else { return .unknown }
            return daysSince(onset) <= EngineFn.atScreeningDays ? .true : .false
        }
        if relation == "within_past" {
            if pc.clinicalStatus == "active" && !Py.truthy(pc.abatementDate) { return .true }
            return Double(days) <= (try windowDays(tw)) ? .true : .false
        }
        if let onset { return Double(daysSince(onset)) >= (try windowDays(tw)) ? .true : .false }
        // Beginn unbekannt, Erkrankung abgeschlossen: Ende vor dem Fenster belegt, dass auch der Beginn davor lag
        return Double(days) >= (try windowDays(tw)) ? .true : .unknown
    }

    private func primaryConditions() -> [ProfileCondition] {
        let prim = p.conditions.filter { $0.primary == true }
        if !prim.isEmpty { return prim }
        if let first = p.conditions.first(where: { $0.clinicalStatus == "active" }) { return [first] }
        return []
    }

    // MARK: - stage, disease_status

    private func stage(_ c: Condition) throws -> CondResult {
        let system = try req(c.system, "system")
        for pc in primaryConditions() {
            for st in pc.stages ?? [] where st.system == system {
                let values = try req(c.values, "values")
                let ok = values.contains { EngineFn.stageMatches($0, st.value) }
                return CondResult(ok ? .true : .false, "Stadium \(st.value) (\(system)), gefordert \(values.joined(separator: "/"))")
            }
        }
        return CondResult(.unknown, "Stadium nach \(system) nicht im Profil", "Stadium (\(system))")
    }

    private func diseaseStatus(_ c: Condition) throws -> CondResult {
        let status = try req(c.status, "status")
        let name = Terminology.diseaseStatusDE[status] ?? status
        for pc in primaryConditions() {
            let ds = pc.diseaseStatus ?? [:]
            if status == "advanced" && (ds["metastatic"] == true || ds["locally_advanced"] == true) {
                return CondResult(.true, "\(name): ja")
            }
            if pc.diseaseStatusHasKey(status) {
                let v = ds[status] ?? false
                return CondResult(v ? .true : .false, "\(name): \(v ? "ja" : "nein")")
            }
            if (status == "metastatic" || status == "advanced")
                && (pc.stages ?? []).contains(where: { $0.system == "UICC_AJCC" && EngineFn.romanPart($0.value) == "IV" }) {
                return CondResult(.true, "\(name): abgeleitet aus Stadium IV")
            }
            if status == "advanced" && ds["metastatic"] == false && ds["locally_advanced"] == false {
                return CondResult(.false, "\(name): nein")
            }
        }
        return CondResult(.unknown, "\(name): keine Angabe", name)
    }

    // MARK: - biomarker

    private func biomarker(_ c: Condition) throws -> CondResult {
        let markerRaw = try req(c.marker, "marker")
        let marker = Terminology.normalizeMarker(markerRaw)
        let label = Py.truthy(c.label) ? c.label! : markerRaw
        let biomarkers = p.biomarkers
        if marker == "HR" {  // Hormonrezeptor = ER oder PR
            let er = biomarkers.indices.first { biomarkerKeys[$0] == "ER" }.map { biomarkers[$0] }
            let pr = biomarkers.indices.first { biomarkerKeys[$0] == "PR" }.map { biomarkers[$0] }
            let both = [er, pr].compactMap { $0 }
            let pos = both.filter { ["positive", "low", "overexpressed"].contains($0.result) }
            let neg = both.filter { $0.result == "negative" }
            let want = try req(c.result, "result")
            if want == "positive" {
                if !pos.isEmpty { return CondResult(.true, "Hormonrezeptor positiv (ER/PR)") }
                if neg.count == 2 { return CondResult(.false, "Hormonrezeptor negativ (ER und PR)") }
            } else if want == "negative" {
                if !pos.isEmpty { return CondResult(.false, "Hormonrezeptor positiv (ER/PR)") }
                if neg.count == 2 { return CondResult(.true, "Hormonrezeptor negativ (ER und PR)") }
            }
            return CondResult(.unknown, "Hormonrezeptorstatus unvollständig", "Hormonrezeptorstatus (ER/PR)")
        }
        guard let idx = biomarkers.indices.first(where: { biomarkerKeys[$0] == marker }) else {
            return CondResult(.unknown, "\(label): nicht getestet/keine Angabe", "Biomarker \(markerRaw)")
        }
        let b = biomarkers[idx]
        let want = try req(c.result, "result")
        if marker == "HER2" && b.result == "low" && ["positive", "amplified", "overexpressed"].contains(want) {
            return CondResult(.false, "\(label): HER2-low gilt nicht als HER2-positiv")
        }
        if (Terminology.biomarkerResultContradicts[want] ?? []).contains(b.result) {
            return CondResult(.false, "\(label): Befund „\(b.result)“, gefordert „\(want)“")
        }
        if !(Terminology.biomarkerResultSatisfies[want] ?? [want]).contains(b.result) {
            return CondResult(.unknown, "\(label): Befund „\(b.result)“ nicht eindeutig vergleichbar mit „\(want)“",
                              "Biomarker \(markerRaw) (Detailbefund)")
        }
        if let variant = c.variant, !variant.isEmpty {
            let alts = EngineFn.variantAlternatives(variant)
            let pv = Py.lower(b.variant ?? "")
            let v = EngineFn.variantSatisfies(marker, alts, pv)
            if v == .unknown {
                if pv.isEmpty {
                    return CondResult(.unknown, "\(label): Variante nicht angegeben (gefordert \(variant))", "Variante \(markerRaw)")
                }
                return CondResult(.unknown, "\(label): Variante \(Py.str(b.variant)) – ob „\(variant)“ zutrifft, ist nicht automatisch entscheidbar")
            }
            if v == .false {
                return CondResult(.false, "\(label): Variante \(Py.str(b.variant)), gefordert \(variant)")
            }
        }
        if let comparator = c.comparator, !comparator.isEmpty {
            guard let bv = b.value else {
                return CondResult(.unknown, "\(label): Messwert fehlt", "Messwert \(markerRaw)")
            }
            if (Terminology.normalizeUnit(b.unit) ?? "") != (Terminology.normalizeUnit(c.unit) ?? "") {
                return CondResult(.unknown, "\(label): Einheit \(Py.str(b.unit)) ≠ \(Py.str(c.unit))", "Messwert \(markerRaw) (\(Py.str(c.unit)))")
            }
            let ok = try compare(comparator, bv, c.value, c.valueHigh)
            return CondResult(ok ? .true : .false, "\(label): \(Py.g(bv)) \(b.unit ?? ""), gefordert \(try fmtThreshold(c))")
        }
        let variantNote = Py.truthy(b.variant) ? " (\(b.variant!))" : ""
        return CondResult(.true, "\(label): \(b.result)\(variantNote)")
    }

    // MARK: - observation

    private func observation(_ c: Condition) throws -> CondResult {
        var key = try req(c.analyte, "analyte")
        if key == "other", let loinc = c.loinc, !loinc.isEmpty {
            key = Terminology.loincToAnalyte[loinc] ?? "other"
        }
        let label = Py.truthy(c.label) ? c.label! : key
        if key == "other" {
            return CondResult(.unknown, "\(label): Messgröße nicht im Katalog")
        }
        let candidates = p.observations.filter { $0.analyte == key || Terminology.loincToAnalyte[$0.loinc ?? ""] == key }
        let obs = Evaluator.sortedByDateDescending(candidates) { $0.date ?? "" }
        let name = Terminology.analytes[key]?.labelDE ?? label
        guard let o = obs.first else {
            return CondResult(.unknown, "\(name): kein Wert im Profil", "\(name) (\(try fmtThreshold(c)))")
        }
        if let d = EngineFn.parseDate(o.date), daysSince(d) > maxObsAgeDays {
            return CondResult(.unknown, "\(name): letzter Wert vom \(d.iso) ist veraltet", "\(name) (aktueller Wert)")
        }
        let unit = try req(c.unit, "unit")
        if unit == "xULN" || unit == "xLLN" {
            let refValue = unit == "xULN" ? o.refHigh : o.refLow
            let tag = unit == "xULN" ? "ONG" : "UNG"
            guard let r = refValue, r != 0 else {
                return CondResult(.unknown, "\(name): Normgrenze fehlt für Vergleich \(try fmtThreshold(c))", "Normbereich \(name)")
            }
            let ratio = o.value / r
            let ok = try compare(c.comparator, ratio, c.value, c.valueHigh)
            return CondResult(ok ? .true : .false,
                              "\(name): \(Py.g(o.value)) \(pyGet(o.unit, "unit", o.jsonKeys, "")) = \(Py.f2(ratio))×\(tag), gefordert \(try fmtThreshold(c, "× " + tag))")
        }
        let critV = Terminology.toCanonical(key, try req(c.value, "value"), unit)
        let critVH = c.valueHigh.flatMap { Terminology.toCanonical(key, $0, unit) }
        let profV = Terminology.toCanonical(key, o.value, o.unit)
        guard let cv = critV, let pv = profV else {
            return CondResult(.unknown, "\(name): Einheiten nicht umrechenbar (\(Py.str(o.unit)) vs. \(unit))", "\(name) in \(unit)")
        }
        let ok = try compare(c.comparator, pv, cv, critVH)
        return CondResult(ok ? .true : .false, "\(name): \(Py.g(o.value)) \(pyGet(o.unit, "unit", o.jsonKeys, "")), gefordert \(try fmtThreshold(c))")
    }

    // MARK: - score

    private func score(_ c: Condition) throws -> CondResult {
        let scale = try req(c.scale, "scale")
        let label = Py.truthy(c.label) ? c.label! : scale
        if let s = scoresByDate.first(where: { $0.scale == scale }) {
            let ok = try compare(c.comparator, s.value, c.value, c.valueHigh)
            return CondResult(ok ? .true : .false, "\(scale) \(Py.g(s.value)), gefordert \(try fmtThreshold(c, ""))")
        }
        if scale == "ECOG" || scale == "KARNOFSKY" {
            let other = scale == "ECOG" ? "KARNOFSKY" : "ECOG"
            if let s = scoresByDate.first(where: { $0.scale == other }) {
                if scale == "KARNOFSKY" {
                    // Python: ECOG_TO_KPS[int(value)] – abschneiden wie int(); außerhalb 0–5 (auch 1e20) UNBEKANNT statt Absturz
                    guard s.value.isFinite, let ecog = Int(exactly: s.value.rounded(.towardZero)),
                          let e = Terminology.ecogToKPS.first(where: { $0.ecog == ecog }) else {
                        throw MalformedCondition(detail: "ECOG-Wert außerhalb 0–5")
                    }
                    let op = try req(c.comparator, "comparator")
                    let v = try req(EngineFn.compareInterval(op, Double(e.lo), Double(e.hi), try req(c.value, "value"), c.valueHigh), "comparator")
                    return CondResult(v, "ECOG \(Py.g(s.value)) ≈ Karnofsky \(e.lo)–\(e.hi), gefordert \(try fmtThreshold(c, ""))",
                                      v != .unknown ? nil : "Karnofsky-Index")
                }
                let ecog = Terminology.kpsToEcog(s.value)
                let ok = try compare(c.comparator, Double(ecog), c.value, c.valueHigh)
                return CondResult(ok ? .true : .false, "Karnofsky \(Py.g(s.value)) ≈ ECOG \(ecog), gefordert \(try fmtThreshold(c, ""))")
            }
        }
        return CondResult(.unknown, "\(label): keine Angabe", label)
    }

    // MARK: - therapy

    private func therapy(_ c: Condition) throws -> CondResult {
        let tclass = try req(c.therapyClass, "therapy_class")
        let label = Py.truthy(c.label) ? c.label! : tclass
        let csubs = c.substances ?? [], catcs = c.atcCodes ?? []
        if (tclass == "drug_class_other" || tclass == "other") && csubs.isEmpty && catcs.isEmpty {
            return CondResult(.unknown, "„\(label)“: Wirkstoffgruppe nicht automatisch prüfbar")
        }
        let therapies = p.therapies
        var matching: [Int] = [], maybe: [Int] = []
        let want = EngineFn.settingGroups(c.setting)
        for i in therapies.indices {
            let t = therapies[i]
            var hit = therapyMatches(c, tclass, i)
            if hit == .false { continue }
            if !timingOK(try req(c.timing, "timing"), t) { continue }
            if let oc = c.outcome, oc != "any", t.outcome != oc { continue }
            if !want.isEmpty {
                let have = EngineFn.settingGroups(t.setting)
                if !have.isEmpty && have.isDisjoint(with: want) { continue }  // z. B. adjuvante Chemo ≠ Linie im metastasierten Stadium
                if have.isEmpty && hit == .true { hit = .unknown }
            }
            if hit == .true { matching.append(i) } else { maybe.append(i) }
        }
        func tlabel(_ i: Int) -> String { Py.str(therapies[i].label) }
        let maybeNote = maybe.isEmpty ? "" : "„\(label)“: \(tlabel(maybe[0])) gehört zur selben Klasse, ob gemeint, ist offen"

        let tw = timeWindow(c)
        if let tw, try req(tw.relation, "time_window.relation") == "more_than_ago", try req(c.timing, "timing") == "current" {
            // Laufende Therapie „seit mindestens X“: Beginn vor dem Fenster
            let days = try windowDays(tw)
            let started = matching.filter { EngineFn.parseDate(therapies[$0].startDate) != nil }
            let longEnough = started.filter { Double(daysSince(EngineFn.parseDate(therapies[$0].startDate)!)) >= days }
            if let t0 = longEnough.first {
                return CondResult(.true, "„\(label)“: \(tlabel(t0)) seit mehr als \(try fmtWindow(tw))")
            }
            if !maybe.isEmpty { return CondResult(.unknown, maybeNote) }
            if !started.isEmpty && started.count == matching.count {
                return CondResult(.false, "„\(label)“: \(tlabel(started[0])) erst seit weniger als \(try fmtWindow(tw))")
            }
            if !matching.isEmpty { return CondResult(.unknown, "„\(label)“: Beginn der Therapie unbekannt", "Therapiebeginn") }
            if completeTherapies {
                return CondResult(.false, "„\(label)“: nicht im Profil (Therapien als vollständig bestätigt)", assumed: true)
            }
            return CondResult(.unknown, "„\(label)“: keine Angabe", "Vortherapien")
        }
        if let tw, try req(tw.relation, "time_window.relation") == "more_than_ago" {
            // Auswaschphase: erfüllt, wenn keine passende Therapie innerhalb des Fensters liegt
            let days = try windowDays(tw)
            if let r0 = matching.first(where: { therapyWithin(therapies[$0], days) }) {
                return CondResult(.false, "„\(label)“: \(tlabel(r0)) innerhalb der letzten \(try fmtWindow(tw))")
            }
            if maybe.contains(where: { therapyWithin(therapies[$0], days) }) { return CondResult(.unknown, maybeNote) }
            if !matching.isEmpty || !maybe.isEmpty || completeTherapies {
                return CondResult(.true, "„\(label)“: keine Gabe in den letzten \(try fmtWindow(tw))",
                                  assumed: matching.isEmpty && maybe.isEmpty)
            }
            return CondResult(.unknown, "„\(label)“: Vortherapien unvollständig", "Vortherapien")
        }
        if let tw, ["within_past", "at_screening"].contains(try req(tw.relation, "time_window.relation")), !(matching.isEmpty && maybe.isEmpty) {
            let wd = try windowDays(tw)
            matching = matching.filter { therapyWithin(therapies[$0], wd) }
            maybe = maybe.filter { therapyWithin(therapies[$0], wd) }
        }
        if matching.isEmpty && !maybe.isEmpty { return CondResult(.unknown, maybeNote) }

        if let lc = c.linesComparator, !lc.isEmpty {
            if lc == "between" {  // Regelformat ohne Obergrenze für die Zahl der Linien
                return CondResult(.unknown, "„\(label)“: Zahl der Therapielinien als Bereich – nicht automatisch prüfbar")
            }
            var lines = Set<Int>()
            for (i, ti) in matching.enumerated() {
                let l = therapies[ti].line
                lines.insert((l != nil && l! != 0) ? l! : i)
            }
            let n = lines.count
            if matching.isEmpty && !completeTherapies {
                return CondResult(.unknown, "„\(label)“: Vortherapien unvollständig", "Vortherapien")
            }
            let lv = try req(c.linesValue, "lines_value")
            let ok = try req(EngineFn.compare(lc, Double(n), lv, nil), "lines_comparator")
            let sym = try req(EngineFn.opDE[lc], "lines_comparator")
            return CondResult(ok ? .true : .false, "„\(label)“: \(n) passende Therapielinie(n), gefordert \(sym) \(Py.g(lv))")
        }
        if let m0 = matching.first {
            return CondResult(.true, "„\(label)“: im Profil (\(tlabel(m0)))")
        }
        if completeTherapies {
            return CondResult(.false, "„\(label)“: nicht im Profil (Therapien als vollständig bestätigt)", assumed: true)
        }
        return CondResult(.unknown, "„\(label)“: keine Angabe", "Vortherapien")
    }

    /// TRUE: Wirkstoff/ATC trifft bzw. reines Klassen-Kriterium trifft. UNKNOWN: dieselbe Klasse, Wirkstoff offen. FALSE: nein.
    private func therapyMatches(_ c: Condition, _ tclass: String, _ i: Int) -> TV {
        let subs = therapySubstances[i], atcs = therapyATCs[i]
        let classHit = therapyClassSets[i].contains(tclass)
        let csubs = c.substances ?? [], catcs = c.atcCodes ?? []
        if EngineFn.procedureClasses.contains(tclass) && csubs.isEmpty && catcs.isEmpty {
            // Eingriffe sind nicht codiert: „Magenbypass“ und „Brust-OP“ sind beide „surgery“
            guard classHit else { return .false }
            return EngineFn.genericProcedure(c.label ?? "") ? .true : .unknown
        }
        if !csubs.isEmpty || !catcs.isEmpty {
            if csubs.contains(where: { subs.contains(Py.lower($0)) }) { return .true }
            for ca in catcs {
                let cu = Py.upper(ca)
                if atcs.contains(where: { Py.startsWith($0, cu) }) { return .true }
            }
            if ["specific_substance", "drug_class_other", "other"].contains(tclass) { return .false }
            let scope = Py.truthy(c.substancesScope) ? c.substancesScope! : "unspecified"
            if scope == "exhaustive" { return .false }
            if scope == "examples" && classHit && Terminology.fineTherapyClasses.contains(tclass) { return .true }
            return classHit ? .unknown : .false
        }
        return classHit ? .true : .false
    }

    private func timingOK(_ timing: String, _ t: ProfileTherapy) -> Bool {
        let start = EngineFn.parseDate(t.startDate), end = EngineFn.parseDate(t.endDate)
        let ongoing = end == nil || end! >= ref
        if timing == "current" { return ongoing && (start == nil || start! <= ref) }
        if timing == "prior" { return start == nil || start! <= ref }
        return true
    }

    private func therapyWithin(_ t: ProfileTherapy, _ days: Double) -> Bool {
        let end = EngineFn.parseDate(t.endDate)
        let last = (end == nil || end! >= ref) ? ref : end!
        return Double(daysSince(last)) <= days
    }

    // MARK: - reproductive_status

    private func reproductiveStatus(_ c: Condition) throws -> CondResult {
        let status = try req(c.status, "status")
        let name = try req(Terminology.reproductiveStatusDE[status], "status")
        if p.sex == "male" && status != "postmenopausal" {
            return CondResult(.false, "\(name): nein (männlich)")
        }
        let rep = p.reproductive
        if rep.hasKey(status) {
            let v = rep[status] ?? false
            return CondResult(v ? .true : .false, "\(name): \(v ? "ja" : "nein")")
        }
        return CondResult(.unknown, "\(name): keine Angabe", name)
    }

    // MARK: - Kriterien

    /// Kategorien, in denen ein ungeprüftes LLM-„nein“ nur „offen“ ergibt.
    static let downgradeCategories: Set<String> = ["primary_diagnosis", "prior_therapy"]

    func evaluate(_ crit: Criterion) -> CriterionResult {
        // Ohne Bedingungen gäbe Kleene.and([]) ein leeres „erfüllt“ (bei Ausschluss: „ausgeschlossen“).
        if crit.formalizability == "none" || !crit.decodingIssues.isEmpty || crit.conditions.isEmpty {
            return CriterionResult(criterion: crit, met: .unknown, unknownCause: .notFormalizable)
        }
        let conds = crit.conditions.map(condition)
        let vals = conds.map(\.value)
        let core = crit.logic == "all" ? Kleene.and(vals) : Kleene.or(vals)
        var value = core
        if crit.formalizability == "partial" {
            value = crit.remainderLogic == "and" ? Kleene.and([core, .unknown]) : Kleene.or([core, .unknown])
        }
        let met = crit.type == "inclusion" ? value : value.negated
        if met == .false && downgradeUnreviewed && crit.reviewStatus == "unreviewed"
            && Evaluator.downgradeCategories.contains(crit.category) {
            return CriterionResult(criterion: crit, met: .unknown, unknownCause: .unreviewed, conditions: conds, core: core)
        }
        var cause: UnknownCause?
        if met == .unknown {
            cause = core == .unknown && conds.contains(where: { Py.truthy($0.missing) }) ? .missingInfo : .notFormalizable
        }
        return CriterionResult(criterion: crit, met: met, unknownCause: cause, conditions: conds, core: core)
    }
}
