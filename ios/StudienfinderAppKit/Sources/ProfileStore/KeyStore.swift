import Foundation
import Security
import Synchronization

/// Ablage für den symmetrischen Profilschlüssel (32 Byte).
///
/// Im Produktivbetrieb liegt er im Keychain (`KeychainKeyStore`), in Tests im Speicher (`InMemoryKeyStore`).
public protocol KeyStore: Sendable {
    /// Gespeicherter Schlüssel oder `nil`, wenn es (noch) keinen gibt.
    func loadKey() throws -> Data?
    /// Speichert den Schlüssel und ersetzt einen vorhandenen.
    func saveKey(_ key: Data) throws
    /// Löscht den Schlüssel. Kein Fehler, wenn keiner vorhanden ist.
    func deleteKey() throws
}

/// Fehler aus den Keychain-Diensten (`OSStatus` der Security-API).
public enum KeychainError: Error, Sendable, Equatable {
    case unexpectedStatus(OSStatus)
    case unexpectedData
}

/// Profilschlüssel im Keychain: nur auf diesem Gerät, nur entsperrt, nie synchronisiert.
///
/// `kSecClassGenericPassword`, `kSecAttrAccessibleWhenUnlockedThisDeviceOnly`, `kSecAttrSynchronizable = false`.
/// Der Schlüssel landet dadurch weder in iCloud noch in Geräte-Backups und ist nach einer Wiederherstellung auf
/// einem anderen Gerät nicht vorhanden.
public struct KeychainKeyStore: KeyStore {
    public let service: String
    private static let account = "profile-key-v1"

    public init(service: String = "de.studienfinder.profile-key") {
        self.service = service
    }

    public func loadKey() throws -> Data? {
        var query = baseQuery
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        switch status {
        case errSecSuccess:
            guard let data = result as? Data else { throw KeychainError.unexpectedData }
            return data
        case errSecItemNotFound:
            return nil
        default:
            throw KeychainError.unexpectedStatus(status)
        }
    }

    public func saveKey(_ key: Data) throws {
        var attributes = baseQuery
        attributes[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        attributes[kSecValueData as String] = key
        let status = SecItemAdd(attributes as CFDictionary, nil)
        switch status {
        case errSecSuccess:
            return
        case errSecDuplicateItem:
            // Vorhandenen Eintrag ersetzen, ohne ihn vorher zu löschen (kein Zeitfenster ohne Schlüssel).
            let update: [String: Any] = [
                kSecValueData as String: key,
                kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly,
            ]
            let updateStatus = SecItemUpdate(baseQuery as CFDictionary, update as CFDictionary)
            guard updateStatus == errSecSuccess else { throw KeychainError.unexpectedStatus(updateStatus) }
        default:
            throw KeychainError.unexpectedStatus(status)
        }
    }

    public func deleteKey() throws {
        let status = SecItemDelete(baseQuery as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw KeychainError.unexpectedStatus(status)
        }
    }

    private var baseQuery: [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: Self.account,
            kSecAttrSynchronizable as String: false,
            // Auf macOS sonst der alte dateibasierte Keychain; auf iOS ohne Wirkung.
            kSecUseDataProtectionKeychain as String: true,
        ]
    }
}

/// Schlüsselablage im Arbeitsspeicher, für Tests und Vorschauen.
public final class InMemoryKeyStore: KeyStore, Sendable {
    private let storage: Mutex<Data?>

    public init(key: Data? = nil) {
        storage = Mutex(key)
    }

    public func loadKey() throws -> Data? {
        storage.withLock { $0 }
    }

    public func saveKey(_ key: Data) throws {
        storage.withLock { $0 = key }
    }

    public func deleteKey() throws {
        storage.withLock { $0 = nil }
    }
}
