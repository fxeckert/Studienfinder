import Foundation

/// Fehler beim Laden oder Aktualisieren des Studienkatalogs.
public enum CatalogError: Error, Sendable, Equatable {
    /// Signatur ungültig, Schlüssel unbekannt (`key_id` nicht vertrauenswürdig) oder Signatur unlesbar.
    case signatureInvalid
    /// SHA-256 einer Datei stimmt nicht mit dem Manifest überein (Wert: Pfad aus dem Manifest).
    case hashMismatch(String)
    /// Angebotener Stand ist älter als der bereits akzeptierte.
    case rollback(current: Int, offered: Int)
    /// Angebotener, noch nie akzeptierter Stand ist bereits abgelaufen (`expires_at` vorbei oder unlesbar) –
    /// Schutz gegen das Wiedereinspielen alter, gültig signierter Releases.
    case expired(expiresAt: String)
    /// Unbekanntes `format`, `manifest_version`, Paketformat oder nicht unterstützte `rule_schema_version`
    /// (Release für eine neuere App, obwohl `min_app_version` das nicht verlangt). Wie `appTooOld`: Der Stand wird
    /// nicht übernommen, der bisherige bleibt.
    case unsupportedFormat(String)
    /// `min_app_version` ist höher als die installierte App-Version.
    case appTooOld(required: String)
    /// Übertragungsfehler (offline, Zeitüberschreitung, HTTP-Fehler).
    case network(String)
    /// Datei fehlt, ist unlesbar oder inhaltlich defekt.
    case corrupt(String)
}

extension CatalogError: LocalizedError {
    public var errorDescription: String? {
        switch self {
        case .signatureInvalid:
            "Die Echtheit der Studiendaten konnte nicht bestätigt werden."
        case .hashMismatch(let path):
            "Eine Datei der Studiendaten ist beschädigt (Prüfsumme stimmt nicht: \(path))."
        case .rollback(let current, let offered):
            "Der angebotene Datenstand (\(offered)) ist älter als der vorhandene (\(current)) und wurde nicht übernommen."
        case .expired(let expiresAt):
            "Der angebotene Datenstand ist bereits abgelaufen (\(expiresAt)) und wurde nicht übernommen."
        case .unsupportedFormat(let detail):
            "Das Format der Studiendaten wird von dieser App-Version nicht unterstützt (\(detail)). Bitte aktualisieren Sie die App."
        case .appTooOld(let required):
            "Für die aktuellen Studiendaten ist App-Version \(required) oder neuer nötig. Bitte aktualisieren Sie die App."
        case .network(let detail):
            "Die Studiendaten konnten nicht geladen werden. Bitte prüfen Sie die Internetverbindung. (\(detail))"
        case .corrupt(let detail):
            "Die Studiendaten sind unvollständig oder beschädigt (\(detail))."
        }
    }
}
