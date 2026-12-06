import Foundation
import StudienfinderCore

// Reine Aufbereitung der Engine-Ergebnisse für die Anzeige (ohne SwiftUI, testbar).
// Codes aus dem Regelformat (`type`, `category`, `confidence`, Zentrumsstatus) werden nur in `RuleCodes` gelesen.

// MARK: - Codes aus dem Regelformat

enum RuleCodes {
    static func isExclusion(_ criterion: Criterion) -> Bool { criterion.type == "exclusion" }

    /// Einschlusskriterium zur Grunderkrankung (entscheidet über „Grunderkrankung passt wahrscheinlich nicht“).
    static func isPrimaryDiagnosisInclusion(_ criterion: Criterion) -> Bool {
        criterion.type == "inclusion" && criterion.category == "primary_diagnosis"
    }

    static func isLowConfidence(_ criterion: Criterion) -> Bool { criterion.confidence == "low" }

    static func isRecruiting(_ site: Site) -> Bool { site.status == "RECRUITING" }
}

// MARK: - Kriterien

/// Reihenfolge und Titel der Kriteriengruppen in der Detailansicht: zuerst das Entscheidende.
enum CriterionGroup {
    static let order: [TV] = [.false, .unknown, .true]

    static func title(_ met: TV) -> String {
        switch met {
        case .true: ResultsWording.groupMet
        case .false: ResultsWording.groupNotMet
        case .unknown: ResultsWording.groupOpen
        }
    }
}

/// Warum ein Kriterium offen ist (aus `UnknownCause`).
enum OpenReason: Equatable {
    /// Im Profil fehlen Angaben (`CriterionResult.missing`); sie führen über „Angabe ergänzen“ ins Profil.
    case missingInfo([String])
    /// Nicht (vollständig) automatisch prüfbar; `coreMet`: der prüfbare Teil ist erfüllt.
    case notFormalizable(reason: String?, coreMet: Bool)
    /// Ungeprüftes „nein“ zu Grunderkrankung oder Vortherapie, von der Engine zu „offen“ herabgestuft.
    case unreviewed
    /// Offen ohne näheren Grund (sollte nicht vorkommen).
    case unspecified

    /// Kurze, sichtbare Begründung.
    var text: String {
        switch self {
        case .missingInfo(let labels):
            labels.isEmpty
                ? ResultsWording.missingInfoPrefix
                : "\(ResultsWording.missingInfoPrefix): \(labels.joined(separator: ", "))"
        case .notFormalizable(let reason, let coreMet):
            coreMet
                ? ResultsWording.notFormalizableCoreMet
                : ResultsWording.notFormalizable + (reason.map { " (\($0))" } ?? "")
        case .unreviewed:
            ResultsWording.unreviewed
        case .unspecified:
            Wording.Criterion.open
        }
    }
}

/// Eine Bedingung eines Kriteriums mit ihrer Begründung aus der Engine.
///
/// Bewusst als Sachaussage („trifft zu“) statt als „erfüllt“: Bei Ausschlusskriterien bedeutet eine zutreffende
/// Bedingung, dass das Kriterium *nicht* erfüllt ist.
struct ConditionLine: Identifiable, Hashable {
    let id: Int
    let value: TV
    let text: String
    let assumed: Bool

    var factText: String {
        switch value {
        case .true: "Trifft zu"
        case .false: "Trifft nicht zu"
        case .unknown: "Unklar"
        }
    }

    var displayText: String {
        "\(factText): \(text)" + (assumed ? " (\(ResultsWording.assumedNote))" : "")
    }

    /// Die einzige Stelle, an der aus dem Engine-Text die angezeigte Begründung wird: Verneinungsklammer lesbar,
    /// Biomarker mit deutschem Befund statt englischem Label, Engine-Notation (≤, ×ONG, Dezimalpunkt, ISO-Datum, ≈)
    /// in Worten (`EngineTextFormatter`). Wirkt auf `reasonText`, `displayText`, Listen-Unterzeilen und VoiceOver.
    /// - Parameter condition: die zugehörige Bedingung des Kriteriums (`nil`, wenn sie sich nicht zuordnen lässt).
    static func displayReason(raw: String, condition: Condition?) -> String {
        ResultsFormat.readableReason(raw) { inner in
            let german = condition.map { BiomarkerReasonText.german(inner, condition: $0) } ?? inner
            return EngineTextFormatter.german(german)
        }
    }
}

/// Alles, was die Detailansicht über ein ausgewertetes Kriterium zeigt.
struct CriterionPresentation: Identifiable {
    let id: String
    /// Ergebnis aus Sicht der Eignung (Ausschlusskriterien sind von der Engine bereits invertiert).
    let met: TV
    let isExclusion: Bool
    let isPrimaryDiagnosisInclusion: Bool
    let summary: String
    let originalText: String
    let openReason: OpenReason?
    let conditions: [ConditionLine]
    /// Kern der prüfbaren Bedingungen ist verneint (auch wenn der Rest „offen“ ergibt).
    let coreRefuted: Bool
    let isLowConfidence: Bool
    let patientQuestion: String?
    /// Kriterium aus einem strukturierten Registerfeld (Alter, Geschlecht) statt aus dem Kriterientext.
    let registryField: RegistryField?

    init(_ result: CriterionResult) {
        let criterion = result.criterion
        id = criterion.id
        met = result.met
        isExclusion = RuleCodes.isExclusion(criterion)
        isPrimaryDiagnosisInclusion = RuleCodes.isPrimaryDiagnosisInclusion(criterion)
        summary = ResultsFormat.nonEmpty(criterion.summaryDe) ?? criterion.originalText
        originalText = criterion.originalText
        coreRefuted = result.core == .false
        isLowConfidence = RuleCodes.isLowConfidence(criterion)
        patientQuestion = ResultsFormat.nonEmpty(criterion.patientQuestionDe)
        // Die Engine wertet `criterion.conditions` der Reihe nach aus; nur bei gleicher Anzahl lässt sich jede
        // Begründung ihrer Bedingung zuordnen.
        let sources: [Condition?] = criterion.conditions.count == result.conditions.count
            ? criterion.conditions.map(Optional.some)
            : Array(repeating: nil, count: result.conditions.count)
        conditions = zip(result.conditions, sources).enumerated().map { index, pair in
            ConditionLine(
                id: index, value: pair.0.value,
                text: ConditionLine.displayReason(raw: pair.0.reason, condition: pair.1),
                assumed: pair.0.assumed)
        }
        registryField = RegistryField(criterion)
        guard result.met == .unknown else {
            openReason = nil
            return
        }
        switch result.unknownCause {
        case .missingInfo?:
            openReason = .missingInfo(result.missing)
        case .notFormalizable?:
            openReason = .notFormalizable(
                reason: ResultsWording.notFormalizedReason(criterion.notFormalizedReason),
                coreMet: result.core == .true)
        case .unreviewed?:
            openReason = .unreviewed
        case nil:
            openReason = .unspecified
        }
    }

    var kindTitle: String { isExclusion ? ResultsWording.exclusion : ResultsWording.inclusion }

    /// Labels für „Angabe ergänzen“.
    var missingLabels: [String] {
        if case .missingInfo(let labels) = openReason { labels } else { [] }
    }

    /// Erklärt bei Ausschlusskriterien, was „erfüllt“ bzw. „nicht erfüllt“ bedeutet.
    var outcomeExplanation: String? {
        guard isExclusion else { return nil }
        switch met {
        case .true: return ResultsWording.exclusionAbsent
        case .false: return ResultsWording.exclusionPresent
        case .unknown: return nil
        }
    }

    /// „Geprüfte Bedingungen“ auf der Kriterium-Seite nur, wenn sie mehr sagen als `reasonText`: ab zwei
    /// Bedingungen, bei einem anderen Text (z. B. offener Grund) oder bei einer Annahme. Eine einzelne Bedingung mit
    /// demselben Satz wie die Begründung stünde sonst zweimal untereinander.
    var showsConditionDetails: Bool {
        guard let first = conditions.first else { return false }
        return conditions.count >= 2 || first.text != reasonText || first.assumed
    }

    /// Sichtbare Begründung: bei offenen Kriterien der Grund, sonst die Begründungen der Bedingungen.
    var reasonText: String {
        if let openReason { return openReason.text }
        let reasons = conditions.map(\.text)
        guard reasons.isEmpty else { return reasons.joined(separator: "; ") }
        return met == .true ? Wording.Criterion.met : Wording.Criterion.notMet
    }

    /// Kurzform eines nicht erfüllten Kriteriums für Listen und den Kopf der Studie. Gleicher Wortlaut wie der
    /// Kurzgrund der Karten in der Perspektive „Sie“ (Bauplan 6.3, 6.9): nie „Ausschluss“ allein, weil sich das wie
    /// ein Urteil über die Person liest.
    var decisiveText: String {
        isExclusion
            ? "Ausschlusskriterium trifft laut Ihren Angaben zu: \(summary)"
            : "Einschlusskriterium laut Ihren Angaben nicht erfüllt: \(summary)"
    }

    /// Kurze Begründung als Unterzeile in Listen (Kriterienliste, „Klärt das Studienzentrum“; Bauplan 6.6): bei
    /// erfüllt/nicht erfüllt die Begründung der Engine, bei offen der Grund – „Angabe fehlt: …“, der deutsche Grund
    /// für „nicht automatisch prüfbar“, „Prüfbarer Teil erfüllt …“ oder „Regel noch nicht fachlich geprüft“.
    var listReason: String {
        switch openReason {
        case nil:
            return reasonText
        case .missingInfo:
            return openReason?.text ?? ResultsWording.missingInfoPrefix
        case .notFormalizable(let reason, let coreMet):
            if coreMet { return ResultsWording.notFormalizableCoreMet }
            return reason.map(Self.capitalizedFirst) ?? ResultsWording.notFormalizableNoReason
        case .unreviewed:
            return ResultsWording.unreviewed
        case .unspecified:
            return Wording.Criterion.open
        }
    }

    private static func capitalizedFirst(_ text: String) -> String {
        guard let first = text.first else { return text }
        return first.uppercased() + text.dropFirst()
    }
}

/// Ausgewertete Teilgruppe einer Studie (Bauplan 6.4 Nr. 12): `match.cohort` ist eine ID; aufgelöst über
/// `trial.rules.cohorts`. Deutsch, wenn `descriptionDe` gefüllt ist, sonst das englische Label aus dem Register.
struct CohortDisplay: Equatable {
    let text: String
    /// `true`: englisches Label aus dem Register (VoiceOver mit `Text(registryEnglish:)`).
    let isEnglish: Bool

    /// `nil`, wenn die Studie keine Teilgruppe meldet oder sich die ID nicht auflösen lässt.
    init?(match: TrialMatch, trial: TrialEntry) {
        guard let id = match.cohort, let cohort = trial.rules.cohorts.first(where: { $0.id == id }) else { return nil }
        if let german = ResultsFormat.nonEmpty(cohort.descriptionDe) {
            text = german
            isEnglish = false
        } else if let label = ResultsFormat.nonEmpty(cohort.label) {
            text = label
            isEnglish = true
        } else {
            return nil
        }
    }
}

/// Kriterium aus einem strukturierten Registerfeld statt aus dem Kriterientext (Mindest- und Höchstalter, Geschlecht;
/// Backend `registry_criteria`, IDs „S1“/„S2“). Ältere Snapshots tragen als Originaltext nur einen Platzhalter
/// („Registry: age limits“, „Registry: sex = female“). Dann zeigt die Kriterium-Seite statt „Originaltext“ die Karte
/// „Angabe im Register“ mit einem lesbaren Wert aus der Bedingung; ein echter Feldtext aus dem Register bleibt englisch.
struct RegistryField: Equatable {
    /// „Mindestalter: 18 Jahre“ bzw. der englische Feldtext aus dem Register.
    let text: String
    /// `true`: englischer Feldtext aus dem Register (VoiceOver mit `Text(registryEnglish:)`).
    let isEnglish: Bool

    /// `nil` für Kriterien aus dem Kriterientext.
    init?(_ criterion: Criterion) {
        let isPlaceholder = criterion.originalText.hasPrefix("Registry:")
        let isRegistryID = ["S1", "S2"].contains(criterion.id) && criterion.category == "demographics"
        guard isPlaceholder || isRegistryID else { return nil }
        if !isPlaceholder, let original = ResultsFormat.nonEmpty(criterion.originalText) {
            text = original
            isEnglish = true
        } else if let readable = Self.readable(criterion.conditions) {
            text = readable
            isEnglish = false
        } else {
            return nil
        }
    }

    /// Lesbarer Wert aus den Bedingungen (Alter, Geschlecht); `nil`, wenn eine Bedingung anders aussieht.
    static func readable(_ conditions: [Condition]) -> String? {
        let lines = conditions.map(readable)
        guard !lines.isEmpty, !lines.contains(nil) else { return nil }
        return lines.compactMap(\.self).joined(separator: "\n")
    }

    private static func readable(_ condition: Condition) -> String? {
        switch condition.kind {
        case "age":
            guard let value = condition.value else { return nil }
            let unit = condition.unit == "months" ? "Monate" : "Jahre"
            switch condition.comparator {
            case "ge": return "\(ResultsWording.registryMinAge): \(number(value)) \(unit)"
            case "gt": return "\(ResultsWording.registryMinAge): über \(number(value)) \(unit)"
            case "le": return "\(ResultsWording.registryMaxAge): \(number(value)) \(unit)"
            case "lt": return "\(ResultsWording.registryMaxAge): unter \(number(value)) \(unit)"
            case "between":
                guard let high = condition.valueHigh else { return nil }
                return "\(ResultsWording.registryAge): \(number(value)) bis \(number(high)) \(unit)"
            default: return nil
            }
        case "sex":
            switch condition.values ?? [] {
            case ["female"]: return "\(ResultsWording.registrySex): \(ResultsWording.registrySexFemale)"
            case ["male"]: return "\(ResultsWording.registrySex): \(ResultsWording.registrySexMale)"
            default: return nil
            }
        default:
            return nil
        }
    }

    /// „18“, „0,5“.
    private static func number(_ value: Double) -> String {
        value == value.rounded() && abs(value) < 1_000_000
            ? String(Int(value))
            : String(value).replacingOccurrences(of: ".", with: ",")
    }
}

// MARK: - Studie

/// Wie weit die Engine die Kriterien einer Studie automatisch prüfen konnte.
enum CriteriaCheckCoverage: Equatable {
    /// Alle aufbereiteten Kriterien wurden ausgewertet (jedes einzelne kann trotzdem „offen“ sein).
    case full
    /// Ein Teil der Regeln war unlesbar; die Engine meldet das über `relevanceNote` (`MatchingEngine.noCriteriaNote`).
    case partial
    /// Keine auswertbaren Kriterien (leere Regelliste, leere Kohorte oder unlesbares Regelpaket).
    case none

    init(_ match: TrialMatch) {
        switch match.status {
        case .eligible, .possiblyEligible:
            if match.results.isEmpty {
                self = .none
            } else if ResultsFormat.nonEmpty(match.relevanceNote) != nil {
                self = .partial
            } else {
                self = .full
            }
        case .notEligible, .diagnosisMismatch, .areaMismatch:
            self = .full
        }
    }
}

/// Zusammenfassung einer Studie für den Fuß der Studienkarte (Abschnitt, offene Kriterien, Prüfbarkeit) und den Kopf
/// der Studie (Abschnitt, Prüfbarkeit). Den Kurzgrund der Karten liefert `CardReason`, die Gründe im Kopf der Studie
/// `DecisiveReasons`.
struct TrialMatchSummary {
    let section: ResultSection
    let openCount: Int
    let coverage: CriteriaCheckCoverage

    init(_ match: TrialMatch) {
        section = ResultSection(match.status)
        openCount = match.count(.unknown)
        coverage = CriteriaCheckCoverage(match)
    }
}

/// Entscheidende Gründe für den Status einer Studie (Kopf der Detailansicht).
enum DecisiveReasons {
    /// - Parameter trial: Katalogeintrag der Studie; nennt bei „Anderer Krankheitsbereich“ die Bereiche auf Deutsch.
    static func lines(for match: TrialMatch, criteria: [CriterionPresentation], trial: TrialEntry? = nil) -> [String] {
        let open = criteria.filter { $0.met == .unknown }.count
        let openLine = open == 1 ? "1 Kriterium ist offen." : "\(open) Kriterien sind offen."
        switch CriteriaCheckCoverage(match) {
        case .none:
            // Nichts wurde geprüft: keine Zeile, die wie eine Entwarnung klingt („alle Kriterien erfüllt oder offen“).
            return [ResultsWording.criteriaNotCheckable]
        case .partial:
            return [ResultsWording.criteriaPartlyNotCheckable, openLine]
        case .full:
            break
        }
        switch match.status {
        case .eligible:
            return ["Alle automatisch geprüften Kriterien sind laut Ihren Angaben erfüllt."]
        case .possiblyEligible:
            return [ResultsWording.possibleReasonLine, openLine]
        case .diagnosisMismatch, .notEligible:
            var lines: [String] = []
            if match.status == .diagnosisMismatch {
                lines.append("Die Grunderkrankung passt laut Ihren Angaben wahrscheinlich nicht.")
                // Diagnose-Regeln, deren prüfbarer Kern verneint ist, deren Rest aber „offen“ bleibt.
                lines += criteria
                    .filter { $0.isPrimaryDiagnosisInclusion && $0.met != .false && $0.coreRefuted }
                    .map { "Die Studie sucht: \($0.summary)" }
            }
            lines += criteria.filter { $0.met == .false }.map(\.decisiveText)
            return lines
        case .areaMismatch:
            return [trial.flatMap(otherAreaReason) ?? Wording.Status.otherAreaExplanation]
        }
    }

    /// „Die Studie gehört laut Register zum Bereich „Krebs- und Tumorerkrankungen“; …“ – mit deutschen Namen statt der
    /// englischen MeSH-Kategorien aus `relevanceNote`. `nil`, wenn kein Bereich bekannt ist.
    static func otherAreaReason(_ trial: TrialEntry) -> String? {
        let names = MatchingEngine.trialAreas(trial)
            .compactMap(ResultsWording.areaName)
            .sorted { $0.localizedStandardCompare($1) == .orderedAscending }
            .map { "„\($0)“" }
        guard let last = names.last else { return nil }
        if names.count == 1 {
            return "Die Studie gehört laut Register zum Bereich \(last); Ihre Diagnosen gehören zu einem anderen Bereich."
        }
        let list = names.dropLast().joined(separator: ", ") + " und " + last
        return "Die Studie gehört laut Register zu den Bereichen \(list); Ihre Diagnosen gehören zu keinem davon."
    }
}

// MARK: - Formatierung

enum ResultsFormat {
    /// Leere oder nur aus Leerzeichen bestehende Texte als `nil`.
    static func nonEmpty(_ text: String?) -> String? {
        guard let trimmed = text?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else { return nil }
        return trimmed
    }

    /// Entfernung in ganzen Kilometern (Luftlinie): „ca. 288 km“, „unter 1 km“. Zwischen den Wörtern stehen
    /// geschützte Leerzeichen, damit die Angabe nie nach „ca.“ oder vor „km“ umbricht (z. B. in der Ortszeile der
    /// Karten); VoiceOver liest sie wie normale Leerzeichen.
    static func distance(km: Double) -> String {
        km < 1 ? "unter\u{00A0}1\u{00A0}km" : "ca.\u{00A0}\(Int(km.rounded()))\u{00A0}km"
    }

    static func distance(km: Int) -> String { distance(km: Double(km)) }

    /// Nur zur Anzeige: E-Mail-Adresse mit unsichtbaren Umbruchstellen nach „@“ und „.“, damit lange Adressen dort
    /// umbrechen statt mit einem eingefügten Trennstrich.
    static func wrappableAddress(_ address: String) -> String {
        var result = ""
        for character in address {
            result.append(character)
            if character == "@" || character == "." { result.append("\u{200B}") }
        }
        return result
    }

    /// Ersetzt die Verneinungsklammer der Engine („NICHT[…]“) durch einen lesbaren Hinweis; `transform` formuliert
    /// den Text innerhalb der Klammer um (Standard: unverändert).
    static func readableReason(_ raw: String, transform: (String) -> String = { $0 }) -> String {
        var text = raw
        var negations = 0
        while text.hasPrefix("NICHT["), text.hasSuffix("]") {
            text = String(text.dropFirst("NICHT[".count).dropLast())
            negations += 1
        }
        text = transform(text)
        return negations % 2 == 1 ? "Verneinte Bedingung – \(text)" : text
    }

    /// Registerstatus (Studie oder Zentrum) auf Deutsch.
    static func registryStatus(_ code: String?) -> String? {
        guard let code = nonEmpty(code) else { return nil }
        return switch code {
        case "RECRUITING": "Rekrutiert"
        case "NOT_YET_RECRUITING": "Rekrutiert noch nicht"
        case "ACTIVE_NOT_RECRUITING": "Läuft, rekrutiert nicht mehr"
        case "ENROLLING_BY_INVITATION": "Teilnahme nur auf Einladung"
        case "SUSPENDED": "Unterbrochen"
        case "TERMINATED": "Abgebrochen"
        case "COMPLETED": "Abgeschlossen"
        case "WITHDRAWN": "Zurückgezogen"
        default: code
        }
    }

    static func studyType(_ code: String?) -> String? {
        guard let code = nonEmpty(code) else { return nil }
        return switch code {
        case "INTERVENTIONAL": "Interventionsstudie"
        case "OBSERVATIONAL": "Beobachtungsstudie"
        case "EXPANDED_ACCESS": "Härtefallprogramm (Expanded Access)"
        default: code
        }
    }

    /// „PHASE1“, „PHASE2“ → „Phase 1/2“; „EARLY_PHASE1“ → „Frühe Phase 1“; „NA“ (nicht zutreffend) → nil.
    static func phases(_ codes: [String]) -> String? {
        if codes == ["EARLY_PHASE1"] { return "Frühe Phase 1" }
        let numbers = codes.compactMap { code -> String? in
            switch code {
            case "NA": nil
            case "EARLY_PHASE1": "1"
            default: code.hasPrefix("PHASE") ? String(code.dropFirst("PHASE".count)) : code
            }
        }
        return numbers.isEmpty ? nil : "Phase " + numbers.joined(separator: "/")
    }

    /// Rolle einer Kontaktperson aus dem Register.
    static func contactRole(_ code: String?) -> String? {
        guard let code = nonEmpty(code) else { return nil }
        return switch code {
        case "CONTACT": "Kontakt"
        case "PRINCIPAL_INVESTIGATOR": "Studienleitung am Zentrum"
        case "SUB_INVESTIGATOR": "Studienärztin oder Studienarzt"
        case "STUDY_CHAIR", "STUDY_DIRECTOR": "Studienleitung"
        default: code
        }
    }

    /// `tel:`-Link aus einer Telefonnummer (nur Ziffern und ein führendes „+“).
    static func phoneURL(_ phone: String?) -> URL? {
        guard let phone = nonEmpty(phone) else { return nil }
        var digits = ""
        for character in phone {
            if character.isASCII, character.isNumber {
                digits.append(character)
            } else if character == "+", digits.isEmpty {
                digits.append(character)
            }
        }
        guard digits.filter(\.isNumber).count >= 3 else { return nil }
        return URL(string: "tel:\(digits)")
    }

    /// `mailto:`-Link nur mit Adresse (ohne Betreff und Text).
    static func emailURL(_ email: String?) -> URL? {
        guard let email = nonEmpty(email), email.contains("@") else { return nil }
        var components = URLComponents()
        components.scheme = "mailto"
        components.path = email
        return components.url
    }
}

// MARK: - Entfernung

enum ResultsGeo {
    /// Großkreisentfernung in Kilometern (wie die Engine, Erdradius 6371 km).
    static func haversineKm(lat1: Double, lon1: Double, lat2: Double, lon2: Double) -> Double {
        let radius = 6371.0
        let phi1 = lat1 * .pi / 180
        let phi2 = lat2 * .pi / 180
        let deltaPhi = (lat2 - lat1) * .pi / 180
        let deltaLambda = (lon2 - lon1) * .pi / 180
        let a = sin(deltaPhi / 2) * sin(deltaPhi / 2)
            + cos(phi1) * cos(phi2) * sin(deltaLambda / 2) * sin(deltaLambda / 2)
        return 2 * radius * asin(min(1, sqrt(a)))
    }
}
