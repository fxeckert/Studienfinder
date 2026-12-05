import Foundation
import StudienfinderCore
import Testing

@testable import ContactComposer

/// Fiktive Testdaten. Keine echten Patientendaten, keine echte Studie.
private enum Sample {
    static let refDate = CalendarDate(year: 2026, month: 12, day: 4)

    static func profile() throws -> Profile {
        var profile = try StudienfinderJSON.decodeProfile(from: Data(Fixtures.fictionalProfileJSON.utf8))
        profile.therapies = [
            ProfileTherapy(
                label: "Bestrahlung Knochenmetastase", therapyClasses: ["radiotherapy"],
                startDate: "2026-09-01", endDate: "2026-09-12"),
        ]
        return profile
    }

    static let siteContact = Contact(name: "Studienteam", role: "CONTACT", email: "studie@uniklinik-beispiel.de")
    static let site = Site(
        facility: "Universitätsklinikum Beispielstadt", city: "Beispielstadt", status: "RECRUITING",
        contacts: [Contact(name: "Prüfärztin", role: "PRINCIPAL_INVESTIGATOR"), siteContact])

    static func trial(sites: [Site] = [site], central: [Contact] = [Contact(email: "central@sponsor-example.com")])
        -> TrialEntry
    {
        TrialEntry(
            nctId: "NCT09999999", title: "A Fictional Study of Drug X in EGFR-mutated NSCLC", acronym: "FICTION-1",
            centralContacts: central, sitesDe: sites)
    }

    static func criterion(_ id: String, _ type: String, _ summary: String, category: String = "other") -> Criterion {
        Criterion(id: id, type: type, summaryDe: summary, category: category)
    }

    static func match() -> TrialMatch {
        let results = [
            CriterionResult(criterion: criterion("S1", "inclusion", "Alter 18–80 Jahre", category: "demographics"),
                            met: .true, unknownCause: nil),
            CriterionResult(criterion: criterion("E1", "exclusion", "Aktive Hirnmetastasen."),
                            met: .unknown, unknownCause: .notFormalizable),
            CriterionResult(criterion: criterion("I1", "inclusion", "Messbare Erkrankung nach RECIST 1.1"),
                            met: .unknown, unknownCause: .missingInfo),
            CriterionResult(criterion: criterion("I2", "inclusion", "Schriftliche Einwilligung", category: "consent_compliance"),
                            met: .unknown, unknownCause: .notFormalizable),
            CriterionResult(criterion: criterion("I3", "inclusion", "Vorbehandlung mit Osimertinib", category: "prior_therapy"),
                            met: .unknown, unknownCause: .unreviewed),
            CriterionResult(criterion: criterion("E2", "exclusion", "Schwere Lebererkrankung"),
                            met: .false, unknownCause: nil),
            // Gleiche Zusammenfassung in einer zweiten Kohorte: nur einmal fragen.
            CriterionResult(criterion: criterion("I1b", "inclusion", "Messbare Erkrankung nach RECIST 1.1"),
                            met: .unknown, unknownCause: .missingInfo),
        ]
        return TrialMatch(
            nctId: "NCT09999999", title: "A Fictional Study of Drug X in EGFR-mutated NSCLC",
            status: .notEligible, cohort: nil, results: results)
    }

    static func draft(fields: Set<ContactField>, placeName: String? = "Köln", site: Site? = site) throws -> ContactDraft {
        ContactComposer.draft(
            trial: trial(), match: match(), profile: try profile(), placeName: placeName, fields: fields, site: site,
            refDate: refDate)
    }

    /// Typischer Text je Feld; darf nur erscheinen, wenn das Feld gewählt ist.
    static let markers: [ContactField: [String]] = [
        .age: ["61 Jahre", "Alter:"],
        .sex: ["weiblich", "Geschlecht:"],
        .diagnosis: ["Adenokarzinom der Lunge", "Diagnose:"],
        .stage: ["UICC IVA", "M1b", "metastasiert", "keine Hirnmetastasen"],
        .biomarkers: ["EGFR mutiert (exon 19 deletion)", "PD-L1 positiv (10 %)"],
        .priorTherapies: ["Bestrahlung Knochenmetastase", "09/2026"],
        .performanceStatus: ["ECOG 1"],
        .openCriteria: ["Einschlusskriterium", "Ausschlusskriterium", "RECIST 1.1"],
        .place: ["Köln", "Wohnort:"],
    ]

    /// Angaben, die nie in der Vorlage stehen dürfen (kein Feld dafür oder Codes).
    static let neverInBody = [
        "C34", "C79", "ICD", "Bösartige Neubildung", "718-7", "12,4", "Hämoglobin", "FIKTIV", "P1-test", "Frau A.",
        "postmenopausal", "50.9375", "Schriftliche Einwilligung", "Schwere Lebererkrankung", "Alter 18–80",
    ]
}

@Suite("ContactComposer")
struct ContactComposerTests {
    @Test func defaultFieldsAreMinimal() {
        #expect(ContactComposer.defaultFields == [.diagnosis, .openCriteria])
    }

    @Test func defaultDraftContainsOnlyDiagnosisAndOpenCriteria() throws {
        let draft = try Sample.draft(fields: ContactComposer.defaultFields)

        #expect(draft.subject == "Anfrage zur Studie NCT09999999 (FICTION-1)")
        #expect(draft.recipient == "studie@uniklinik-beispiel.de")
        #expect(draft.body.hasPrefix("Sehr geehrte Damen und Herren,"))
        #expect(draft.body.contains("„A Fictional Study of Drug X in EGFR-mutated NSCLC“ (NCT09999999)"))
        #expect(draft.body.contains("ob eine Teilnahme für mich grundsätzlich infrage kommt"))
        #expect(draft.body.contains("Meine Anfrage bezieht sich auf das Studienzentrum Universitätsklinikum Beispielstadt."))
        #expect(draft.body.contains("- Diagnose: Adenokarzinom der Lunge, Oberlappen, seit 10/2026"))
        #expect(draft.body.hasSuffix("Mit freundlichen Grüßen\n\n\n" + ContactComposer.closingSentence))
        for field in ContactField.allCases where !ContactComposer.defaultFields.contains(field) {
            for marker in Sample.markers[field] ?? [] {
                #expect(!draft.body.contains(marker), "\(field) erscheint ohne Auswahl: \(marker)")
            }
        }
    }

    @Test func closingSentenceMatchesSpec() {
        #expect(ContactComposer.closingSentence
            == "Diese Nachricht wurde mit der App Studienfinder vorbereitet; die Angaben stammen von mir selbst.")
    }

    @Test(arguments: ContactField.allCases)
    func unselectedFieldNeverAppears(field: ContactField) throws {
        let without = try Sample.draft(fields: Set(ContactField.allCases).subtracting([field]))
        for marker in Sample.markers[field] ?? [] {
            #expect(!without.body.contains(marker), "\(field) erscheint ohne Auswahl: \(marker)")
        }
        let only = try Sample.draft(fields: [field])
        for marker in Sample.markers[field] ?? [] {
            #expect(only.body.contains(marker), "\(field) fehlt trotz Auswahl: \(marker)")
        }
        for (other, markers) in Sample.markers where other != field {
            for marker in markers {
                #expect(!only.body.contains(marker), "\(other) erscheint, obwohl nur \(field) gewählt ist: \(marker)")
            }
        }
    }

    @Test func allFieldsTextHasNoCodesOrUnlistedData() throws {
        let draft = try Sample.draft(fields: Set(ContactField.allCases))
        for forbidden in Sample.neverInBody {
            #expect(!draft.body.contains(forbidden), "nicht erlaubt im Text: \(forbidden)")
        }
        #expect(draft.body.contains("- Alter: 61 Jahre"))
        #expect(draft.body.contains("- Geschlecht: weiblich"))
        #expect(draft.body.contains(
            "- Stadium/Ausbreitung: UICC IVA, M1b; metastasiert, messbare Erkrankung (RECIST); keine Hirnmetastasen"))
        #expect(draft.body.contains("- Biomarker: EGFR mutiert (exon 19 deletion); PD-L1 positiv (10 %)"))
        #expect(draft.body.contains("- Bisherige Therapien: Bestrahlung Knochenmetastase (09/2026)"))
        #expect(draft.body.contains("- Allgemeinzustand: ECOG 1 (11/2026)"))
        #expect(draft.body.contains("- Wohnort: Köln"))
    }

    @Test func textMakesNoEligibilityClaims() throws {
        let body = try Sample.draft(fields: Set(ContactField.allCases)).body.lowercased()
        for word in ["geeignet", "passend", "passt", "empfohlen", "empfehl", "chance", "heilung", "wirksam"] {
            #expect(!body.contains(word), "Formulierung nicht erlaubt: \(word)")
        }
    }

    @Test func openCriteriaArePhrasedAsQuestions() throws {
        let questions = ContactComposer.openCriterionQuestions(Sample.match())
        #expect(questions == [
            "Ist das Einschlusskriterium „Messbare Erkrankung nach RECIST 1.1“ bei mir erfüllt?",
            "Ist das Einschlusskriterium „Vorbehandlung mit Osimertinib“ bei mir erfüllt?",
            "Trifft das Ausschlusskriterium „Aktive Hirnmetastasen“ auf mich zu?",
        ])
        let body = try Sample.draft(fields: [.openCriteria]).body
        #expect(body.contains(
            "Bei folgenden Kriterien konnte ich nicht selbst einschätzen, ob sie auf mich zutreffen:\n- Ist das"))
    }

    @Test func emptySectionsAreOmitted() throws {
        var profile = try Sample.profile()
        profile.biomarkers = []
        let match = TrialMatch(nctId: "NCT09999999", title: "T", status: .eligible, cohort: nil, results: [])
        let draft = ContactComposer.draft(
            trial: Sample.trial(), match: match, profile: profile, placeName: nil, fields: [.biomarkers, .openCriteria],
            site: nil, refDate: Sample.refDate)
        #expect(!draft.body.contains("Einige Angaben zu mir"))
        #expect(!draft.body.contains("Kriterien"))
        #expect(!draft.body.contains("Studienzentrum"))
    }

    @Test func noTherapiesOnlyWhenConfirmedComplete() throws {
        var profile = try Sample.profile()
        profile.therapies = []
        let confirmed = ContactComposer.draft(
            trial: Sample.trial(), match: Sample.match(), profile: profile, placeName: nil, fields: [.priorTherapies],
            site: nil, refDate: Sample.refDate)
        #expect(confirmed.body.contains("- Bisherige Therapien: keine"))

        profile.completeness = nil
        let unconfirmed = ContactComposer.draft(
            trial: Sample.trial(), match: Sample.match(), profile: profile, placeName: nil, fields: [.priorTherapies],
            site: nil, refDate: Sample.refDate)
        #expect(!unconfirmed.body.contains("Bisherige Therapien"))
    }

    @Test func performanceStatusUsesLatestPerformanceScoresOnly() throws {
        var profile = try Sample.profile()
        profile.scores = [
            ProfileScore(scale: "ECOG", value: 2, date: "2026-05-01"),
            ProfileScore(scale: "ECOG", value: 1, date: "2026-11-24"),
            ProfileScore(scale: "ALSFRS_R", value: 39, date: "2026-11-12"),
            ProfileScore(scale: "PHQ9", value: 14, date: "2026-11-12"),
            ProfileScore(scale: "MMSE", value: 27),
        ]
        let draft = ContactComposer.draft(
            trial: Sample.trial(), match: Sample.match(), profile: profile, placeName: nil,
            fields: Set(ContactField.allCases), site: nil, refDate: Sample.refDate)
        #expect(draft.body.contains("- Allgemeinzustand: ECOG 1 (11/2026); ALSFRS-R 39 von 48 (11/2026)"))
        for forbidden in ["ECOG 2", "PHQ", "MMSE", "14", "27"] {
            #expect(!draft.body.contains(forbidden), "nicht erlaubt im Text: \(forbidden)")
        }
    }

    @Test func ageUsesReferenceDate() throws {
        let profile = try Sample.profile()
        func age(_ date: CalendarDate) -> Bool {
            ContactComposer.draft(
                trial: Sample.trial(), match: Sample.match(), profile: profile, placeName: nil, fields: [.age],
                site: nil, refDate: date
            ).body.contains("- Alter: 61 Jahre")
        }
        #expect(age(CalendarDate(year: 2026, month: 6, day: 14)))
        #expect(!age(CalendarDate(year: 2026, month: 6, day: 13)))
    }

    // MARK: Empfänger

    @Test func recipientPrefersSiteThenCentralContact() {
        #expect(ContactComposer.recipient(trial: Sample.trial(), site: Sample.site) == "studie@uniklinik-beispiel.de")
        #expect(ContactComposer.recipient(trial: Sample.trial(), site: nil) == "central@sponsor-example.com")
        let siteWithoutMail = Site(facility: "Klinik", contacts: [Contact(name: "Team", phone: "+49 30 000")])
        #expect(ContactComposer.recipient(trial: Sample.trial(), site: siteWithoutMail) == "central@sponsor-example.com")
        #expect(ContactComposer.recipient(trial: Sample.trial(central: []), site: nil) == nil)
        #expect(ContactComposer.recipient(
            trial: Sample.trial(central: [Contact(email: "keine adresse"), Contact(email: " ok@klinik.de ")]),
            site: nil) == "ok@klinik.de")
    }

    // MARK: mailto

    @Test func mailtoEncodesUmlautsNewlinesAndReservedCharacters() throws {
        let draft = ContactDraft(
            recipient: "studie@uniklinik-beispiel.de", subject: "Anfrage zur Studie NCT09999999",
            body: "Grüße an Äöü ß\nZeile 2 & mehr = 100 % + x?#")
        let url = try #require(ContactComposer.mailtoURL(draft))
        let text = url.absoluteString

        #expect(text.hasPrefix("mailto:studie@uniklinik-beispiel.de?subject=Anfrage%20zur%20Studie%20NCT09999999&body="))
        #expect(text.contains("Gr%C3%BC%C3%9Fe%20an%20%C3%84%C3%B6%C3%BC%20%C3%9F%0D%0AZeile%202%20%26%20mehr%20%3D%20100%20%25%20%2B%20x%3F%23"))
        #expect(!text.contains("+"))
        #expect(!text.contains("\n"))

        let components = try #require(URLComponents(url: url, resolvingAgainstBaseURL: false))
        #expect(components.scheme == "mailto")
        #expect(components.path == "studie@uniklinik-beispiel.de")
        let items = Dictionary(uniqueKeysWithValues: (components.queryItems ?? []).map { ($0.name, $0.value ?? "") })
        #expect(items["subject"] == draft.subject)
        #expect(items["body"] == "Grüße an Äöü ß\r\nZeile 2 & mehr = 100 % + x?#")
    }

    @Test func mailtoNormalizesLineBreaksAndSubject() throws {
        let draft = ContactDraft(recipient: nil, subject: "Zeile 1\nZeile 2", body: "a\r\nb\rc\nd")
        let text = try #require(ContactComposer.mailtoURL(draft)).absoluteString
        #expect(text == "mailto:?subject=Zeile%201%20Zeile%202&body=a%0D%0Ab%0D%0Ac%0D%0Ad")
    }

    @Test func mailtoOfFullDraftRoundTrips() throws {
        let draft = try Sample.draft(fields: Set(ContactField.allCases))
        let url = try #require(ContactComposer.mailtoURL(draft))
        let components = try #require(URLComponents(url: url, resolvingAgainstBaseURL: false))
        let body = components.queryItems?.first { $0.name == "body" }?.value
        #expect(body == draft.body.replacingOccurrences(of: "\n", with: "\r\n"))
    }

    @Test func mailtoRejectsImplausibleRecipientAndEncodesSpecialCharacters() throws {
        let injected = ContactDraft(recipient: "studie@klinik.de?bcc=x@example.com", subject: "S", body: "B")
        #expect(ContactComposer.mailtoURL(injected) == nil)
        #expect(ContactComposer.mailtoURL(ContactDraft(recipient: "kein mail", subject: "S", body: "B")) == nil)

        let special = ContactDraft(recipient: "a&b+studie@klinik.de", subject: "S", body: "B")
        let text = try #require(ContactComposer.mailtoURL(special)).absoluteString
        #expect(text.hasPrefix("mailto:a%26b+studie@klinik.de?subject=S&body=B"))
    }

    // MARK: Hinweis außerhalb der EU

    @Test(arguments: [
        ("studie@uniklinik-koeln.de", false),
        ("Studie@Klinik.AT ", false),
        ("trial@hopital.fr", false),
        ("info@ema.europa.eu", false),
        ("kontakt@klinik.berlin", false),
        ("post@sykehus.no", false),
        ("trials@sponsor.com", true),
        ("contact@example.US", true),
        ("info@kantonsspital.ch", true),
        ("study@nhs.net", true),
        ("research@university.edu", true),
        ("trials@hospital.co.uk", true),
        ("keine-adresse", false),
        ("", false),
    ])
    func outsideEUHeuristic(email: String, expected: Bool) {
        #expect(ContactComposer.isLikelyOutsideEU(email: email) == expected)
    }

    @Test func fieldLabelsAreGerman() {
        #expect(ContactField.allCases.allSatisfy { !$0.labelDE.isEmpty })
        #expect(ContactField.priorTherapies.labelDE == "Bisherige Therapien")
    }
}
