#if canImport(FoundationEssentials)
import FoundationEssentials
#else
import Foundation
#endif

// Studieneintrag eines Release-Pakets (JSON-Form wie conformance/trials.json) mit Regelpaket v0.2
// (schema/criteria-rules.schema.json).
//
// Toleranz beim Dekodieren (die App darf an einem fehlerhaften Paket nicht abstürzen):
// - Eine Bedingung mit unbekannter `kind`, falschem Feldtyp oder fehlendem Feld wird trotzdem dekodiert.
//   Die Engine wertet sie als UNBEKANNT („nicht automatisch prüfbar“, ohne `missing`). Felder mit falschem Typ
//   stehen in `Condition.decodingIssues`. Fehlende Pflichtfelder fallen erst bei der Auswertung auf – genau an der
//   Stelle, an der die Python-Referenz abbrechen würde; dort liefert Swift UNBEKANNT statt eines Absturzes.
// - Ein Kriterium, dem ein Pflichtfeld fehlt (id, type, category, formalizability, logic, conditions) oder das kein
//   JSON-Objekt ist, wird mit `decodingIssues` dekodiert und wie ein nicht formalisierbares Kriterium behandelt
//   (UNBEKANNT, `unknown_cause = not_formalizable`).
// - Einträge, die keine Objekte sind, werden in Bedingungs-/Kriterienlisten nicht übersprungen, sondern als
//   fehlerhafte Einträge behalten (Reihenfolge und Anzahl bleiben wie im Paket).
// - Fehlt `rules`, ist es `null` oder kein Objekt, oder fehlt `criteria` bzw. ist es keine Liste, wird die Studie
//   trotzdem dekodiert – mit leerer Kriterienliste und Eintrag in `RuleSet.decodingIssues`. Die Engine wertet eine
//   solche Studie (wie jede Studie ohne auswertbare Kriterien) nie als „passend“, sondern als „möglicherweise passend“
//   mit dem Hinweis `MatchingEngine.noCriteriaNote`. Die Katalogschicht kann betroffene Studien über
//   `decodingIssues` melden.
// - `display_texts` (deutsche Kurztexte) ist optional: fehlt, `null` oder kein Objekt ⇒ `nil`, die Studie bleibt.

public struct TrialEntry: Codable, Sendable, Hashable, Identifiable {
    public var nctId: String
    /// z. B. ["nct": ["NCT…"], "eu_ct": ["2025-…"]]
    public var registryIds: [String: [String]]
    public var title: String
    public var officialTitle: String?
    public var acronym: String?
    public var overallStatus: String?
    public var startDate: String?
    public var lastUpdate: String?
    public var studyType: String?
    public var phases: [String]
    public var conditions: [String]
    public var meshTerms: [String]
    public var meshAncestors: [String]
    /// Undurchsichtig, z. B. `[{"name": "Docetaxel", "type": "DRUG"}]`
    public var interventions: [JSONValue]
    public var sponsor: String?
    public var sponsorClass: String?
    public var briefSummary: String?
    public var eligibility: Eligibility
    public var centralContacts: [Contact]
    public var sitesDe: [Site]
    public var rules: RuleSet
    /// Deutsche Kurztexte (Kurztitel, Einzeiler) mit Herkunftsangabe. Optional und rein passiv: Die Engine liest das
    /// Feld nicht. Fehlt es, ist es `null` oder unlesbar, bleibt es `nil` und die Studie wird trotzdem dekodiert.
    public var displayTexts: DisplayTexts?
    var jsonKeys = JSONKeyState()

    public var id: String { nctId }

    public init(nctId: String, registryIds: [String: [String]] = [:], title: String = "", officialTitle: String? = nil,
                acronym: String? = nil, overallStatus: String? = nil, startDate: String? = nil, lastUpdate: String? = nil,
                studyType: String? = nil, phases: [String] = [], conditions: [String] = [], meshTerms: [String] = [],
                meshAncestors: [String] = [], interventions: [JSONValue] = [], sponsor: String? = nil, sponsorClass: String? = nil,
                briefSummary: String? = nil, eligibility: Eligibility = Eligibility(), centralContacts: [Contact] = [],
                sitesDe: [Site] = [], rules: RuleSet = RuleSet(), displayTexts: DisplayTexts? = nil) {
        self.nctId = nctId
        self.registryIds = registryIds
        self.title = title
        self.officialTitle = officialTitle
        self.acronym = acronym
        self.overallStatus = overallStatus
        self.startDate = startDate
        self.lastUpdate = lastUpdate
        self.studyType = studyType
        self.phases = phases
        self.conditions = conditions
        self.meshTerms = meshTerms
        self.meshAncestors = meshAncestors
        self.interventions = interventions
        self.sponsor = sponsor
        self.sponsorClass = sponsorClass
        self.briefSummary = briefSummary
        self.eligibility = eligibility
        self.centralContacts = centralContacts
        self.sitesDe = sitesDe
        self.rules = rules
        self.displayTexts = displayTexts
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: AnyKey.self)
        var st = JSONKeyState()
        nctId = try c.req("nct_id")
        registryIds = (try? c.def("registry_ids", &st, [String: [String]]())) ?? [:]
        title = (try? c.def("title", &st, "")) ?? ""
        officialTitle = try? c.opt("official_title", &st)
        acronym = try? c.opt("acronym", &st)
        overallStatus = try? c.opt("overall_status", &st)
        startDate = try? c.opt("start_date", &st)
        lastUpdate = try? c.opt("last_update", &st)
        studyType = try? c.opt("study_type", &st)
        phases = (try? c.def("phases", &st, [String]())) ?? []
        conditions = (try? c.def("conditions", &st, [String]())) ?? []
        meshTerms = (try? c.def("mesh_terms", &st, [String]())) ?? []
        meshAncestors = (try? c.def("mesh_ancestors", &st, [String]())) ?? []
        interventions = (try? c.def("interventions", &st, [JSONValue]())) ?? []
        sponsor = try? c.opt("sponsor", &st)
        sponsorClass = try? c.opt("sponsor_class", &st)
        briefSummary = try? c.opt("brief_summary", &st)
        eligibility = (try? c.def("eligibility", &st, Eligibility())) ?? Eligibility()
        centralContacts = (try? c.def("central_contacts", &st, LossyList<Contact>(items: [])))?.items ?? []
        sitesDe = (try? c.def("sites_de", &st, LossyList<Site>(items: [])))?.items ?? []
        rules = RuleSet.decodeTolerant(c, "rules", &st)
        // optional und tolerant: kein Objekt (String, Zahl, Liste) ⇒ nil, die Studie bleibt
        displayTexts = try? c.opt("display_texts", &st)
        jsonKeys = st
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: AnyKey.self)
        let st = jsonKeys
        try c.put(nctId, "nct_id")
        try c.putDefault(registryIds, "registry_ids", st)
        try c.put(title, "title")
        try c.put(officialTitle, "official_title", st)
        try c.put(acronym, "acronym", st)
        try c.put(overallStatus, "overall_status", st)
        try c.put(startDate, "start_date", st)
        try c.put(lastUpdate, "last_update", st)
        try c.put(studyType, "study_type", st)
        try c.putDefault(phases, "phases", st)
        try c.putDefault(conditions, "conditions", st)
        try c.putDefault(meshTerms, "mesh_terms", st)
        try c.putDefault(meshAncestors, "mesh_ancestors", st)
        try c.putDefault(interventions, "interventions", st)
        try c.put(sponsor, "sponsor", st)
        try c.put(sponsorClass, "sponsor_class", st)
        try c.put(briefSummary, "brief_summary", st)
        try c.put(eligibility, "eligibility")
        try c.putDefault(centralContacts, "central_contacts", st)
        try c.putDefault(sitesDe, "sites_de", st)
        try c.put(displayTexts, "display_texts", st)
        // fehlte `rules` bzw. war es `null`, bleibt es so (sonst verschwände der Dekodierbefund beim Rundlauf)
        let unchangedEmpty = rules.criteria.isEmpty && !rules.decodingIssues.isEmpty
        if unchangedEmpty && st.nulls.contains("rules") {
            try c.encodeNil(forKey: AnyKey("rules"))
        } else if !(unchangedEmpty && st.absent.contains("rules")) {
            try c.put(rules, "rules")
        }
    }
}

/// Deutsche Kurztexte einer Studie (`display_texts` im Studieneintrag eines Release-Pakets).
///
/// Additives, optionales Feld ohne Versionssprung: Alte Apps ignorieren es, die Engine liest es nicht. Jedes Feld wird
/// einzeln und tolerant gelesen (falscher Typ ⇒ `nil`); unbekannte Schlüssel werden ignoriert. Ob und wie ein Text
/// angezeigt wird, entscheidet die Anzeige-Logik der App (`TrialDisplay` im Modul Catalog).
public struct DisplayTexts: Codable, Sendable, Hashable {
    /// Kurztitel, z. B. „Amivantamab-Kombinationen bei EGFR-Lungenkrebs“.
    public var shortTitleDe: String?
    /// Ein Satz zum Ansatz der Studie.
    public var oneLinerDe: String?
    /// Herkunft, z. B. "ai_generated".
    public var origin: String?
    /// Prüfstand, z. B. "unreviewed".
    public var reviewStatus: String?
    /// Erzeuger (Modell, Prompt-Version, Zeitpunkt).
    public var generator: Generator?
    var jsonKeys = JSONKeyState()

    public init(shortTitleDe: String? = nil, oneLinerDe: String? = nil, origin: String? = nil,
                reviewStatus: String? = nil, generator: Generator? = nil) {
        self.shortTitleDe = shortTitleDe
        self.oneLinerDe = oneLinerDe
        self.origin = origin
        self.reviewStatus = reviewStatus
        self.generator = generator
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: AnyKey.self)
        var st = JSONKeyState()
        shortTitleDe = try? c.opt("short_title_de", &st)
        oneLinerDe = try? c.opt("one_liner_de", &st)
        origin = try? c.opt("origin", &st)
        reviewStatus = try? c.opt("review_status", &st)
        generator = try? c.opt("generator", &st)
        jsonKeys = st
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: AnyKey.self)
        let st = jsonKeys
        try c.put(shortTitleDe, "short_title_de", st)
        try c.put(oneLinerDe, "one_liner_de", st)
        try c.put(origin, "origin", st)
        try c.put(reviewStatus, "review_status", st)
        try c.put(generator, "generator", st)
    }
}

extension LossyList: Encodable where T: Encodable {
    func encode(to encoder: any Encoder) throws {
        var c = encoder.singleValueContainer()
        try c.encode(items)
    }
}

public struct Eligibility: Codable, Sendable, Hashable {
    /// "ALL" | "FEMALE" | "MALE"
    public var sex: String?
    public var minAgeYears: Double?
    public var maxAgeYears: Double?
    public var healthyVolunteers: Bool?
    public var criteriaText: String
    public var criteriaHash: String?
    var jsonKeys = JSONKeyState()

    public init(sex: String? = nil, minAgeYears: Double? = nil, maxAgeYears: Double? = nil, healthyVolunteers: Bool? = nil,
                criteriaText: String = "", criteriaHash: String? = nil) {
        self.sex = sex
        self.minAgeYears = minAgeYears
        self.maxAgeYears = maxAgeYears
        self.healthyVolunteers = healthyVolunteers
        self.criteriaText = criteriaText
        self.criteriaHash = criteriaHash
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: AnyKey.self)
        var st = JSONKeyState()
        sex = try? c.opt("sex", &st)
        minAgeYears = try? c.opt("min_age_years", &st)
        maxAgeYears = try? c.opt("max_age_years", &st)
        healthyVolunteers = try? c.opt("healthy_volunteers", &st)
        criteriaText = (try? c.def("criteria_text", &st, "")) ?? ""
        criteriaHash = try? c.opt("criteria_hash", &st)
        jsonKeys = st
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: AnyKey.self)
        let st = jsonKeys
        try c.put(sex, "sex", st)
        try c.put(minAgeYears, "min_age_years", st)
        try c.put(maxAgeYears, "max_age_years", st)
        try c.put(healthyVolunteers, "healthy_volunteers", st)
        try c.put(criteriaText, "criteria_text")
        try c.put(criteriaHash, "criteria_hash", st)
    }
}

public struct Site: Codable, Sendable, Hashable {
    public var facility: String?
    public var city: String?
    public var zip: String?
    /// "RECRUITING", "NOT_YET_RECRUITING", …
    public var status: String?
    public var lat: Double?
    public var lon: Double?
    public var contacts: [Contact]?
    var jsonKeys = JSONKeyState()

    public init(facility: String? = nil, city: String? = nil, zip: String? = nil, status: String? = nil, lat: Double? = nil,
                lon: Double? = nil, contacts: [Contact]? = nil) {
        self.facility = facility
        self.city = city
        self.zip = zip
        self.status = status
        self.lat = lat
        self.lon = lon
        self.contacts = contacts
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: AnyKey.self)
        var st = JSONKeyState()
        facility = try? c.opt("facility", &st)
        city = try? c.opt("city", &st)
        zip = try? c.opt("zip", &st)
        status = try? c.opt("status", &st)
        lat = try? c.opt("lat", &st)
        lon = try? c.opt("lon", &st)
        contacts = (try? c.opt("contacts", &st, LossyList<Contact>.self))?.items
        jsonKeys = st
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: AnyKey.self)
        let st = jsonKeys
        try c.put(facility, "facility", st)
        try c.put(city, "city", st)
        try c.put(zip, "zip", st)
        try c.put(status, "status", st)
        try c.put(lat, "lat", st)
        try c.put(lon, "lon", st)
        try c.put(contacts, "contacts", st)
    }
}

public struct Contact: Codable, Sendable, Hashable {
    public var name: String?
    public var role: String?
    public var phone: String?
    public var email: String?
    var jsonKeys = JSONKeyState()

    public init(name: String? = nil, role: String? = nil, phone: String? = nil, email: String? = nil) {
        self.name = name
        self.role = role
        self.phone = phone
        self.email = email
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: AnyKey.self)
        var st = JSONKeyState()
        name = try? c.opt("name", &st)
        role = try? c.opt("role", &st)
        phone = try? c.opt("phone", &st)
        email = try? c.opt("email", &st)
        jsonKeys = st
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: AnyKey.self)
        try c.put(name, "name", jsonKeys)
        try c.put(role, "role", jsonKeys)
        try c.put(phone, "phone", jsonKeys)
        try c.put(email, "email", jsonKeys)
    }
}

// MARK: - Regelpaket

public struct RuleSet: Codable, Sendable, Hashable {
    public var schemaVersion: String
    public var criteriaHash: String
    public var generator: Generator
    public var cohorts: [Cohort]
    public var criteria: [Criterion]
    public var trialNotes: String
    /// Probleme beim Dekodieren: `rules` fehlt/ist `null`/kein Objekt, `criteria` fehlt/ist `null`/keine Liste. Die
    /// Kriterienliste ist dann leer; die Studie gilt nie als „passend“. Wird nicht kodiert.
    public var decodingIssues: [String] = []
    var jsonKeys = JSONKeyState()

    public init(schemaVersion: String = "0.2.0", criteriaHash: String = "", generator: Generator = Generator(), cohorts: [Cohort] = [],
                criteria: [Criterion] = [], trialNotes: String = "") {
        self.schemaVersion = schemaVersion
        self.criteriaHash = criteriaHash
        self.generator = generator
        self.cohorts = cohorts
        self.criteria = criteria
        self.trialNotes = trialNotes
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: AnyKey.self)
        var st = JSONKeyState()
        schemaVersion = (try? c.def("schema_version", &st, "")) ?? ""
        criteriaHash = (try? c.def("criteria_hash", &st, "")) ?? ""
        generator = (try? c.def("generator", &st, Generator())) ?? Generator()
        cohorts = (try? c.def("cohorts", &st, LossyList<Cohort>(items: [])))?.items ?? []
        if let list = try? c.def("criteria", &st, [Criterion]()) {
            criteria = list
            // Python: rule_set["criteria"] – fehlt ⇒ KeyError, null ⇒ TypeError
            if st.absent.contains("criteria") { decodingIssues.append("criteria: fehlt") }
            if st.nulls.contains("criteria") { decodingIssues.append("criteria: null") }
        } else {
            criteria = []
            decodingIssues.append("criteria: keine Liste")
        }
        trialNotes = (try? c.def("trial_notes", &st, "")) ?? ""
        jsonKeys = st
    }

    /// `rules` eines Studieneintrags: fehlt, `null` oder kein Objekt ⇒ leeres Regelpaket mit `decodingIssues`.
    static func decodeTolerant(_ c: KeyedDecodingContainer<AnyKey>, _ key: String, _ st: inout JSONKeyState) -> RuleSet {
        var rules = RuleSet()
        if !c.has(key) {
            st.absent.insert(key)
            rules.decodingIssues = ["\(key): fehlt"]
        } else if c.isNull(key) {
            st.nulls.insert(key)
            rules.decodingIssues = ["\(key): null"]
        } else if let decoded = try? c.decode(RuleSet.self, forKey: AnyKey(key)) {
            rules = decoded
        } else {
            rules.decodingIssues = ["\(key): kein JSON-Objekt"]
        }
        return rules
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: AnyKey.self)
        let st = jsonKeys
        try c.put(schemaVersion, "schema_version")
        try c.put(criteriaHash, "criteria_hash")
        try c.put(generator, "generator")
        try c.putDefault(cohorts, "cohorts", st)
        try c.putDefault(criteria, "criteria", st)
        try c.put(trialNotes, "trial_notes")
    }
}

public struct Generator: Codable, Sendable, Hashable {
    public var model: String?
    public var effort: String?
    public var promptVersion: String?
    public var generatedAt: String?
    public var migratedFrom: String?
    var jsonKeys = JSONKeyState()

    public init(model: String? = nil, effort: String? = nil, promptVersion: String? = nil, generatedAt: String? = nil,
                migratedFrom: String? = nil) {
        self.model = model
        self.effort = effort
        self.promptVersion = promptVersion
        self.generatedAt = generatedAt
        self.migratedFrom = migratedFrom
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: AnyKey.self)
        var st = JSONKeyState()
        model = try? c.opt("model", &st)
        effort = try? c.opt("effort", &st)
        promptVersion = try? c.opt("prompt_version", &st)
        generatedAt = try? c.opt("generated_at", &st)
        migratedFrom = try? c.opt("migrated_from", &st)
        jsonKeys = st
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: AnyKey.self)
        let st = jsonKeys
        try c.put(model, "model", st)
        try c.put(effort, "effort", st)
        try c.put(promptVersion, "prompt_version", st)
        try c.put(generatedAt, "generated_at", st)
        try c.put(migratedFrom, "migrated_from", st)
    }
}

public struct Cohort: Codable, Sendable, Hashable, Identifiable {
    public var id: String
    public var label: String
    public var descriptionDe: String

    public init(id: String, label: String = "", descriptionDe: String = "") {
        self.id = id
        self.label = label
        self.descriptionDe = descriptionDe
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: AnyKey.self)
        id = try c.req("id")
        label = (try? c.decodeIfPresent(String.self, forKey: AnyKey("label"))) ?? ""
        descriptionDe = (try? c.decodeIfPresent(String.self, forKey: AnyKey("description_de"))) ?? ""
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: AnyKey.self)
        try c.put(id, "id")
        try c.put(label, "label")
        try c.put(descriptionDe, "description_de")
    }
}

/// Ein Kriterium = ein Spiegelstrich im Register.
public struct Criterion: Codable, Sendable, Hashable, Identifiable {
    public var id: String
    /// "inclusion" | "exclusion"
    public var type: String
    /// Kohorten-IDs aus dem Katalog; leer = alle Teilnehmenden
    public var cohorts: [String]
    public var originalText: String
    public var summaryDe: String
    public var category: String
    /// "full" | "partial" | "none"
    public var formalizability: String
    /// "all" | "any"
    public var logic: String
    public var conditions: [Condition]
    /// "and" | "or" (nur bei partial)
    public var remainderLogic: String?
    public var notFormalizedReason: String?
    public var patientQuestionDe: String?
    /// "high" | "medium" | "low"
    public var confidence: String
    /// "unreviewed" | "confirmed" | "corrected"
    public var reviewStatus: String
    /// Probleme beim Dekodieren (fehlende Pflichtfelder, falsche Typen). Nicht leer ⇒ Kriterium wird als
    /// nicht formalisierbar (UNBEKANNT) gewertet. Wird nicht kodiert.
    public var decodingIssues: [String]
    var jsonKeys = JSONKeyState()

    public init(id: String, type: String, cohorts: [String] = [], originalText: String = "", summaryDe: String = "",
                category: String = "other", formalizability: String = "full", logic: String = "all", conditions: [Condition] = [],
                remainderLogic: String? = nil, notFormalizedReason: String? = nil, patientQuestionDe: String? = nil,
                confidence: String = "high", reviewStatus: String = "unreviewed") {
        self.id = id
        self.type = type
        self.cohorts = cohorts
        self.originalText = originalText
        self.summaryDe = summaryDe
        self.category = category
        self.formalizability = formalizability
        self.logic = logic
        self.conditions = conditions
        self.remainderLogic = remainderLogic
        self.notFormalizedReason = notFormalizedReason
        self.patientQuestionDe = patientQuestionDe
        self.confidence = confidence
        self.reviewStatus = reviewStatus
        self.decodingIssues = []
    }

    public init(from decoder: any Decoder) throws {
        var issues: [String] = []
        var st = JSONKeyState()
        let c: KeyedDecodingContainer<AnyKey>
        do {
            c = try decoder.container(keyedBy: AnyKey.self)
        } catch {
            // kein JSON-Objekt: als nicht formalisierbares Kriterium behalten
            let empty = try JSONDecoder().decode(EmptyObject.self, from: Data("{}".utf8)).container
            c = empty
            issues.append("Kriterium ist kein JSON-Objekt")
        }
        func required(_ key: String) -> String {
            if let v: String = c.lenient(key, &st, &issues) { return v }
            if !issues.contains(where: { $0.hasPrefix(key + ":") }) && !issues.contains("Kriterium ist kein JSON-Objekt") {
                issues.append("\(key): fehlt")
            }
            return ""
        }
        id = required("id")
        type = required("type")
        category = required("category")
        formalizability = required("formalizability")
        logic = required("logic")
        if c.has("conditions") && !c.isNull("conditions"), let list = try? c.decode(ConditionList.self, forKey: AnyKey("conditions")) {
            conditions = list.items
        } else {
            conditions = []
            if issues.isEmpty || !issues.contains("Kriterium ist kein JSON-Objekt") { issues.append("conditions: fehlt oder keine Liste") }
        }
        cohorts = c.lenient("cohorts", &st, &issues) ?? []
        if !c.has("cohorts") { st.absent.insert("cohorts") }
        originalText = c.lenient("original_text", &st, &issues) ?? ""
        summaryDe = c.lenient("summary_de", &st, &issues) ?? ""
        remainderLogic = c.lenient("remainder_logic", &st, &issues)
        notFormalizedReason = c.lenient("not_formalized_reason", &st, &issues)
        patientQuestionDe = c.lenient("patient_question_de", &st, &issues)
        confidence = c.lenient("confidence", &st, &issues) ?? ""
        if !c.has("confidence") { st.absent.insert("confidence") }
        // Python: crit.get("review_status", "unreviewed") – fehlt ⇒ ungeprüft
        reviewStatus = c.lenient("review_status", &st, &issues) ?? (c.has("review_status") ? "" : "unreviewed")
        if !c.has("review_status") { st.absent.insert("review_status") }
        decodingIssues = issues
        jsonKeys = st
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: AnyKey.self)
        let st = jsonKeys
        try c.put(id, "id")
        try c.put(type, "type")
        if !(cohorts.isEmpty && st.absent.contains("cohorts")) { try c.put(cohorts, "cohorts") }
        try c.put(originalText, "original_text")
        try c.put(summaryDe, "summary_de")
        try c.put(category, "category")
        try c.put(formalizability, "formalizability")
        try c.put(logic, "logic")
        try c.put(conditions, "conditions")
        try c.put(remainderLogic, "remainder_logic", st)
        try c.put(notFormalizedReason, "not_formalized_reason", st)
        try c.put(patientQuestionDe, "patient_question_de", st)
        if !(confidence.isEmpty && st.absent.contains("confidence")) { try c.put(confidence, "confidence") }
        if !(reviewStatus == "unreviewed" && st.absent.contains("review_status")) {
            if reviewStatus.isEmpty && st.nulls.contains("review_status") {
                try c.encodeNil(forKey: AnyKey("review_status"))
            } else {
                try c.put(reviewStatus, "review_status")
            }
        }
    }
}

/// Hilfstyp: liefert einen leeren Container (für Einträge, die keine JSON-Objekte sind).
struct EmptyObject: Decodable {
    let container: KeyedDecodingContainer<AnyKey>
    init(from decoder: any Decoder) throws { container = try decoder.container(keyedBy: AnyKey.self) }
}

/// Bedingungsliste, die nicht-Objekte als fehlerhafte Bedingungen behält.
struct ConditionList: Decodable {
    var items: [Condition]
    init(from decoder: any Decoder) throws {
        var c = try decoder.unkeyedContainer()
        var out: [Condition] = []
        while !c.isAtEnd { out.append(try c.decode(Condition.self)) }
        items = out
    }
}

/// Zeitfenster. Bei `at_screening` sind `amount`/`unit` bedeutungslos (dürfen fehlen).
public struct TimeWindow: Codable, Sendable, Hashable {
    /// "within_past" | "more_than_ago" | "at_screening"
    public var relation: String?
    public var amount: Double?
    /// "days" | "weeks" | "months" | "years"
    public var unit: String?
    public var reference: String?
    var jsonKeys = JSONKeyState()

    public init(relation: String?, amount: Double? = nil, unit: String? = nil, reference: String? = nil) {
        self.relation = relation
        self.amount = amount
        self.unit = unit
        self.reference = reference
    }

    /// Python: leeres Objekt `{}` ist falsy.
    var isEmptyObject: Bool { relation == nil && amount == nil && unit == nil && reference == nil && jsonKeys.nulls.isEmpty }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: AnyKey.self)
        var st = JSONKeyState()
        var issues: [String] = []
        relation = c.lenient("relation", &st, &issues)
        amount = c.lenient("amount", &st, &issues)
        unit = c.lenient("unit", &st, &issues)
        reference = c.lenient("reference", &st, &issues)
        if !issues.isEmpty {
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: issues.joined(separator: "; ")))
        }
        jsonKeys = st
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: AnyKey.self)
        try c.put(relation, "relation", jsonKeys)
        try c.put(amount, "amount", jsonKeys)
        try c.put(unit, "unit", jsonKeys)
        try c.put(reference, "reference", jsonKeys)
    }
}

/// Atomare Bedingung (flach: alle Felder aller Bedingungsarten, je nach `kind` belegt).
///
/// Arten: age, sex, condition, stage, disease_status, biomarker, observation, score, therapy, reproductive_status.
public struct Condition: Codable, Sendable, Hashable {
    public var kind: String
    public var negated: Bool?
    public var label: String?
    // Vergleich (age, biomarker, observation, score)
    public var comparator: String?
    public var value: Double?
    public var valueHigh: Double?
    public var unit: String?
    // sex, stage
    public var values: [String]?
    // condition
    public var codes: [Code]?
    public var clinicalStatus: String?
    public var timeWindow: TimeWindow?
    public var otherMalignancy: Bool?
    public var histologyInclude: [String]?
    public var histologyExclude: [String]?
    // stage
    public var system: String?
    // disease_status, reproductive_status
    public var status: String?
    // biomarker
    public var marker: String?
    public var result: String?
    public var variant: String?
    // observation
    public var analyte: String?
    public var loinc: String?
    // score
    public var scale: String?
    // therapy
    public var therapyClass: String?
    public var substances: [String]?
    public var atcCodes: [String]?
    public var substancesScope: String?
    public var timing: String?
    public var linesComparator: String?
    public var linesValue: Double?
    public var setting: String?
    public var outcome: String?
    /// Felder mit falschem Typ bzw. kein JSON-Objekt. Nicht leer ⇒ Bedingung wird als UNBEKANNT gewertet. Wird nicht kodiert.
    public var decodingIssues: [String] = []
    var jsonKeys = JSONKeyState()

    public init(kind: String, negated: Bool? = false, label: String? = nil, comparator: String? = nil, value: Double? = nil,
                valueHigh: Double? = nil, unit: String? = nil, values: [String]? = nil, codes: [Code]? = nil,
                clinicalStatus: String? = nil, timeWindow: TimeWindow? = nil, otherMalignancy: Bool? = nil,
                histologyInclude: [String]? = nil, histologyExclude: [String]? = nil, system: String? = nil, status: String? = nil,
                marker: String? = nil, result: String? = nil, variant: String? = nil, analyte: String? = nil, loinc: String? = nil,
                scale: String? = nil, therapyClass: String? = nil, substances: [String]? = nil, atcCodes: [String]? = nil,
                substancesScope: String? = nil, timing: String? = nil, linesComparator: String? = nil, linesValue: Double? = nil,
                setting: String? = nil, outcome: String? = nil) {
        self.kind = kind
        self.negated = negated
        self.label = label
        self.comparator = comparator
        self.value = value
        self.valueHigh = valueHigh
        self.unit = unit
        self.values = values
        self.codes = codes
        self.clinicalStatus = clinicalStatus
        self.timeWindow = timeWindow
        self.otherMalignancy = otherMalignancy
        self.histologyInclude = histologyInclude
        self.histologyExclude = histologyExclude
        self.system = system
        self.status = status
        self.marker = marker
        self.result = result
        self.variant = variant
        self.analyte = analyte
        self.loinc = loinc
        self.scale = scale
        self.therapyClass = therapyClass
        self.substances = substances
        self.atcCodes = atcCodes
        self.substancesScope = substancesScope
        self.timing = timing
        self.linesComparator = linesComparator
        self.linesValue = linesValue
        self.setting = setting
        self.outcome = outcome
    }

    public init(from decoder: any Decoder) throws {
        var notObject = false
        let c: KeyedDecodingContainer<AnyKey>
        do {
            c = try decoder.container(keyedBy: AnyKey.self)
        } catch {
            c = try JSONDecoder().decode(EmptyObject.self, from: Data("{}".utf8)).container
            notObject = true
        }
        var st = JSONKeyState()
        var issues: [String] = []
        kind = c.lenient("kind", &st, &issues) ?? ""
        negated = c.lenient("negated", &st, &issues)
        label = c.lenient("label", &st, &issues)
        comparator = c.lenient("comparator", &st, &issues)
        value = c.lenient("value", &st, &issues)
        valueHigh = c.lenient("value_high", &st, &issues)
        unit = c.lenient("unit", &st, &issues)
        values = c.lenient("values", &st, &issues)
        codes = c.lenient("codes", &st, &issues)
        clinicalStatus = c.lenient("clinical_status", &st, &issues)
        timeWindow = c.lenient("time_window", &st, &issues)
        otherMalignancy = c.lenient("other_malignancy", &st, &issues)
        histologyInclude = c.lenient("histology_include", &st, &issues)
        histologyExclude = c.lenient("histology_exclude", &st, &issues)
        system = c.lenient("system", &st, &issues)
        status = c.lenient("status", &st, &issues)
        marker = c.lenient("marker", &st, &issues)
        result = c.lenient("result", &st, &issues)
        variant = c.lenient("variant", &st, &issues)
        analyte = c.lenient("analyte", &st, &issues)
        loinc = c.lenient("loinc", &st, &issues)
        scale = c.lenient("scale", &st, &issues)
        therapyClass = c.lenient("therapy_class", &st, &issues)
        substances = c.lenient("substances", &st, &issues)
        atcCodes = c.lenient("atc_codes", &st, &issues)
        substancesScope = c.lenient("substances_scope", &st, &issues)
        timing = c.lenient("timing", &st, &issues)
        linesComparator = c.lenient("lines_comparator", &st, &issues)
        linesValue = c.lenient("lines_value", &st, &issues)
        setting = c.lenient("setting", &st, &issues)
        outcome = c.lenient("outcome", &st, &issues)
        if notObject { issues.append("Bedingung ist kein JSON-Objekt") }
        decodingIssues = issues
        jsonKeys = st
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: AnyKey.self)
        let st = jsonKeys
        try c.put(kind, "kind")
        try c.put(negated, "negated", st)
        try c.put(label, "label", st)
        try c.put(comparator, "comparator", st)
        try c.put(value, "value", st)
        try c.put(valueHigh, "value_high", st)
        try c.put(unit, "unit", st)
        try c.put(values, "values", st)
        try c.put(codes, "codes", st)
        try c.put(clinicalStatus, "clinical_status", st)
        try c.put(timeWindow, "time_window", st)
        try c.put(otherMalignancy, "other_malignancy", st)
        try c.put(histologyInclude, "histology_include", st)
        try c.put(histologyExclude, "histology_exclude", st)
        try c.put(system, "system", st)
        try c.put(status, "status", st)
        try c.put(marker, "marker", st)
        try c.put(result, "result", st)
        try c.put(variant, "variant", st)
        try c.put(analyte, "analyte", st)
        try c.put(loinc, "loinc", st)
        try c.put(scale, "scale", st)
        try c.put(therapyClass, "therapy_class", st)
        try c.put(substances, "substances", st)
        try c.put(atcCodes, "atc_codes", st)
        try c.put(substancesScope, "substances_scope", st)
        try c.put(timing, "timing", st)
        try c.put(linesComparator, "lines_comparator", st)
        try c.put(linesValue, "lines_value", st)
        try c.put(setting, "setting", st)
        try c.put(outcome, "outcome", st)
    }
}
