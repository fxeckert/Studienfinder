import Foundation
import StudienfinderCore

/// Kontakt-Vorlage für eine Anfrage an ein Studienzentrum.
///
/// Der Text ist höflich und sachlich, nennt NCT-Nummer und Titel, fragt nach der Teilnahmemöglichkeit, enthält nur
/// die gewählten Felder (im Klartext, ohne Diagnose-Codes) und stellt offene Kriterien als Fragen. Er enthält keine
/// Einschätzung der App zur Eignung. Die Nutzerin oder der Nutzer sieht und bearbeitet ihn vor dem Senden.
public enum ContactComposer {
    /// Standardauswahl, bewusst minimal.
    public static let defaultFields: Set<ContactField> = [.diagnosis, .openCriteria]

    /// Fester Schlusssatz jeder Vorlage.
    public static let closingSentence =
        "Diese Nachricht wurde mit der App Studienfinder vorbereitet; die Angaben stammen von mir selbst."

    /// Erstellt den Entwurf.
    ///
    /// - Parameters:
    ///   - site: gewähltes Zentrum; seine Kontaktadresse hat Vorrang vor den zentralen Studienkontakten.
    ///   - refDate: Stichtag für die Altersangabe (Standard: heute).
    public static func draft(
        trial: TrialEntry,
        match: TrialMatch,
        profile: Profile,
        placeName: String?,
        fields: Set<ContactField>,
        site: Site?,
        refDate: CalendarDate = .today()
    ) -> ContactDraft {
        var paragraphs = ["Sehr geehrte Damen und Herren,"]

        var intro = "ich habe im Register ClinicalTrials.gov die klinische Studie „\(trial.title)“ (\(trial.nctId)) "
            + "gefunden und möchte gern erfahren, ob eine Teilnahme für mich grundsätzlich infrage kommt."
        if let facility = site?.facility?.trimmed, !facility.isEmpty {
            let city = site?.city?.trimmed ?? ""
            let showCity = !city.isEmpty && !facility.localizedCaseInsensitiveContains(city)
            intro += " Meine Anfrage bezieht sich auf das Studienzentrum \(facility)" + (showCity ? " in \(city)." : ".")
        }
        paragraphs.append(intro)

        let facts = ProfileFacts(profile: profile, refDate: refDate, placeName: placeName)
        let factLines = ContactField.allCases
            .filter { fields.contains($0) && $0 != .openCriteria }
            .compactMap { field in facts.value(for: field).map { "- \(mailLabel(field)): \($0)" } }
        if !factLines.isEmpty {
            paragraphs.append((["Einige Angaben zu mir:"] + factLines).joined(separator: "\n"))
        }

        if fields.contains(.openCriteria) {
            let questions = openCriterionQuestions(match)
            if !questions.isEmpty {
                let heading = "Bei folgenden Kriterien konnte ich nicht selbst einschätzen, ob sie auf mich zutreffen:"
                paragraphs.append(([heading] + questions.map { "- \($0)" }).joined(separator: "\n"))
            }
        }

        paragraphs.append(
            "Über eine kurze Rückmeldung, ob eine Teilnahme möglich ist und welche Unterlagen Sie gegebenenfalls "
                + "von mir benötigen, würde ich mich freuen.")
        // Die Leerzeile nach dem Gruß lässt Platz für den eigenen Namen.
        paragraphs.append("Mit freundlichen Grüßen\n")
        paragraphs.append(closingSentence)

        return ContactDraft(
            recipient: recipient(trial: trial, site: site),
            subject: subject(trial),
            body: paragraphs.joined(separator: "\n\n"))
    }

    /// Empfängeradresse: zuerst ein Kontakt des gewählten Zentrums, sonst ein zentraler Studienkontakt.
    public static func recipient(trial: TrialEntry, site: Site?) -> String? {
        let siteAddresses = (site?.contacts ?? []).compactMap(\.email)
        let centralAddresses = trial.centralContacts.compactMap(\.email)
        return (siteAddresses + centralAddresses).lazy.map(\.trimmed).first(where: isPlausibleAddress)
    }

    // MARK: - mailto

    /// `mailto:`-URL nach RFC 6068: Betreff und Text UTF-8-prozentkodiert, Zeilenumbrüche als `%0D%0A`.
    ///
    /// - Returns: `nil`, wenn die Empfängeradresse nicht wie eine E-Mail-Adresse aussieht.
    public static func mailtoURL(_ draft: ContactDraft) -> URL? {
        var address = ""
        if let recipient = draft.recipient?.trimmed, !recipient.isEmpty {
            guard isPlausibleAddress(recipient),
                  let encoded = recipient.addingPercentEncoding(withAllowedCharacters: addressCharacters)
            else { return nil }
            address = encoded
        }
        let subject = draft.subject.components(separatedBy: .newlines).joined(separator: " ")
        let body = draft.body.replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
            .replacingOccurrences(of: "\n", with: "\r\n")
        guard let encodedSubject = subject.addingPercentEncoding(withAllowedCharacters: unreservedCharacters),
              let encodedBody = body.addingPercentEncoding(withAllowedCharacters: unreservedCharacters)
        else { return nil }
        return URL(string: "mailto:\(address)?subject=\(encodedSubject)&body=\(encodedBody)")
    }

    // MARK: - Hinweis außerhalb der EU

    /// Heuristik über die Top-Level-Domain, nur für einen Hinweis in der Oberfläche.
    ///
    /// `true` für generische (.com, .org, .net, .edu, …) und Länder-Domains außerhalb von EU/EWR (.us, .ch, .uk, …);
    /// `false` für Domains der EU-Staaten, des EWR (.is, .li, .no), .eu und einige regionale EU-Domains
    /// (.berlin, .bayern, …). Auch eine .com-Adresse kann zu einer europäischen Stelle gehören und umgekehrt.
    /// Keine erkennbare Domain ergibt `false`.
    public static func isLikelyOutsideEU(email: String) -> Bool {
        let address = email.trimmed.lowercased()
        guard let at = address.lastIndex(of: "@") else { return false }
        let domain = address[address.index(after: at)...].trimmingCharacters(in: CharacterSet(charactersIn: ".>"))
        let labels = domain.split(separator: ".")
        guard labels.count >= 2, let tld = labels.last, !tld.isEmpty else { return false }
        return !EUDomains.topLevelDomains.contains(String(tld))
    }

    // MARK: - Intern

    static func subject(_ trial: TrialEntry) -> String {
        guard let acronym = trial.acronym?.trimmed, !acronym.isEmpty else { return "Anfrage zur Studie \(trial.nctId)" }
        return "Anfrage zur Studie \(trial.nctId) (\(acronym))"
    }

    private static func mailLabel(_ field: ContactField) -> String {
        switch field {
        case .stage: "Stadium/Ausbreitung"
        case .performanceStatus: "Allgemeinzustand"
        default: field.labelDE
        }
    }

    /// Offene Kriterien (Ergebnis „offen“) als Fragen an das Studienteam, Einschluss vor Ausschluss.
    /// Reine Formalien (Einwilligung, Mitwirkung) entfallen; gleiche Zusammenfassungen erscheinen einmal.
    /// Öffentlich, damit die App dieselben Fragen auch fürs Arztgespräch zeigen kann (Formulierung unverändert).
    public static func openCriterionQuestions(_ match: TrialMatch) -> [String] {
        let open = match.results.filter { $0.met == .unknown && $0.criterion.category != "consent_compliance" }
        let inclusion = open.filter { $0.criterion.type == "inclusion" }
        let exclusion = open.filter { $0.criterion.type != "inclusion" }
        var seen = Set<String>()
        func question(_ result: CriterionResult, inclusion: Bool) -> String? {
            var summary = result.criterion.summaryDe.trimmed
            while summary.hasSuffix(".") { summary.removeLast() }
            guard !summary.isEmpty, seen.insert(summary).inserted else { return nil }
            return inclusion
                ? "Ist das Einschlusskriterium „\(summary)“ bei mir erfüllt?"
                : "Trifft das Ausschlusskriterium „\(summary)“ auf mich zu?"
        }
        return inclusion.compactMap { question($0, inclusion: true) }
            + exclusion.compactMap { question($0, inclusion: false) }
    }

    /// Grobe Formprüfung: genau ein „@“, beide Teile vorhanden, Domain mit Punkt, keine Leer- oder Steuerzeichen.
    static func isPlausibleAddress(_ address: String) -> Bool {
        let parts = address.split(separator: "@", omittingEmptySubsequences: false)
        guard parts.count == 2, !parts[0].isEmpty, parts[1].contains("."),
              !parts[1].hasPrefix("."), !parts[1].hasSuffix(".")
        else { return false }
        return address.unicodeScalars.allSatisfy { !CharacterSet.whitespacesAndNewlines.contains($0)
            && !CharacterSet.controlCharacters.contains($0) && !"<>\"(),;:[]\\".unicodeScalars.contains($0) }
    }

    /// RFC 3986 „unreserved“; alles andere wird kodiert (auch `&`, `=`, `+`, `?`, `#`).
    private static let unreservedCharacters = CharacterSet(
        charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")

    /// Erlaubte Zeichen in der Adresse; `?`, `&`, `%`, `#` und Leerzeichen werden kodiert.
    private static let addressCharacters = unreservedCharacters.union(CharacterSet(charactersIn: "@+!$'*"))
}
