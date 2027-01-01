#if canImport(FoundationEssentials)
import FoundationEssentials
#else
import Foundation
#endif

/// Matching-Engine: wertet Regelpakete gegen ein Patientenprofil aus (dreiwertige Logik).
///
/// Portierung von backend/studienfinder/matching/engine.py. Reine Funktionen, keine Netzaufrufe; jede Entscheidung
/// trägt eine deutsche Begründung. Die Konformitätssuite (conformance/*.json) sichert ab, dass Status, Kohorte,
/// Begründungen, fehlende Angaben, nächstes Zentrum und Reihenfolge exakt der Python-Referenz entsprechen.
public enum MatchingEngine {
    /// Wertet eine Studie (mit ihrem Regelpaket `trial.rules`) gegen ein Profil aus.
    public static func match(profile: Profile, trial: TrialEntry, refDate: CalendarDate, downgradeUnreviewed: Bool = true) -> TrialMatch {
        match(profile: profile, trial: trial, rules: trial.rules, refDate: refDate, downgradeUnreviewed: downgradeUnreviewed)
    }

    /// Wie `match(profile:trial:refDate:)`, aber mit separatem Regelpaket (wie `match_trial(profile, trial, rule_set, …)`).
    public static func match(profile: Profile, trial: TrialEntry, rules: RuleSet, refDate: CalendarDate,
                             downgradeUnreviewed: Bool = true) -> TrialMatch {
        let ev = Evaluator(profile: profile, refDate: refDate, downgradeUnreviewed: downgradeUnreviewed)
        return match(ev, profile: profile, trial: trial, rules: rules)
    }

    /// Alle Studien auswerten und nach `rank` sortieren.
    public static func matchAll(profile: Profile, trials: [TrialEntry], refDate: CalendarDate,
                                downgradeUnreviewed: Bool = true) -> [TrialMatch] {
        let ev = Evaluator(profile: profile, refDate: refDate, downgradeUnreviewed: downgradeUnreviewed)
        return rank(trials.map { match(ev, profile: profile, trial: $0, rules: $0.rules) })
    }

    /// Ein einzelnes Kriterium auswerten (`evaluate_criterion`).
    public static func evaluate(criterion: Criterion, profile: Profile, refDate: CalendarDate,
                                downgradeUnreviewed: Bool = true) -> CriterionResult {
        Evaluator(profile: profile, refDate: refDate, downgradeUnreviewed: downgradeUnreviewed).evaluate(criterion)
    }

    /// Eine einzelne Bedingung auswerten (ohne Kriteriumslogik).
    public static func evaluate(condition: Condition, profile: Profile, refDate: CalendarDate) -> CondResult {
        Evaluator(profile: profile, refDate: refDate).condition(condition)
    }

    /// Hinweis für Studien ohne auswertbare Kriterien (`NO_CRITERIA_NOTE`).
    public static let noCriteriaNote = "Kriterien der Studie nicht automatisch prüfbar"

    private static func isDiagnosisRule(_ r: CriterionResult) -> Bool {
        r.criterion.type == "inclusion" && r.criterion.category == "primary_diagnosis"
    }

    static func match(_ ev: Evaluator, profile: Profile, trial: TrialEntry, rules: RuleSet) -> TrialMatch {
        let results = rules.criteria.map { ev.evaluate($0) }
        let common = results.filter { $0.criterion.cohorts.isEmpty }

        // Kohortenkatalog (geordnet): jede Kohorte = gemeinsame Kriterien + ihre eigenen (auch ohne eigene Kriterien)
        var keys: [String] = []
        var lists: [String: [CriterionResult]] = [:]
        for k in rules.cohorts {
            if lists[k.id] == nil { keys.append(k.id) }
            lists[k.id] = []
        }
        for r in results {
            for k in r.criterion.cohorts {
                if lists[k] == nil {
                    keys.append(k)
                    lists[k] = []
                }
                lists[k]!.append(r)
            }
        }

        var chosenCohort: String?
        var selected = common
        if !keys.isEmpty {
            func badness(_ rs: [CriterionResult]) -> (Int, Int, Int) {
                // Zuerst zählt, ob die Diagnose-Regel der Kohorte im Kern verneint ist.
                var refuted = 0, falses = 0, unknowns = 0
                for r in rs {
                    if isDiagnosisRule(r) && r.core == .false { refuted += 1 }
                    if r.met == .false { falses += 1 }
                    if r.met == .unknown { unknowns += 1 }
                }
                return (refuted, falses, unknowns)
            }
            func definesDisease(_ rs: [CriterionResult]) -> Bool { rs.contains(where: isDiagnosisRule) }

            var candidates: [(key: String?, results: [CriterionResult])] = keys.map { ($0, lists[$0]!) }
            if !definesDisease(common) {
                // Legen nur die Kohorten die Grunderkrankung fest, zählen auch nur solche Kohorten.
                let filtered = candidates.filter { definesDisease($0.results) }
                if !filtered.isEmpty { candidates = filtered }
            } else if keys.count == 1 {
                // Nur eine benannte Teilkohorte: Patienten können auch zum nicht benannten Rest gehören.
                candidates.append((nil, []))
            }
            // Gleichstand: Reihenfolge des Katalogs
            var best = 0
            var bestBadness = badness(candidates[0].results)
            for i in candidates.indices.dropFirst() {
                let b = badness(candidates[i].results)
                if b < bestBadness {
                    best = i
                    bestBadness = b
                }
            }
            chosenCohort = candidates[best].key
            selected = common + candidates[best].results
        }

        let diag = selected.filter(isDiagnosisRule)
        let tAreas = trialAreas(trial)
        let pAreas = ev.profileAreas
        var relevanceNote: String?
        let status: MatchStatus
        if !tAreas.isEmpty, let pAreas, !pAreas.isEmpty, tAreas.isDisjoint(with: pAreas) {
            status = .areaMismatch
            relevanceNote = "Krankheitsbereich der Studie (\(Py.sorted(tAreas).joined(separator: ", "))) passt nicht zu Ihren Diagnosen"
        } else if diag.contains(where: { $0.met == .false || $0.core == .false }) {
            // Kern der Diagnose-Regel verneint (auch wenn ein nicht prüfbarer Rest „offen“ wäre)
            status = .diagnosisMismatch
            relevanceNote = "Grunderkrankung passt nicht"
        } else if selected.contains(where: { $0.met == .false }) {
            status = .notEligible
        } else if selected.isEmpty || !rules.decodingIssues.isEmpty {
            // Leere Regelliste, leere Kohorte ohne gemeinsame Kriterien oder unlesbares Regelpaket: nie „passend“
            // (allSatisfy auf einer leeren Liste wäre wahr).
            status = .possiblyEligible
            relevanceNote = noCriteriaNote
        } else if selected.allSatisfy({ $0.met == .true }) {
            status = .eligible
        } else {
            status = .possiblyEligible
        }

        var nearest: NearestSite?
        if let home = profile.home {
            var best: (site: Site, km: Double)?
            for s in trial.sitesDe where s.status == "RECRUITING" {
                guard let lat = s.lat, let lon = s.lon else { continue }
                let km = EngineFn.haversineKm(home.lat, home.lon, lat, lon)
                if best == nil || km < best!.km { best = (s, km) }
            }
            if let best {
                nearest = NearestSite(facility: best.site.facility ?? "", city: best.site.city ?? "",
                                      km: Int(best.km.rounded(.toNearestOrEven)))
            }
        }
        return TrialMatch(nctId: trial.nctId, title: trial.title, status: status, cohort: chosenCohort, results: selected,
                          nearestSite: nearest, relevanceNote: relevanceNote)
    }

    /// Reihenfolge: Status, dann Studien mit positiv getroffener Diagnose-Regel, dann Anteil erfüllter Kriterien,
    /// dann Entfernung. Stabil (Gleichstand behält die Eingangsreihenfolge).
    public static func rank(_ matches: [TrialMatch]) -> [TrialMatch] {
        let keyed = matches.enumerated().map { i, m in
            (i: i, status: m.status.order, unconfirmed: m.diagnosisConfirmed ? 0 : 1,
             share: -(Double(m.count(.true)) / Double(max(1, m.results.count))),
             km: m.nearestSite.map { Double($0.km) } ?? 1e9, m: m)
        }
        return keyed.sorted { a, b in
            if a.status != b.status { return a.status < b.status }
            if a.unconfirmed != b.unconfirmed { return a.unconfirmed < b.unconfirmed }
            if a.share != b.share { return a.share < b.share }
            if a.km != b.km { return a.km < b.km }
            return a.i < b.i
        }.map(\.m)
    }

    /// Krankheitsbereiche (MeSH) der aktiven, nicht verneinten Diagnosen; `nil` = nicht zuordenbar (kein Filter).
    public static func profileAreas(_ p: Profile) -> Set<String>? { EngineFn.profileAreas(p) }

    /// Krankheitsbereiche (MeSH-C-Baum) einer Studie.
    public static func trialAreas(_ t: TrialEntry) -> Set<String> { EngineFn.trialAreas(t) }

    // MARK: - Einzelfunktionen (für Tests, Konformität und UI)

    /// Teildaten wie Python: „2026“ → 2026-07-01, „2026-11“ → 2026-11-15, sonst ISO-Datum; `nil` = unlesbar.
    public static func parseDate(_ s: String?) -> CalendarDate? { EngineFn.parseDate(s) }
    public static func icdMatches(_ criterionCode: String, _ profileCode: String) -> Bool { EngineFn.icdMatches(criterionCode, profileCode) }
    public static func isSecondaryNeoplasm(_ code: String) -> Bool { EngineFn.isSecondaryNeoplasm(code) }
    public static func icdAreas(_ code: String) -> Set<String> { EngineFn.icdAreas(code) }
    public static func stageMatches(_ criterionValue: String, _ profileValue: String) -> Bool {
        EngineFn.stageMatches(criterionValue, profileValue)
    }
    /// `alternatives` und `profileVariant` bereits kleingeschrieben (wie in der Engine).
    public static func variantSatisfies(marker: String, alternatives: [String], profileVariant: String) -> TV {
        EngineFn.variantSatisfies(marker, alternatives, profileVariant)
    }
    /// Zerlegt eine Variantenangabe wie „exon 19 deletion or L858R“ in kleingeschriebene Alternativen.
    public static func variantAlternatives(_ text: String) -> [String] { EngineFn.variantAlternatives(text) }
    public static func settingGroups(_ text: String?) -> Set<String> { EngineFn.settingGroups(text) }
    public static func haversineKm(lat1: Double, lon1: Double, lat2: Double, lon2: Double) -> Double {
        EngineFn.haversineKm(lat1, lon1, lat2, lon2)
    }
}
