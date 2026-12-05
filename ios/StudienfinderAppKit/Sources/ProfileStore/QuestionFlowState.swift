import Foundation

/// Fortschritt des Fragenflusses auf „Mein Weg“.
///
/// Enthält keine Gesundheitsdaten außer den Antworten auf Weichen-Fragen (`gateAnswers`); die eigentlichen Angaben
/// stehen im Profil. Liegt verschlüsselt im `StoredState` wie das Profil, nie in `UserDefaults`.
///
/// Frage-IDs sind ab dem ersten Release stabil. IDs, die eine neuere App-Version nicht mehr kennt, bleiben gespeichert
/// und werden beim Zählen des Fortschritts ignoriert.
///
/// Tolerantes Decodieren: Jedes Feld wird einzeln gelesen; ein fehlendes oder falsch typisiertes Feld ergibt den
/// Standardwert, ohne die übrigen Felder (oder das Profil) zu kosten.
public struct QuestionFlowState: Codable, Sendable, Equatable {
    /// Beantwortete Frage-IDs, sortiert und ohne Duplikate.
    public var answeredQuestionIDs: [String]
    /// Antworten auf Weichen-Fragen: Frage-ID → "yes" | "no" | "unknown".
    public var gateAnswers: [String: String]
    /// Frage, bei der „Weiter“ fortsetzt; `nil` = vorne bzw. nach Fortschritt.
    public var resumeQuestionID: String?

    /// `answeredQuestionIDs` wird sortiert und von Duplikaten befreit.
    public init(answeredQuestionIDs: [String] = [], gateAnswers: [String: String] = [:], resumeQuestionID: String? = nil) {
        self.answeredQuestionIDs = Self.normalized(answeredQuestionIDs)
        self.gateAnswers = gateAnswers
        self.resumeQuestionID = resumeQuestionID
    }

    /// Fügt `id` ein; die Liste bleibt sortiert und ohne Duplikate.
    public mutating func markAnswered(_ id: String) {
        guard !isAnswered(id) else { return }
        answeredQuestionIDs = Self.normalized(answeredQuestionIDs + [id])
    }

    public func isAnswered(_ id: String) -> Bool {
        answeredQuestionIDs.contains(id)
    }

    private static func normalized(_ ids: [String]) -> [String] {
        Array(Set(ids)).sorted()
    }

    private enum CodingKeys: String, CodingKey {
        case answeredQuestionIDs = "answered_question_ids"
        case gateAnswers = "gate_answers"
        case resumeQuestionID = "resume_question_id"
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            answeredQuestionIDs: (try? container.decodeIfPresent([String].self, forKey: .answeredQuestionIDs)) ?? [],
            gateAnswers: (try? container.decodeIfPresent([String: String].self, forKey: .gateAnswers)) ?? [:],
            resumeQuestionID: try? container.decodeIfPresent(String.self, forKey: .resumeQuestionID))
    }

    /// Schreibt alle drei Schlüssel immer, auch leer (`resume_question_id` dann als `null`): deterministisch und testbar.
    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(answeredQuestionIDs, forKey: .answeredQuestionIDs)
        try container.encode(gateAnswers, forKey: .gateAnswers)
        if let resumeQuestionID {
            try container.encode(resumeQuestionID, forKey: .resumeQuestionID)
        } else {
            try container.encodeNil(forKey: .resumeQuestionID)
        }
    }
}
