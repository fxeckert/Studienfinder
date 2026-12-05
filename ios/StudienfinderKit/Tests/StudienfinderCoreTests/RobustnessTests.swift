import Foundation
import Testing
@testable import StudienfinderCore

/// Regressionstests für Randfälle, die die Konformitätssuite nicht (oder nur über die Python-Referenz) abdeckt:
/// Status „passend“, Studien ohne auswertbare Kriterien, unlesbare Regelpakete, Linienzahl als Bereich, ECOG-Ausreißer,
/// Zeitfenster ohne Beginn, Variantenvergleich, Rundlauf von `completeness`.
@Suite("Robustheit: leere Regeln, Ausreißer, Varianten")
struct RobustnessTests {
    private let ref = CalendarDate(year: 2026, month: 12, day: 4)

    private func conformanceProfile(_ id: String) throws -> Profile {
        try StudienfinderJSON.decodeProfile(from: Data(contentsOf: Paths.conformance.appendingPathComponent("profiles/\(id).json")))
    }

    private var conformanceTrials: [TrialEntry] {
        get throws { try StudienfinderJSON.decodeTrials(from: Data(contentsOf: Paths.conformance.appendingPathComponent("trials.json"))) }
    }

    private func decodeTrials(_ json: String) throws -> [TrialEntry] {
        try StudienfinderJSON.decodeTrials(from: Data(json.utf8))
    }

    private func decodeCondition(_ json: String) throws -> Condition {
        try StudienfinderJSON.decoder().decode(Condition.self, from: Data(json.utf8))
    }

    private func criterion(_ conditions: [Condition], type: String = "inclusion", category: String = "other",
                           formalizability: String = "full", remainder: String? = nil, reviewStatus: String = "unreviewed") -> Criterion {
        Criterion(id: "X1", type: type, category: category, formalizability: formalizability, logic: "all", conditions: conditions,
                  remainderLogic: remainder, reviewStatus: reviewStatus)
    }

    // MARK: - Status „passend“

    @Test("V19 erfüllt alle Kriterien von NCT04108936: passend, Diagnose bestätigt, an erster Stelle")
    func eligibleTrialRanksFirst() throws {
        let profile = try conformanceProfile("V19-peritonealkarzinose")
        let trials = try conformanceTrials
        let trial = try #require(trials.first { $0.nctId == "NCT04108936" })
        let m = MatchingEngine.match(profile: profile, trial: trial, refDate: ref)
        #expect(m.status == .eligible)
        #expect(m.diagnosisConfirmed)
        #expect(!m.results.isEmpty)
        #expect(m.count(.true) == m.results.count)
        #expect(m.relevanceNote == nil)
        let ranked = MatchingEngine.matchAll(profile: profile, trials: trials, refDate: ref)
        #expect(ranked.first?.nctId == "NCT04108936")
        #expect(ranked.filter { $0.status == .eligible }.map(\.nctId) == ["NCT04108936"])
        // auch ohne Herabstufung ungeprüfter Regeln
        #expect(MatchingEngine.match(profile: profile, trial: trial, refDate: ref, downgradeUnreviewed: false).status == .eligible)
    }

    // MARK: - Studien ohne auswertbare Kriterien

    @Test("Unlesbares oder leeres Regelpaket: nie passend, sondern möglicherweise passend mit Hinweis",
          arguments: [
              (#""rules": null"#, ["rules: null"]),
              (#""rules": "kaputt""#, ["rules: kein JSON-Objekt"]),
              (#""rules": 42"#, ["rules: kein JSON-Objekt"]),
              (#""title_only": true"#, ["rules: fehlt"]),
              (#""rules": {"criteria": {"items": [{"id": "I1"}]}}"#, ["criteria: keine Liste"]),
              (#""rules": {"criteria_v3": []}"#, ["criteria: fehlt"]),
              (#""rules": {"criteria": null}"#, ["criteria: null"]),
              (#""rules": {"criteria": []}"#, []),
              (#""rules": {"criteria": [], "cohorts": [{"id": "C1", "label": "A"}]}"#, []),
          ])
    func brokenRulesNeverEligible(rulesJSON: String, issues: [String]) throws {
        let json = #"[{"nct_id": "NCT00000002", "title": "x", "mesh_terms": ["Neoplasms"], "#.appending(rulesJSON).appending("}]")
        let trials = try decodeTrials(json)
        let trial = try #require(trials.first)
        #expect(trial.rules.decodingIssues == issues)
        #expect(trial.rules.criteria.isEmpty)
        let profile = try conformanceProfile("P1-nsclc-egfr")
        let m = MatchingEngine.match(profile: profile, trial: trial, refDate: ref)
        #expect(m.status == .possiblyEligible)
        #expect(m.relevanceNote == MatchingEngine.noCriteriaNote)
        #expect(m.results.isEmpty)
        // Rundlauf: Fehlt/null bleibt erhalten (der Befund verschwindet nicht); in jedem Fall nie „passend“
        let again = try #require(try StudienfinderJSON.decodeTrials(from: StudienfinderJSON.encoder().encode(trials)).first)
        if ["rules: fehlt", "rules: null", "criteria: fehlt", "criteria: null"].contains(issues.first ?? "") {
            #expect(again.rules.decodingIssues == issues)
        }
        #expect(MatchingEngine.match(profile: profile, trial: again, refDate: ref).status == .possiblyEligible)
    }

    @Test("Bereichsprüfung hat Vorrang: leeres Regelpaket in fremdem Krankheitsbereich bleibt area_mismatch")
    func areaMismatchBeforeNoCriteria() throws {
        let trial = try #require(try decodeTrials(#"[{"nct_id": "NCT1", "mesh_terms": ["Mental Disorders"], "rules": null}]"#).first)
        let m = MatchingEngine.match(profile: try conformanceProfile("P1-nsclc-egfr"), trial: trial, refDate: ref)
        #expect(m.status == .areaMismatch)
    }

    @Test("Leere Kohorte ohne gemeinsame Kriterien: gewählt, aber nicht passend")
    func emptyCohortIsNotEligible() throws {
        let hb = try decodeCondition(#"{"kind": "observation", "analyte": "hemoglobin", "comparator": "ge", "value": 20, "unit": "g/dL"}"#)
        var c1 = criterion([hb])
        c1.cohorts = ["C1"]
        let rules = RuleSet(cohorts: [Cohort(id: "C1", label: "A"), Cohort(id: "C2", label: "B")], criteria: [c1])
        let trial = TrialEntry(nctId: "NCT2", title: "Kohorten", meshTerms: ["Neoplasms"], rules: rules)
        let m = MatchingEngine.match(profile: try conformanceProfile("P1-nsclc-egfr"), trial: trial, refDate: ref)
        #expect(m.cohort == "C2")
        #expect(m.results.isEmpty)
        #expect(m.status == .possiblyEligible)
        #expect(m.relevanceNote == MatchingEngine.noCriteriaNote)
    }

    @Test("Kriterium ohne Bedingungen ist nicht formalisierbar (kein leeres „erfüllt“/„ausgeschlossen“)",
          arguments: ["inclusion", "exclusion"], [("full", nil as String?), ("partial", "or"), ("partial", "and")])
    func criterionWithoutConditions(type: String, form: (String, String?)) throws {
        let r = MatchingEngine.evaluate(criterion: criterion([], type: type, formalizability: form.0, remainder: form.1),
                                        profile: try conformanceProfile("P1-nsclc-egfr"), refDate: ref)
        #expect(r.met == .unknown)
        #expect(r.unknownCause == .notFormalizable)
    }

    // MARK: - Linienzahl als Bereich

    @Test("lines_comparator between (ohne Obergrenze im Regelformat) → UNBEKANNT statt sicherem „nicht erfüllt“")
    func linesBetweenIsUnknown() throws {
        let profile = try conformanceProfile("P2-mamma-hr-pos")
        let cond = try decodeCondition(#"""
        {"kind": "therapy", "label": "1-3 prior lines of chemotherapy", "therapy_class": "chemotherapy", "timing": "prior",
         "lines_comparator": "between", "lines_value": 1}
        """#)
        let r = MatchingEngine.evaluate(condition: cond, profile: profile, refDate: ref)
        #expect(r.value == .unknown)
        #expect(r.reason == "„1-3 prior lines of chemotherapy“: Zahl der Therapielinien als Bereich – nicht automatisch prüfbar")
        for type in ["inclusion", "exclusion"] {
            let res = MatchingEngine.evaluate(criterion: criterion([cond], type: type, category: "prior_therapy", reviewStatus: "confirmed"),
                                              profile: profile, refDate: ref)
            #expect(res.met == .unknown, "\(type)")
        }
        #expect(EngineFn.compare("between", 2, 1, nil) == nil)
        #expect(EngineFn.compare("between", 2, 1, 3) == true)
        #expect(EngineFn.compareInterval("between", 70, 80, 60, nil) == nil)
    }

    // MARK: - ECOG-Ausreißer

    @Test("ECOG weit außerhalb 0–5 gegen Karnofsky-Kriterium: UNBEKANNT, kein Absturz", arguments: [1e20, -1e20, 1e300, 6, -2])
    func hugeECOGDoesNotCrash(value: Double) {
        let profile = Profile(id: "ecog", scores: [ProfileScore(scale: "ECOG", value: value)])
        let kps = Condition(kind: "score", label: "Karnofsky", comparator: "ge", value: 70, scale: "KARNOFSKY")
        let r = MatchingEngine.evaluate(condition: kps, profile: profile, refDate: ref)
        #expect(r.value == .unknown)
        #expect(r.reason == "„Karnofsky“: Bedingung unvollständig – nicht automatisch prüfbar")
    }

    @Test("ECOG mit Nachkommastelle wird wie Pythons int() abgeschnitten")
    func fractionalECOGTruncates() {
        let kps = Condition(kind: "score", label: "Karnofsky", comparator: "ge", value: 70, scale: "KARNOFSKY")
        let r = MatchingEngine.evaluate(condition: kps, profile: Profile(id: "e", scores: [ProfileScore(scale: "ECOG", value: 1.9)]), refDate: ref)
        #expect(r.value == .true)
        #expect(r.reason == "ECOG 1.9 ≈ Karnofsky 70–80, gefordert ≥ 70")
    }

    // MARK: - Zeitfenster ohne Beginn

    @Test("more_than_ago: abgeschlossene Erkrankung ohne Beginn, Ende vor dem Fenster → erfüllt")
    func moreThanAgoUsesAbatement() throws {
        let stroke = try decodeCondition(#"""
        {"kind": "condition", "label": "stroke more than 6 months ago", "codes": [{"system": "ICD-10-GM", "code": "I63"}],
         "clinical_status": "any", "time_window": {"relation": "more_than_ago", "amount": 6, "unit": "months", "reference": "enrollment"}}
        """#)
        func profile(abatement: String, onset: String? = nil) -> Profile {
            Profile(id: "s", conditions: [ProfileCondition(label: "Schlaganfall", codes: [Code(system: "ICD-10-GM", code: "I63.9")],
                                                           clinicalStatus: "resolved", verification: "confirmed", onsetDate: onset,
                                                           abatementDate: abatement)])
        }
        let old = MatchingEngine.evaluate(condition: stroke, profile: profile(abatement: "2015-03-01"), refDate: ref)
        #expect(old.value == .true)
        #expect(old.reason == "„stroke more than 6 months ago“: im Profil (Schlaganfall)")
        #expect(MatchingEngine.evaluate(condition: stroke, profile: profile(abatement: "2026-11-01"), refDate: ref).value == .unknown)
        #expect(MatchingEngine.evaluate(condition: stroke, profile: profile(abatement: "2026-11-01", onset: "2026-10-01"), refDate: ref).value
                == .false)
    }

    // MARK: - Varianten

    @Test("Variantenvergleich: sicheres „nein“ nur zwischen vergleichbaren Schreibweisen",
          arguments: [
              ("EGFR", "G719X", "G719A", TV.true),
              ("EGFR", "G719A", "G719X", TV.unknown),
              ("EGFR", "exon 19 deletion or L858R", "E746_A750del", TV.true),
              ("EGFR", "exon 19 deletion or L858R", "L747_P753delinsS", TV.true),
              ("EGFR", "exon 19 deletion or L858R", "p.Leu858Arg", TV.true),
              ("EGFR", "exon 19 deletion or L858R", "G719A", TV.false),
              ("EGFR", "exon 19 deletion or L858R", "other", TV.unknown),
              ("EGFR", "G719X", "other", TV.unknown),
              ("EGFR", "exon 20 insertion", "D770_N771insSVD", TV.true),
              ("EGFR", "exon 20 insertion", "E746_A750del", TV.false),
              ("EGFR", "E746_A750del", "L747_T751del", TV.false),
              ("EGFR", "E746_A750del", "exon 19 deletion", TV.unknown),
              ("EGFR", "activating mutation", "E746_A750del", TV.true),
              ("ERBB2", "exon 20 insertion", "Y772_A775dup", TV.unknown),
              ("MET", "exon 14 skipping", "D1010H", TV.unknown),
              ("MET", "exon 14 skipping", "amplification", TV.unknown),
              ("BRAF", "V600", "V600K", TV.true),
              ("BRAF", "V600E", "V600K", TV.false),
              ("CFTR", "3849+10kb C>T", "F508del", TV.unknown),
              ("EGFR", "without T790M", "T790M", TV.unknown),
              ("BRAF", "non-V600", "V600E", TV.unknown),
              ("ESR1", "any mutation", "ctDNA: keine ESR1-Mutation", TV.unknown),
              ("BRCA1", "germline", "somatic", TV.unknown),
              ("BRCA1", "germline", "", TV.unknown),
              ("BRCA1", "germline", "germline", TV.true),
              ("BRCA2", "germline deleterious or suspected deleterious", "germline, pathogenic", TV.true),
              ("BRCA2", "germline deleterious or suspected deleterious", "somatic", TV.unknown),
              ("BRCA1", "somatic or germline", "", TV.true),
              ("KRAS", "G12C", "", TV.unknown),
          ])
    func variantComparison(marker: String, variant: String, profileVariant: String, expected: TV) {
        let alts = MatchingEngine.variantAlternatives(variant)
        #expect(MatchingEngine.variantSatisfies(marker: marker, alternatives: alts, profileVariant: Py.lower(profileVariant)) == expected)
    }

    @Test("Variante über den vollen Evaluator: Diagnose-Regel wird bei unvergleichbarer Variante nicht verneint")
    func variantThroughEvaluator() throws {
        let cond = try decodeCondition(#"{"kind": "biomarker", "label": "EGFR", "marker": "EGFR", "result": "mutated", "variant": "G719X"}"#)
        let crit = criterion([cond], category: "primary_diagnosis")
        func run(_ variant: String) -> CriterionResult {
            let p = Profile(id: "v", biomarkers: [ProfileBiomarker(marker: "EGFR", result: "mutated", variant: variant)])
            return MatchingEngine.evaluate(criterion: crit, profile: p, refDate: ref)
        }
        #expect(run("G719A").met == .true)
        let other = run("other")
        #expect(other.met == .unknown)
        #expect(other.core == .unknown)  // vorher FALSE ⇒ diagnosis_mismatch trotz Herabstufung
        #expect(other.conditions[0].reason == "EGFR: Variante other – ob „G719X“ zutrifft, ist nicht automatisch entscheidbar")
        let l858r = run("L858R")
        #expect(l858r.core == .false)
        #expect(l858r.met == .unknown && l858r.unknownCause == .unreviewed)
    }

    // MARK: - Deutsche Kurztexte

    @Test("display_texts ändert kein Ergebnis: Status, Kriterien und Reihenfolge mit und ohne Feld identisch",
          arguments: ["P1-nsclc-egfr", "P2-mamma-hr-pos", "P3-als"])
    func displayTextsDoNotChangeMatching(profileID: String) throws {
        let profile = try conformanceProfile(profileID)
        let plain = try conformanceTrials.map { trial -> TrialEntry in
            var t = trial
            t.displayTexts = nil
            return t
        }
        #expect(plain.count == 25)
        let withTexts = plain.map { trial -> TrialEntry in
            var t = trial
            t.displayTexts = DisplayTexts(shortTitleDe: "Kurztitel \(trial.nctId)", oneLinerDe: "Untersucht etwas bei einer Erkrankung.",
                                          origin: "ai_generated", reviewStatus: "unreviewed",
                                          generator: Generator(model: "claude-opus-5-5", promptVersion: "texts-v1"))
            return t
        }
        for (a, b) in zip(plain, withTexts) {
            let x = MatchingEngine.match(profile: profile, trial: a, refDate: ref, downgradeUnreviewed: true)
            let y = MatchingEngine.match(profile: profile, trial: b, refDate: ref, downgradeUnreviewed: true)
            #expect(x == y, "\(a.nctId)")
            #expect(x.status == y.status, "\(a.nctId)")
        }
        #expect(MatchingEngine.matchAll(profile: profile, trials: plain, refDate: ref)
                == MatchingEngine.matchAll(profile: profile, trials: withTexts, refDate: ref))
        // auch über JSON gelesen (Feld im Paket statt im Modell gesetzt)
        let decoded = try StudienfinderJSON.decodeTrials(from: StudienfinderJSON.encoder().encode(withTexts))
        #expect(decoded.allSatisfy { $0.displayTexts?.origin == "ai_generated" })
        #expect(MatchingEngine.matchAll(profile: profile, trials: decoded, refDate: ref)
                == MatchingEngine.matchAll(profile: profile, trials: plain, refDate: ref))
    }

    // MARK: - completeness-Rundlauf

    @Test("completeness: fehlende und null-Schlüssel bleiben beim Rundlauf erhalten",
          arguments: [
              #"{"id":"x","completeness":{"conditions":true}}"#,
              #"{"id":"x","completeness":{"therapies":false}}"#,
              #"{"id":"x","completeness":{"conditions":null,"therapies":true}}"#,
              #"{"id":"x","completeness":{}}"#,
              #"{"id":"x","completeness":{"conditions":false,"therapies":false}}"#,
          ])
    func completenessRoundTrip(json: String) throws {
        let profile = try StudienfinderJSON.decodeProfile(from: Data(json.utf8))
        let encoded = try StudienfinderJSON.encoder().encode(profile)
        let a = try JSONSerialization.jsonObject(with: Data(json.utf8)) as? NSDictionary
        let b = try JSONSerialization.jsonObject(with: encoded) as? NSDictionary
        #expect(a == b, "\(String(decoding: encoded, as: UTF8.self))")
    }

    @Test("completeness: neu angelegt bzw. später bestätigt wird geschrieben")
    func completenessWritesSetValues() throws {
        var profile = try StudienfinderJSON.decodeProfile(from: Data(#"{"id":"x","completeness":{"conditions":true}}"#.utf8))
        profile.completeness?.therapies = true
        let encoded = String(decoding: try StudienfinderJSON.encoder().encode(profile), as: UTF8.self)
        #expect(encoded == #"{"completeness":{"conditions":true,"therapies":true},"id":"x"}"#)
        let fresh = Completeness(conditions: false, therapies: false)  // in der App angelegt: beide Schlüssel
        #expect(String(decoding: try StudienfinderJSON.encoder().encode(fresh), as: UTF8.self) == #"{"conditions":false,"therapies":false}"#)
    }
}
