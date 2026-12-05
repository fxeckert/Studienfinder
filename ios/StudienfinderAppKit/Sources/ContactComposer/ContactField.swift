/// Angaben, die die Nutzerin oder der Nutzer in die Kontakt-Vorlage übernehmen kann.
///
/// Die Reihenfolge von `allCases` ist auch die Reihenfolge im Text und in der Feldauswahl.
public enum ContactField: String, CaseIterable, Sendable {
    case age, sex, diagnosis, stage, biomarkers, priorTherapies, performanceStatus, openCriteria, place

    /// Beschriftung für die Feldauswahl.
    public var labelDE: String {
        switch self {
        case .age: "Alter"
        case .sex: "Geschlecht"
        case .diagnosis: "Diagnose"
        case .stage: "Stadium und Ausbreitung"
        case .biomarkers: "Biomarker"
        case .priorTherapies: "Bisherige Therapien"
        case .performanceStatus: "Allgemeinzustand (z. B. ECOG)"
        case .openCriteria: "Offene Kriterien als Fragen"
        case .place: "Wohnort"
        }
    }
}

/// Entwurf einer E-Mail an ein Studienzentrum. Die Nutzerin oder der Nutzer sieht und bearbeitet ihn vor dem Senden.
public struct ContactDraft: Sendable, Equatable {
    public var recipient: String?
    public var subject: String
    public var body: String

    public init(recipient: String?, subject: String, body: String) {
        self.recipient = recipient
        self.subject = subject
        self.body = body
    }
}
