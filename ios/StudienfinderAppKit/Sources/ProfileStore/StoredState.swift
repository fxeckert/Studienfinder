import Foundation
import StudienfinderCore

/// Alles, was die App lokal und verschlüsselt über die Nutzerin oder den Nutzer speichert.
///
/// Merkliste, „Weiß nicht“-Notizen und Fortschritt des Fragenflusses sind Gesundheits- bzw. Verhaltensdaten und liegen
/// deshalb hier (verschlüsselt wie das Profil), nie in `UserDefaults`. Export und Import enthalten den ganzen Zustand.
public struct StoredState: Codable, Sendable, Equatable {
    public var profile: Profile
    /// `true`, wenn ein fiktives Beispielprofil angezeigt wird.
    public var isExample: Bool
    /// Selbstauskunft-Checkliste: NCT-Nummer → Kriterium-ID → Antwort. Nur lokal gespeichert.
    public var selfAssessment: [String: [String: Bool]]
    /// Gewählter Wohnort aus der Ortsliste des Katalogs.
    public var placeName: String?
    public var updatedAt: Date
    /// Merkliste: NCT-Nummern, zuletzt gemerkt zuerst, ohne Duplikate.
    public var savedTrialIDs: [String]
    /// Notiz „Weiß nicht“ zur Selbstauskunft: NCT → sortierte Kriterium-IDs (Ja/Nein stehen in `selfAssessment`).
    public var selfAssessmentUnknown: [String: [String]]
    /// Fortschritt des Fragenflusses (keine Gesundheitsdaten außer Weichen-Antworten).
    public var questionFlow: QuestionFlowState

    public init(
        profile: Profile,
        isExample: Bool = false,
        selfAssessment: [String: [String: Bool]] = [:],
        placeName: String? = nil,
        updatedAt: Date = Date(),
        savedTrialIDs: [String] = [],
        selfAssessmentUnknown: [String: [String]] = [:],
        questionFlow: QuestionFlowState = QuestionFlowState()
    ) {
        self.profile = profile
        self.isExample = isExample
        self.selfAssessment = selfAssessment
        self.placeName = placeName
        self.updatedAt = updatedAt
        self.savedTrialIDs = savedTrialIDs
        self.selfAssessmentUnknown = selfAssessmentUnknown
        self.questionFlow = questionFlow
    }

    // Explizite snake_case-Schlüssel wie bei allen Modellen von `StudienfinderJSON` (der keine Schlüsselstrategie
    // verwendet). `updatedAt` wird unabhängig von der Datumsstrategie des Encoders als ISO-8601-Text mit
    // Millisekunden gespeichert.
    private enum CodingKeys: String, CodingKey {
        case profile
        case isExample = "is_example"
        case selfAssessment = "self_assessment"
        case placeName = "place_name"
        case updatedAt = "updated_at"
        case savedTrialIDs = "saved_trial_ids"
        case selfAssessmentUnknown = "self_assessment_unknown"
        case questionFlow = "question_flow"
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        profile = try container.decode(Profile.self, forKey: .profile)
        isExample = try container.decodeIfPresent(Bool.self, forKey: .isExample) ?? false
        selfAssessment = try container.decodeIfPresent([String: [String: Bool]].self, forKey: .selfAssessment) ?? [:]
        placeName = try container.decodeIfPresent(String.self, forKey: .placeName)
        let stamp = try container.decode(String.self, forKey: .updatedAt)
        guard let date = Self.parseTimestamp(stamp) else {
            throw DecodingError.dataCorruptedError(
                forKey: .updatedAt, in: container, debugDescription: "Ungültiger Zeitstempel: \(stamp)")
        }
        updatedAt = date
        // Zusatzfelder tolerant und ohne Versionssprung: Fehlen sie (älteres Format) oder haben sie einen falschen Typ,
        // gilt der leere Standardwert. Ein kaputtes Zusatzfeld darf nie das Profil unlesbar machen (sonst `.corrupt`).
        savedTrialIDs = Self.uniquePreservingOrder(
            (try? container.decodeIfPresent([String].self, forKey: .savedTrialIDs)) ?? [])
        selfAssessmentUnknown = (try? container.decodeIfPresent([String: [String]].self, forKey: .selfAssessmentUnknown)) ?? [:]
        questionFlow = (try? container.decodeIfPresent(QuestionFlowState.self, forKey: .questionFlow)) ?? QuestionFlowState()
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(profile, forKey: .profile)
        try container.encode(isExample, forKey: .isExample)
        try container.encode(selfAssessment, forKey: .selfAssessment)
        try container.encodeIfPresent(placeName, forKey: .placeName)
        try container.encode(Self.timestampStyle.format(updatedAt), forKey: .updatedAt)
        // immer geschrieben, auch leer: deterministisch und testbar
        try container.encode(savedTrialIDs, forKey: .savedTrialIDs)
        try container.encode(selfAssessmentUnknown, forKey: .selfAssessmentUnknown)
        try container.encode(questionFlow, forKey: .questionFlow)
    }

    private static let timestampStyle = Date.ISO8601FormatStyle(includingFractionalSeconds: true)

    /// Erstes Vorkommen gewinnt (die Merkliste steht zuletzt gemerkt zuerst).
    private static func uniquePreservingOrder(_ ids: [String]) -> [String] {
        var seen = Set<String>()
        return ids.filter { seen.insert($0).inserted }
    }

    private static func parseTimestamp(_ text: String) -> Date? {
        (try? timestampStyle.parse(text)) ?? (try? Date.ISO8601FormatStyle().parse(text))
    }
}

extension StoredState {
    /// Klartext für den Container: JSON im snake_case-Format von `StudienfinderJSON`.
    func encodedPayload() throws -> Data {
        try StudienfinderJSON.encoder().encode(self)
    }

    static func decodePayload(_ data: Data) throws(ProfileStoreError) -> StoredState {
        do {
            return try StudienfinderJSON.decoder().decode(StoredState.self, from: data)
        } catch {
            throw .corrupt
        }
    }
}
