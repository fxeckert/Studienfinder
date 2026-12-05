import Foundation
import StudienfinderCore

/// Alles, was die App lokal und verschlüsselt über die Nutzerin oder den Nutzer speichert.
public struct StoredState: Codable, Sendable, Equatable {
    public var profile: Profile
    /// `true`, wenn ein fiktives Beispielprofil angezeigt wird.
    public var isExample: Bool
    /// Selbstauskunft-Checkliste: NCT-Nummer → Kriterium-ID → Antwort. Nur lokal gespeichert.
    public var selfAssessment: [String: [String: Bool]]
    /// Gewählter Wohnort aus der Ortsliste des Katalogs.
    public var placeName: String?
    public var updatedAt: Date

    public init(
        profile: Profile,
        isExample: Bool = false,
        selfAssessment: [String: [String: Bool]] = [:],
        placeName: String? = nil,
        updatedAt: Date = Date()
    ) {
        self.profile = profile
        self.isExample = isExample
        self.selfAssessment = selfAssessment
        self.placeName = placeName
        self.updatedAt = updatedAt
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
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(profile, forKey: .profile)
        try container.encode(isExample, forKey: .isExample)
        try container.encode(selfAssessment, forKey: .selfAssessment)
        try container.encodeIfPresent(placeName, forKey: .placeName)
        try container.encode(Self.timestampStyle.format(updatedAt), forKey: .updatedAt)
    }

    private static let timestampStyle = Date.ISO8601FormatStyle(includingFractionalSeconds: true)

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
