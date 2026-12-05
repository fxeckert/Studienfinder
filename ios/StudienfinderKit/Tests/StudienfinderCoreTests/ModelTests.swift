import Foundation
import Testing
import StudienfinderConformance
import StudienfinderCore

/// Modelle: verlustfreier JSON-Rundlauf, tolerantes Dekodieren, Datum, Status, Ranking-Rauchtest.
@Suite("Modelle und tolerantes Dekodieren")
struct ModelTests {
    // MARK: - Hilfen

    private func jsonFiles(in dir: URL) throws -> [URL] {
        try FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "json" }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    /// Vergleicht zwei JSON-Dokumente strukturell (Schlüsselreihenfolge und Zahlformat egal).
    private func sameJSON(_ a: Data, _ b: Data) throws -> Bool {
        let x = try JSONSerialization.jsonObject(with: a, options: [.fragmentsAllowed])
        let y = try JSONSerialization.jsonObject(with: b, options: [.fragmentsAllowed])
        return JSONValue(jsonObject: x) == JSONValue(jsonObject: y)
    }

    private func decodeCondition(_ json: String) throws -> Condition {
        try StudienfinderJSON.decoder().decode(Condition.self, from: Data(json.utf8))
    }

    private func decodeCriterion(_ json: String) throws -> Criterion {
        try StudienfinderJSON.decoder().decode(Criterion.self, from: Data(json.utf8))
    }

    private let ref = CalendarDate(year: 2026, month: 12, day: 4)

    private var sampleProfile: Profile {
        get throws {
            try StudienfinderJSON.decodeProfile(from: Data(contentsOf: Paths.conformance.appendingPathComponent("profiles/P1-nsclc-egfr.json")))
        }
    }

    // MARK: - Rundlauf

    @Test("Profile (conformance/profiles + backend/fixtures/patients) überleben decode → encode unverändert")
    func profileRoundTrip() throws {
        let files = try jsonFiles(in: Paths.conformance.appendingPathComponent("profiles")) + jsonFiles(in: Paths.fixtures)
        #expect(files.count >= 61)
        for url in files {
            let data = try Data(contentsOf: url)
            let profile = try StudienfinderJSON.decodeProfile(from: data)
            let encoded = try StudienfinderJSON.encoder().encode(profile)
            #expect(try sameJSON(data, encoded), "\(url.lastPathComponent)")
            let again = try StudienfinderJSON.decodeProfile(from: encoded)
            #expect(again == profile, "\(url.lastPathComponent)")
        }
    }

    @Test("conformance/trials.json überlebt decode → encode unverändert")
    func trialRoundTrip() throws {
        let data = try Data(contentsOf: Paths.conformance.appendingPathComponent("trials.json"))
        let trials = try StudienfinderJSON.decodeTrials(from: data)
        #expect(trials.count == 25)
        let encoded = try StudienfinderJSON.encoder().encode(trials)
        #expect(try sameJSON(data, encoded))
        for t in trials {
            #expect(t.rules.criteria.allSatisfy { $0.decodingIssues.isEmpty }, "\(t.nctId)")
            #expect(t.rules.criteria.allSatisfy { $0.conditions.allSatisfy { $0.decodingIssues.isEmpty } }, "\(t.nctId)")
        }
        let pack = TrialPack(formatVersion: 1, ruleSchemaVersion: "0.2.0", shard: 0, trials: trials)
        let packData = try StudienfinderJSON.encoder().encode(pack)
        #expect(try StudienfinderJSON.decodeTrials(from: packData) == trials)
    }

    // MARK: - Tolerantes Dekodieren

    @Test("Unbekannte Bedingungsart → UNBEKANNT, ohne fehlende Angabe")
    func unknownKind() throws {
        let c = try decodeCondition(#"{"kind": "genome_sequence", "label": "Ganzgenom", "foo": 1}"#)
        #expect(c.decodingIssues.isEmpty)
        let r = MatchingEngine.evaluate(condition: c, profile: try sampleProfile, refDate: ref)
        #expect(r.value == .unknown)
        #expect(r.missing == nil)
        #expect(r.reason == "„Ganzgenom“: Bedingungsart „genome_sequence“ nicht automatisch prüfbar")
    }

    @Test("Fehlendes Pflichtfeld → UNBEKANNT statt Absturz (Python würde KeyError werfen)")
    func missingField() throws {
        let c = try decodeCondition(#"{"kind": "age", "label": "Alter"}"#)
        let r = MatchingEngine.evaluate(condition: c, profile: try sampleProfile, refDate: ref)
        #expect(r.value == .unknown)
        #expect(r.reason == "„Alter“: Bedingung unvollständig – nicht automatisch prüfbar")
        let s = try decodeCondition(#"{"kind": "score", "label": "ECOG", "comparator": "<="}"#)
        #expect(MatchingEngine.evaluate(condition: s, profile: try sampleProfile, refDate: ref).value == .unknown)
        let noKind = try decodeCondition(#"{"label": "ohne Art"}"#)
        #expect(MatchingEngine.evaluate(condition: noKind, profile: try sampleProfile, refDate: ref).value == .unknown)
    }

    @Test("Falscher Feldtyp / kein Objekt → decodingIssues, UNBEKANNT")
    func wrongTypes() throws {
        let c = try decodeCondition(#"{"kind": "age", "label": "Alter", "comparator": ">=", "value": "achtzehn"}"#)
        #expect(!c.decodingIssues.isEmpty)
        let r = MatchingEngine.evaluate(condition: c, profile: try sampleProfile, refDate: ref)
        #expect(r.value == .unknown)
        #expect(r.reason == "„Alter“: Bedingung fehlerhaft codiert – nicht automatisch prüfbar")
        let s = try decodeCondition(#""nur Text""#)
        #expect(s.decodingIssues.contains("Bedingung ist kein JSON-Objekt"))
        #expect(MatchingEngine.evaluate(condition: s, profile: try sampleProfile, refDate: ref).value == .unknown)
    }

    @Test("Negation einer gültigen Bedingung bleibt erhalten")
    func negation() throws {
        let c = try decodeCondition(#"{"kind": "age", "label": "Alter", "comparator": "ge", "value": 18, "unit": "years", "negated": true}"#)
        let r = MatchingEngine.evaluate(condition: c, profile: try sampleProfile, refDate: ref)
        #expect(r.value == .false)
        #expect(r.reason == "NICHT[Alter 61 Jahre, gefordert ≥ 18 Jahre]")  // Python-Referenz
        // Unbekannter Vergleichsoperator: Python wirft KeyError, Swift liefert UNBEKANNT
        let bad = try decodeCondition(#"{"kind": "age", "label": "Alter", "comparator": ">=", "value": 18, "unit": "years"}"#)
        #expect(MatchingEngine.evaluate(condition: bad, profile: try sampleProfile, refDate: ref).reason
                == "„Alter“: Bedingung unvollständig – nicht automatisch prüfbar")
    }

    @Test("Kriterium mit fehlendem Pflichtfeld oder ohne Objektform → nicht formalisierbar")
    func malformedCriterion() throws {
        let missingLogic = try decodeCriterion(#"{"id": "I1", "type": "inclusion", "category": "demographics", "formalizability": "full", "conditions": []}"#)
        #expect(!missingLogic.decodingIssues.isEmpty)
        let r = MatchingEngine.evaluate(criterion: missingLogic, profile: try sampleProfile, refDate: ref, downgradeUnreviewed: true)
        #expect(r.met == .unknown)
        #expect(r.unknownCause == .notFormalizable)

        let notObject = try decodeCriterion("42")
        #expect(notObject.decodingIssues.contains("Kriterium ist kein JSON-Objekt"))
        let r2 = MatchingEngine.evaluate(criterion: notObject, profile: try sampleProfile, refDate: ref, downgradeUnreviewed: true)
        #expect(r2.met == .unknown)
        #expect(r2.unknownCause == .notFormalizable)

        let mixed = try decodeCriterion(#"{"id": "I2", "type": "inclusion", "category": "demographics", "formalizability": "full", "logic": "all", "conditions": [{"kind": "age", "comparator": "ge", "value": 18, "unit": "years"}, "kaputt", {"kind": "mystery"}]}"#)
        #expect(mixed.decodingIssues.isEmpty)
        #expect(mixed.conditions.count == 3)
        let r3 = MatchingEngine.evaluate(criterion: mixed, profile: try sampleProfile, refDate: ref, downgradeUnreviewed: false)
        #expect(r3.conditions.map(\.value) == [.true, .unknown, .unknown])
        #expect(r3.met == .unknown)
    }

    @Test("Studienliste: Einträge ohne nct_id werden übersprungen, Rest bleibt nutzbar")
    func lossyTrials() throws {
        let json = #"""
        [
          {"title": "ohne ID"},
          {"nct_id": "NCT00000001", "title": "Minimal"},
          {"nct_id": "NCT00000002", "rules": {"criteria": [{"id": "I1"}, 7]}, "sites_de": [{"city": "Köln", "lat": "x"}, 3]}
        ]
        """#
        let trials = try StudienfinderJSON.decodeTrials(from: Data(json.utf8))
        #expect(trials.map(\.nctId) == ["NCT00000001", "NCT00000002"])
        let matches = MatchingEngine.matchAll(profile: try sampleProfile, trials: trials, refDate: ref)
        #expect(matches.count == 2)
        let second = try #require(matches.first { $0.nctId == "NCT00000002" })
        #expect(second.results.allSatisfy { $0.met == .unknown && $0.unknownCause == .notFormalizable })
        #expect(second.status != .eligible)
        // ohne Regelpaket: Dekodierbefund, nie „passend“ (vorher: leeres allSatisfy ⇒ eligible)
        let first = try #require(matches.first { $0.nctId == "NCT00000001" })
        #expect(trials[0].rules.decodingIssues == ["rules: fehlt"])
        #expect(first.status == .possiblyEligible)
        #expect(first.relevanceNote == MatchingEngine.noCriteriaNote)
    }

    // MARK: - Datum

    @Test("CalendarDate: ISO, Vergleich, Gültigkeit, Codable")
    func calendarDate() throws {
        #expect(CalendarDate(iso: "2026-12-04") == CalendarDate(year: 2026, month: 12, day: 4))
        #expect(CalendarDate(iso: "2026-02-30") == nil)
        #expect(CalendarDate(iso: "2026-1-01") == nil)
        #expect(CalendarDate(iso: "2024-02-29")?.iso == "2024-02-29")
        #expect(CalendarDate(iso: "2026-12-04")! < CalendarDate(iso: "2027-01-01")!)
        #expect(CalendarDate(year: 7, month: 3, day: 9).iso == "0007-03-09")
        let today = CalendarDate.today(in: TimeZone(identifier: "Europe/Berlin")!)
        #expect(today.isValid)
        let data = try StudienfinderJSON.encoder().encode([ref])
        #expect(String(decoding: data, as: UTF8.self) == #"["2026-12-04"]"#)
        #expect(try StudienfinderJSON.decoder().decode([CalendarDate].self, from: data) == [ref])
        // Teildaten wie parse_date in Python
        #expect(MatchingEngine.parseDate("2026")?.iso == "2026-07-01")
        #expect(MatchingEngine.parseDate("2026-11")?.iso == "2026-11-15")
    }

    // MARK: - Status / Ergebnis

    @Test("MatchStatus: deutsche Bezeichnungen und Reihenfolge wie STATUS_DE/STATUS_ORDER")
    func statusLabels() {
        #expect(MatchStatus.allCases.map(\.labelDE) == [
            "passend", "möglicherweise passend", "nicht passend",
            "Grunderkrankung passt wahrscheinlich nicht", "anderer Krankheitsbereich",
        ])
        #expect(MatchStatus.allCases.map(\.order) == [0, 1, 2, 3, 4])
        #expect(MatchStatus(rawValue: "possibly_eligible") == .possiblyEligible)
        #expect(TV.allCases.map(\.rawValue) == ["true", "false", "unknown"])
    }

    @Test("matchAll liefert nach rank() sortierte Ergebnisse für alle 25 Studien")
    func matchAllSmoke() throws {
        let trials = try StudienfinderJSON.decodeTrials(from: Data(contentsOf: Paths.conformance.appendingPathComponent("trials.json")))
        let profile = try sampleProfile
        let ranked = MatchingEngine.matchAll(profile: profile, trials: trials, refDate: ref)
        #expect(ranked.count == trials.count)
        #expect(Set(ranked.map(\.id)) == Set(trials.map(\.id)))
        let orders = ranked.map(\.status.order)
        #expect(orders == orders.sorted())
        let unranked = trials.map { MatchingEngine.match(profile: profile, trial: $0, refDate: ref) }
        #expect(MatchingEngine.rank(unranked) == ranked)
        for m in ranked {
            #expect(m.count(.true) + m.count(.false) + m.count(.unknown) == m.results.count)
            for r in m.results where r.met == .unknown {
                #expect(Set(r.missing).count == r.missing.count)
            }
        }
    }

    @Test("Bereiche: Profil- und Studienbereiche")
    func areas() throws {
        let profile = try sampleProfile
        let areas = try #require(MatchingEngine.profileAreas(profile))
        #expect(!areas.isEmpty)
        #expect(MatchingEngine.profileAreas(Profile(id: "leer")) == nil)
    }
}
