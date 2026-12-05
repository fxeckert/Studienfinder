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

        // mit `display_texts` (vollständig, teilweise, explizit null): JSON-Rundlauf verlustfrei, Modell gleich
        guard var objects = try JSONSerialization.jsonObject(with: data) as? [[String: Any]], objects.count >= 3 else {
            Issue.record("trials.json ist keine Liste mit mindestens drei Studien")
            return
        }
        objects[0]["display_texts"] = [
            "short_title_de": "Amivantamab-Kombinationen bei EGFR-Lungenkrebs",
            "one_liner_de": "Untersucht Amivantamab mit Lazertinib oder mit Chemotherapie bei EGFR-Lungenkrebs.",
            "origin": "ai_generated", "review_status": "unreviewed",
            "generator": ["model": "claude-opus-5-5", "prompt_version": "texts-v1", "generated_at": "2026-12-05T10:00:00+00:00"],
        ] as [String: Any]
        objects[1]["display_texts"] = ["short_title_de": "Kurztitel ohne Einzeiler", "one_liner_de": NSNull()] as [String: Any]
        objects[2]["display_texts"] = NSNull()
        let withTexts = try JSONSerialization.data(withJSONObject: objects)
        let decoded = try StudienfinderJSON.decodeTrials(from: withTexts)
        #expect(decoded.count == 25)
        #expect(decoded[0].displayTexts?.shortTitleDe == "Amivantamab-Kombinationen bei EGFR-Lungenkrebs")
        #expect(decoded[0].displayTexts?.generator?.promptVersion == "texts-v1")
        #expect(decoded[1].displayTexts?.oneLinerDe == nil)
        #expect(decoded[2].displayTexts == nil)
        let reencoded = try StudienfinderJSON.encoder().encode(decoded)
        #expect(try sameJSON(withTexts, reencoded))
        #expect(try StudienfinderJSON.decodeTrials(from: reencoded) == decoded)
        // im Modell gesetzt, dann kodiert und wieder gelesen
        var modified = trials
        modified[3].displayTexts = DisplayTexts(shortTitleDe: "Titel", oneLinerDe: "Untersucht etwas.", origin: "ai_generated",
                                                reviewStatus: "unreviewed", generator: Generator(model: "m", promptVersion: "texts-v1"))
        let again = try StudienfinderJSON.decodeTrials(from: StudienfinderJSON.encoder().encode(modified))
        #expect(again == modified)
        #expect(again[3].displayTexts?.generator?.model == "m")
    }

    // MARK: - Deutsche Kurztexte (display_texts)

    private func decodeSingleTrial(displayTexts: String?) throws -> TrialEntry {
        let field = displayTexts.map { #", "display_texts": "# + $0 } ?? ""
        let json = #"[{"nct_id": "NCT00000003", "title": "Registry title", "rules": {"criteria": []}"# + field + "}]"
        let trials = try StudienfinderJSON.decodeTrials(from: Data(json.utf8))
        return try #require(trials.first, "Studie muss trotz display_texts \(displayTexts ?? "–") erhalten bleiben")
    }

    @Test("display_texts fehlt, null oder ist kein Objekt → nil, die Studie bleibt",
          arguments: [nil, "null", #""Kurztitel als Text""#, "42", "true", #"["a", "b"]"#] as [String?])
    func displayTextsMissingOrWrongType(json: String?) throws {
        let trial = try decodeSingleTrial(displayTexts: json)
        #expect(trial.nctId == "NCT00000003")
        #expect(trial.title == "Registry title")
        #expect(trial.displayTexts == nil)
        #expect(trial.rules.decodingIssues.isEmpty)
    }

    @Test("display_texts: Teilobjekt, falsche Feldtypen und unbekannte Schlüssel werden toleriert")
    func displayTextsPartialAndUnknownKeys() throws {
        let partial = try #require(try decodeSingleTrial(displayTexts: #"{"short_title_de": "Kurztitel"}"#).displayTexts)
        #expect(partial == DisplayTexts(shortTitleDe: "Kurztitel"))

        let mixed = try #require(try decodeSingleTrial(displayTexts: #"""
            {"short_title_de": 7, "one_liner_de": "Untersucht etwas.", "origin": ["ai_generated"], "review_status": null,
             "generator": "claude", "future_field": {"x": 1}, "source_hash": "abc"}
            """#).displayTexts)
        #expect(mixed.shortTitleDe == nil)
        #expect(mixed.oneLinerDe == "Untersucht etwas.")
        #expect(mixed.origin == nil)
        #expect(mixed.reviewStatus == nil)
        #expect(mixed.generator == nil)

        let full = try #require(try decodeSingleTrial(displayTexts: #"""
            {"short_title_de": "K", "one_liner_de": "E.", "origin": "ai_generated", "review_status": "unreviewed",
             "generator": {"model": "claude-opus-5-5", "prompt_version": "texts-v1", "generated_at": "2026-12-05T10:00:00+00:00", "x": 1}}
            """#).displayTexts)
        #expect(full == DisplayTexts(shortTitleDe: "K", oneLinerDe: "E.", origin: "ai_generated", reviewStatus: "unreviewed",
                                     generator: Generator(model: "claude-opus-5-5", promptVersion: "texts-v1",
                                                          generatedAt: "2026-12-05T10:00:00+00:00")))

        let empty = try #require(try decodeSingleTrial(displayTexts: "{}").displayTexts)
        #expect(empty == DisplayTexts())
    }

    @Test("display_texts wird nur kodiert, wenn vorhanden (bzw. explizit null war)")
    func displayTextsEncoding() throws {
        func encoded(_ trial: TrialEntry) throws -> [String: Any] {
            let data = try StudienfinderJSON.encoder().encode(trial)
            return try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        }
        #expect(try encoded(TrialEntry(nctId: "NCT1"))["display_texts"] == nil)
        let withTexts = try encoded(TrialEntry(nctId: "NCT1", displayTexts: DisplayTexts(shortTitleDe: "K", origin: "ai_generated")))
        let texts = try #require(withTexts["display_texts"] as? [String: Any])
        #expect(Set(texts.keys) == ["short_title_de", "origin"])
        #expect(try encoded(try decodeSingleTrial(displayTexts: "null"))["display_texts"] is NSNull)
        #expect(try encoded(try decodeSingleTrial(displayTexts: #""x""#))["display_texts"] == nil)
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
