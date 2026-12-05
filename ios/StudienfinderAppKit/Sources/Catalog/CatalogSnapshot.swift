import Foundation
import StudienfinderCore

/// Geprüfter, entpackter Katalogstand, wie ihn die App verwendet.
public struct CatalogSnapshot: Sendable {
    /// Herkunft des Snapshots.
    public enum Source: String, Sendable, Hashable {
        /// Start-Snapshot aus dem App-Bundle.
        case bundled
        /// Früher heruntergeladener Stand aus `Library/Caches/Catalog`.
        case cached
        /// Soeben vom CDN geladener Stand.
        case downloaded
    }

    public let manifest: Manifest
    /// Alle lesbaren Studien, ohne gesperrte Studien (`suppressed_trials`).
    public let trials: [TrialEntry]
    /// Gesperrte Studien mit Grund (für „Über die Daten“).
    public let suppressed: [SuppressedTrial]
    /// Ortsliste für die Wohnortwahl.
    public let places: [Place]
    /// Inhalt von `NOTICE.txt` (Quellen & Lizenzen); leer, falls die Datei defekt war (siehe `issues`).
    public let noticeText: String
    public let source: Source
    /// Teile des Releases, die nicht geladen werden konnten (z. B. ein defektes Paket). Leer = vollständig.
    /// Studien aus defekten Paketen fehlen in `trials`; der übrige Katalog bleibt nutzbar.
    public let issues: [CatalogIssue]

    public init(
        manifest: Manifest, trials: [TrialEntry], suppressed: [SuppressedTrial], places: [Place],
        noticeText: String, source: Source, issues: [CatalogIssue] = []
    ) {
        self.manifest = manifest
        self.trials = trials
        self.suppressed = suppressed
        self.places = places
        self.noticeText = noticeText
        self.source = source
        self.issues = issues
    }

    /// Datenstand der Registerdaten (`data_as_of`).
    public var dataAsOf: CalendarDate? { CalendarDate(iso: manifest.dataAsOf) }

    /// Zeitpunkt, ab dem der Datenstand als veraltet gilt (`expires_at`); `nil`, wenn unlesbar.
    public var expiresAt: Date? { Timestamp.parse(manifest.expiresAt) }

    /// `expires_at` liegt in der Vergangenheit → Hinweis „Datenstand veraltet“ (Daten bleiben nutzbar).
    public var isExpired: Bool { isExpired(at: Date()) }

    /// Wie `isExpired`, zu einem bestimmten Zeitpunkt. Unlesbares `expires_at` gilt als abgelaufen.
    public func isExpired(at date: Date) -> Bool {
        guard let expiresAt else { return true }
        return expiresAt < date
    }

    /// Hinweisbanner, die zum Zeitpunkt `date` gelten.
    public func activeNotices(at date: Date = Date()) -> [Notice] {
        manifest.notices.filter { $0.isActive(at: date) }
    }

    /// `true`, wenn alle Pakete, die Ortsliste und `NOTICE.txt` geladen wurden.
    public var isComplete: Bool { issues.isEmpty }

    /// Zahl der Studien laut Manifest, die wegen defekter Pakete oder unlesbarer Einträge fehlen.
    public var missingTrialCount: Int {
        issues.reduce(0) { sum, issue in
            if case .pack(_, let trialCount) = issue.part { return sum + trialCount }
            return sum
        }
    }
}

/// Ein Teil des Releases, der nicht geladen werden konnte.
public struct CatalogIssue: Sendable, Equatable {
    public enum Part: Sendable, Equatable {
        /// Studienpaket (`id` aus dem Manifest, z. B. `shard-03`) mit der Zahl der fehlenden Studien
        /// (ganzes Paket defekt: alle Studien des Pakets; einzelne Studien unlesbar: nur diese).
        case pack(id: String, trialCount: Int)
        case places
        case notice
    }

    public let part: Part
    public let error: CatalogError

    public init(part: Part, error: CatalogError) {
        self.part = part
        self.error = error
    }
}
