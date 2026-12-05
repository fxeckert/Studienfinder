import CryptoKit
import Foundation
import StudienfinderCore

/// Verschlüsselter, rein lokaler Profilspeicher.
///
/// - Profil als AES-256-GCM-Container; der Schlüssel liegt im Keychain (nur dieses Gerät, nur entsperrt).
/// - Jedes Speichern schreibt atomar, mit Dateischutz `complete` (iOS) und setzt `isExcludedFromBackup` neu,
///   weil ein atomarer Schreibvorgang eine neue Datei anlegt und Ressourcenwerte der alten verloren gehen.
/// - Kein automatisches Backup: Sicherung nur über `exportEncrypted()` mit Wiederherstellungscode.
///
/// Der Ordner gehört exklusiv dem `ProfileStore`.
public actor ProfileStore {
    /// Name der verschlüsselten Profildatei im Profilordner.
    public static let fileName = "profile.sfprofile"
    /// Dateiendung für Exportdateien.
    public static let exportFileExtension = "studienfinder"
    /// `UserDefaults`-Schlüssel des Merkers „App wurde auf diesem Gerät schon gestartet“.
    public static let installationMarkerKey = "profileStore.installationMarker"

    /// Standardordner: `Application Support/Profile`.
    public static var defaultDirectory: URL {
        URL.applicationSupportDirectory.appending(path: "Profile", directoryHint: .isDirectory)
    }

    private let directory: URL
    private let keyStore: any KeyStore
    private static let keyByteCount = 32

    public init(directory: URL? = nil, keyStore: any KeyStore = KeychainKeyStore()) {
        self.directory = directory ?? Self.defaultDirectory
        self.keyStore = keyStore
    }

    private var fileURL: URL { Self.fileURL(in: directory) }

    // MARK: - Lesen und Schreiben

    /// Gespeicherter Zustand oder `nil`, wenn noch kein Profil existiert.
    ///
    /// Wirft `ProfileStoreError.corrupt`, wenn die Datei beschädigt ist oder der Schlüssel fehlt (dann ist sie
    /// dauerhaft unlesbar), `.unsupportedVersion` bei einem neueren Container. Lesefehler des Dateisystems
    /// (z. B. Gerät gesperrt) werden unverändert weitergereicht.
    public func load() throws -> StoredState? {
        guard FileManager.default.fileExists(atPath: fileURL.path(percentEncoded: false)) else { return nil }
        let data = try Data(contentsOf: fileURL)
        guard let keyData = try keyStore.loadKey(), keyData.count == Self.keyByteCount else {
            throw ProfileStoreError.corrupt
        }
        let plaintext = try ProfileContainer.open(data, key: SymmetricKey(data: keyData))
        return try StoredState.decodePayload(plaintext)
    }

    /// Verschlüsselt und speichert den Zustand (atomar, Dateischutz `complete`, vom Backup ausgeschlossen).
    public func save(_ state: StoredState) throws {
        try prepareDirectory()
        let key = try existingOrNewKey()
        let sealed = try ProfileContainer.seal(try state.encodedPayload(), key: key)
        var options: Data.WritingOptions = [.atomic]
        #if os(iOS)
        options.insert(.completeFileProtection)
        #endif
        try sealed.write(to: fileURL, options: options)
        try Self.excludeFromBackup(fileURL)
    }

    /// Löscht Schlüssel und Profildatei. Zuerst den Schlüssel: Ohne ihn ist eine Restdatei nicht mehr lesbar.
    public func deleteAll() throws {
        var firstError: (any Error)?
        do {
            try keyStore.deleteKey()
        } catch {
            firstError = error
        }
        do {
            if FileManager.default.fileExists(atPath: fileURL.path(percentEncoded: false)) {
                try FileManager.default.removeItem(at: fileURL)
            }
        } catch {
            firstError = firstError ?? error
        }
        if let firstError { throw firstError }
    }

    // MARK: - Export und Import

    /// Verschlüsselt das gespeicherte Profil mit einem eigenen Zufallsschlüssel für die Weitergabe als Datei.
    ///
    /// - Returns: Dateiinhalt (Endung `exportFileExtension`) und Wiederherstellungscode
    ///   (26 Zeichen Base32 in Vierergruppen). Ohne den Code ist die Datei nicht lesbar.
    /// - Throws: `ProfileStoreError.noProfile`, wenn noch kein Profil gespeichert ist.
    public func exportEncrypted() throws -> (file: Data, recoveryCode: String) {
        guard let state = try load() else { throw ProfileStoreError.noProfile }
        let secret = RecoveryCode.generateSecret()
        let file = try ExportContainer.seal(try state.encodedPayload(), secret: secret)
        return (file, RecoveryCode.format(secret))
    }

    /// Entschlüsselt eine Exportdatei, ersetzt damit das lokale Profil und gibt den Zustand zurück.
    ///
    /// - Throws: `.wrongRecoveryCode`, `.corrupt` oder `.unsupportedVersion`. Das lokale Profil bleibt bei
    ///   einem Fehler unverändert.
    public func importEncrypted(_ file: Data, recoveryCode: String) throws -> StoredState {
        let state = try Self.decryptExport(file, recoveryCode: recoveryCode)
        try save(state)
        return state
    }

    /// Entschlüsselt eine Exportdatei, ohne etwas zu speichern (z. B. für eine Rückfrage vor dem Ersetzen).
    public static func decryptExport(_ file: Data, recoveryCode: String) throws(ProfileStoreError) -> StoredState {
        guard let secret = RecoveryCode.secret(from: recoveryCode) else { throw .wrongRecoveryCode }
        let plaintext = try ExportContainer.open(file, secret: secret)
        return try StoredState.decodePayload(plaintext)
    }

    // MARK: - Neuinstallation

    /// Entfernt nach einer Neuinstallation einen verwaisten Keychain-Schlüssel.
    ///
    /// Keychain-Einträge überleben das Löschen der App, `UserDefaults` und Dateien nicht. Fehlt der Merker in
    /// `defaults`, ist dies der erste Start dieser Installation: Ein vorhandener Schlüssel ohne Profildatei gehört
    /// zu einer früheren Installation und wird gelöscht. Liegt eine Profildatei vor, bleibt der Schlüssel erhalten.
    /// Vor dem ersten Zugriff auf den `ProfileStore` aufrufen.
    ///
    /// - Returns: `true`, wenn ein verwaister Schlüssel gelöscht wurde.
    @discardableResult
    public static func cleanUpOrphanedKeyIfFirstLaunch(
        defaults: UserDefaults,
        keyStore: any KeyStore,
        directory: URL? = nil
    ) -> Bool {
        guard !defaults.bool(forKey: installationMarkerKey) else { return false }
        let profileFile = fileURL(in: directory ?? defaultDirectory)
        var removed = false
        if !FileManager.default.fileExists(atPath: profileFile.path(percentEncoded: false)) {
            do {
                if try keyStore.loadKey() != nil {
                    try keyStore.deleteKey()
                    removed = true
                }
            } catch {
                // Keychain gerade nicht verfügbar: Merker nicht setzen, beim nächsten Start erneut versuchen.
                return false
            }
        }
        defaults.set(true, forKey: installationMarkerKey)
        return removed
    }

    // MARK: - Hilfen

    private static func fileURL(in directory: URL) -> URL {
        directory.appending(path: fileName, directoryHint: .notDirectory)
    }

    /// Vorhandener Schlüssel oder ein neuer, wenn noch keiner (oder ein unbrauchbarer) gespeichert ist.
    /// Fehler des Keychains (z. B. gesperrt) brechen ab, damit nie ein lesbares Profil überschrieben wird.
    private func existingOrNewKey() throws -> SymmetricKey {
        if let data = try keyStore.loadKey(), data.count == Self.keyByteCount {
            return SymmetricKey(data: data)
        }
        let key = SymmetricKey(size: .bits256)
        try keyStore.saveKey(key.withUnsafeBytes { Data($0) })
        return key
    }

    private func prepareDirectory() throws {
        let manager = FileManager.default
        if !manager.fileExists(atPath: directory.path(percentEncoded: false)) {
            #if os(iOS)
            try manager.createDirectory(
                at: directory, withIntermediateDirectories: true,
                attributes: [.protectionKey: FileProtectionType.complete])
            #else
            try manager.createDirectory(at: directory, withIntermediateDirectories: true)
            #endif
        }
        try Self.excludeFromBackup(directory)
    }

    private static func excludeFromBackup(_ url: URL) throws {
        var url = url
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try url.setResourceValues(values)
    }
}
