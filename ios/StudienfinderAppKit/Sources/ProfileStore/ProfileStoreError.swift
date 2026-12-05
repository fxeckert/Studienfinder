import Foundation

/// Fehler beim Lesen, Schreiben, Exportieren oder Importieren des Profils.
///
/// Keychain- und Dateisystemfehler (z. B. Gerät gesperrt, Speicher voll) werden unverändert weitergereicht,
/// damit die App sie von einer beschädigten Datei unterscheiden kann.
public enum ProfileStoreError: Error, Sendable, Equatable {
    /// Datei beschädigt, unvollständig, kein Studienfinder-Container oder ohne passenden Schlüssel nicht lesbar.
    case corrupt
    /// Der Wiederherstellungscode passt nicht zur Exportdatei (oder ist falsch geformt).
    case wrongRecoveryCode
    /// Container einer neueren App-Version.
    case unsupportedVersion
    /// Es gibt noch kein gespeichertes Profil (z. B. beim Export).
    case noProfile
}

extension ProfileStoreError: LocalizedError {
    public var errorDescription: String? {
        switch self {
        case .corrupt:
            "Die Profildaten sind beschädigt oder können auf diesem Gerät nicht gelesen werden."
        case .wrongRecoveryCode:
            "Der Wiederherstellungscode passt nicht zu dieser Datei. Bitte prüfen Sie Ihre Eingabe."
        case .unsupportedVersion:
            "Diese Datei stammt von einer neueren Version der App. Bitte aktualisieren Sie die App."
        case .noProfile:
            "Es ist noch kein Profil gespeichert."
        }
    }
}
