import Foundation

// Datenmodelle des signierten Manifests. Feldnamen und Struktur entsprechen exakt
// `backend/studienfinder/publish.py` (JSON in snake_case, hier camelCase über `convertFromSnakeCase`).

/// Inhaltsverzeichnis eines Katalog-Releases (`manifest.json`). Genau die Bytes dieser Datei sind signiert.
public struct Manifest: Codable, Sendable, Hashable {
    /// Immer `studienfinder-manifest`.
    public let format: String
    public let manifestVersion: Int
    /// Steigt mit jedem Release; die App akzeptiert nur höhere Werte (Rollback-Schutz).
    public let sequence: Int
    /// ISO-8601-Zeitstempel mit Zeitzone, z. B. `2026-12-04T23:58:47+00:00`.
    public let generatedAt: String
    /// Danach gilt der Datenstand als veraltet (Hinweis in der App, keine Sperre).
    public let expiresAt: String
    /// Datenstand der Registerdaten, `YYYY-MM-DD`.
    public let dataAsOf: String
    public let ruleSchemaVersion: String
    public let packFormatVersion: Int
    /// Mindestversion der App (semantische Version), sonst `CatalogError.appTooOld`.
    public let minAppVersion: String
    public let appStatus: AppStatus
    public let notices: [Notice]
    public let suppressedTrials: [SuppressedTrial]
    public let trialCount: Int
    public let packs: [PackRef]
    public let places: PlacesRef
    public let noticeFile: FileRef
    public let sources: [Source]
    /// Erste 16 Hex-Zeichen von SHA-256 über den öffentlichen Ed25519-Schlüssel.
    public let keyId: String

    /// Eine Datenquelle des Katalogs (z. B. ClinicalTrials.gov).
    ///
    /// Als `Manifest.Source` verschachtelt, weil `CatalogSnapshot.Source` die Herkunft eines Snapshots beschreibt.
    public struct Source: Codable, Sendable, Hashable {
        public let name: String
        public let url: String
        public let retrievedAt: String?
        public let termsUrl: String?

        public init(name: String, url: String, retrievedAt: String? = nil, termsUrl: String? = nil) {
            self.name = name
            self.url = url
            self.retrievedAt = retrievedAt
            self.termsUrl = termsUrl
        }
    }
}

/// Betriebszustand aus dem Manifest (Notabschaltung). Wird in der App sichtbar angezeigt.
public struct AppStatus: Codable, Sendable, Hashable {
    /// `normal` | `degraded` | `disabled`
    public let mode: String
    public let messageDe: String

    public init(mode: String, messageDe: String) {
        self.mode = mode
        self.messageDe = messageDe
    }

    /// Notabschaltung: Ergebnisse dürfen nicht angezeigt werden.
    public var isDisabled: Bool { mode == "disabled" }
    /// Eingeschränkter Betrieb: Ergebnisse mit Hinweis `messageDe`.
    public var isDegraded: Bool { mode == "degraded" }
}

/// Hinweisbanner aus dem Manifest.
public struct Notice: Codable, Sendable, Identifiable, Hashable {
    public let id: String
    /// z. B. `info`, `warning`, `critical`
    public let severity: String
    public let titleDe: String
    public let bodyDe: String
    /// `YYYY-MM-DD` (gilt bis einschließlich dieses Tages) oder ISO-8601-Zeitstempel; `nil` = unbefristet.
    public let validUntil: String?

    public init(id: String, severity: String, titleDe: String, bodyDe: String, validUntil: String? = nil) {
        self.id = id
        self.severity = severity
        self.titleDe = titleDe
        self.bodyDe = bodyDe
        self.validUntil = validUntil
    }

    /// Ob der Hinweis zum Zeitpunkt `date` noch gilt. Unlesbare Angaben gelten als aktiv (lieber zu viel Hinweis).
    public func isActive(at date: Date = Date(), calendar: Calendar = .current) -> Bool {
        guard let validUntil else { return true }
        if validUntil.count == 10 {  // reines Datum, inklusive dieses Tages
            let parts = calendar.dateComponents([.year, .month, .day], from: date)
            let today = String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
            return today <= validUntil
        }
        guard let end = Timestamp.parse(validUntil) else { return true }
        return date <= end
    }
}

/// Gesperrte Studie (z. B. gemeldete Fehlregel). Erscheint nicht in den Ergebnissen, aber in „Über die Daten“.
public struct SuppressedTrial: Codable, Sendable, Hashable {
    public let nctId: String
    public let reasonDe: String

    public init(nctId: String, reasonDe: String) {
        self.nctId = nctId
        self.reasonDe = reasonDe
    }
}

/// Verweis auf ein Studienpaket (`packs/<sha256>.json.gz`, inhaltsadressiert).
public struct PackRef: Codable, Sendable, Hashable, Identifiable {
    /// z. B. `shard-03`
    public let id: String
    public let path: String
    public let sha256: String
    public let bytes: Int
    public let trialCount: Int
}

/// Verweis auf die Ortsliste (`places/<sha256>.json.gz`).
public struct PlacesRef: Codable, Sendable, Hashable {
    public let path: String
    public let sha256: String
    public let bytes: Int
    public let count: Int
}

/// Verweis auf eine weitere Datei mit Prüfsumme (z. B. `NOTICE.txt`).
public struct FileRef: Codable, Sendable, Hashable {
    public let path: String
    public let sha256: String
}

/// Ort für „Wohnort wählen“ (ohne Standortberechtigung), mittlere Koordinate der Studienzentren dieses Orts.
public struct Place: Codable, Sendable, Identifiable, Hashable {
    public let name: String
    public let lat: Double
    public let lon: Double
    /// Fünfstellige Postleitzahlen der Zentren in diesem Ort.
    public let zips: [String]

    public var id: String { name }

    public init(name: String, lat: Double, lon: Double, zips: [String]) {
        self.name = name
        self.lat = lat
        self.lon = lon
        self.zips = zips
    }
}

// MARK: - Interne Hilfen

extension Manifest {
    /// Decoder für Manifest, Ortsliste und Zustandsdatei (snake_case).
    static func makeDecoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return decoder
    }
}

/// ISO-8601-Zeitstempel aus `publish.py` (`datetime.isoformat()`, mit oder ohne Sekundenbruchteile).
enum Timestamp {
    static func parse(_ string: String) -> Date? {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        if let date = formatter.date(from: string) { return date }
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter.date(from: string)
    }
}
