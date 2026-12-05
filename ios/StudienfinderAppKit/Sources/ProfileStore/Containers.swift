import CryptoKit
import Foundation

// Binäre Container (AES-256-GCM, CryptoKit). Der Kopf ist als zusätzliche authentifizierte Daten (AAD) an den
// Chiffretext gebunden; jede Änderung an Kopf oder Inhalt lässt das Öffnen scheitern.
//
// Profildatei (Gerät):
//   "SFPR" | Version (1 Byte) | SealedBox.combined (Nonce 12 | Chiffretext | Tag 16)
//
// Exportdatei (`.studienfinder`):
//   "SFEX" | Version (1 Byte) | Salt (16) | Schlüsselprüfwert (16) | SealedBox.combined
//   Schlüssel = HKDF-SHA256(Code-Bytes, Salt, info "…encryption"), Prüfwert = HKDF(…, info "…check").
//   Der Prüfwert trennt „falscher Code“ von „Datei beschädigt“; er verrät bei 128 Bit Zufall nichts Nutzbares.

/// Gemeinsame Kopfprüfung beider Containerarten.
private struct ContainerHeader {
    static let supportedVersion: UInt8 = 1
    static let combinedOverhead = 12 + 16  // Nonce + Tag

    let magic: Data
    let fixedLength: Int  // Kopf inklusive Magic und Version, ohne SealedBox

    var prefixLength: Int { magic.count + 1 }

    /// Prüft Magic, Version und Mindestlänge; liefert den Kopf (AAD) und die SealedBox-Bytes.
    func split(_ data: Data) throws(ProfileStoreError) -> (header: Data, sealed: Data) {
        let bytes = Data(data)  // Startindex 0, auch bei Slices
        guard bytes.count >= prefixLength, bytes.prefix(magic.count) == magic else { throw .corrupt }
        guard bytes[magic.count] == Self.supportedVersion else { throw .unsupportedVersion }
        guard bytes.count >= fixedLength + Self.combinedOverhead else { throw .corrupt }
        return (Data(bytes.prefix(fixedLength)), Data(bytes.dropFirst(fixedLength)))
    }
}

/// Container der lokalen Profildatei, verschlüsselt mit dem Geräteschlüssel aus dem Keychain.
enum ProfileContainer {
    private static let header = ContainerHeader(magic: Data("SFPR".utf8), fixedLength: 5)

    static func seal(_ plaintext: Data, key: SymmetricKey) throws -> Data {
        let head = header.magic + [ContainerHeader.supportedVersion]
        let box = try AES.GCM.seal(plaintext, using: key, authenticating: head)
        guard let combined = box.combined else { throw ProfileStoreError.corrupt }
        return head + combined
    }

    static func open(_ data: Data, key: SymmetricKey) throws(ProfileStoreError) -> Data {
        let (head, sealed) = try header.split(data)
        do {
            let box = try AES.GCM.SealedBox(combined: sealed)
            return try AES.GCM.open(box, using: key, authenticating: head)
        } catch {
            throw .corrupt
        }
    }
}

/// Container der Exportdatei, verschlüsselt mit einem aus dem Wiederherstellungscode abgeleiteten Schlüssel.
enum ExportContainer {
    private static let saltLength = 16
    private static let checkLength = 16
    private static let header = ContainerHeader(magic: Data("SFEX".utf8), fixedLength: 5 + 16 + 16)
    private static let encryptionInfo = Data("de.studienfinder.export.v1.encryption".utf8)
    private static let checkInfo = Data("de.studienfinder.export.v1.check".utf8)

    static func seal(_ plaintext: Data, secret: Data) throws -> Data {
        let salt = SymmetricKey(size: .bits128).withUnsafeBytes { Data($0) }
        let keys = deriveKeys(secret: secret, salt: salt)
        let head = header.magic + [ContainerHeader.supportedVersion] + salt + keys.check
        let box = try AES.GCM.seal(plaintext, using: keys.encryption, authenticating: head)
        guard let combined = box.combined else { throw ProfileStoreError.corrupt }
        return head + combined
    }

    static func open(_ data: Data, secret: Data) throws(ProfileStoreError) -> Data {
        let (head, sealed) = try header.split(data)
        let saltStart = header.prefixLength
        let salt = head.subdata(in: saltStart..<(saltStart + saltLength))
        let storedCheck = head.subdata(in: (saltStart + saltLength)..<(saltStart + saltLength + checkLength))
        let keys = deriveKeys(secret: secret, salt: salt)
        guard constantTimeEqual(keys.check, storedCheck) else { throw .wrongRecoveryCode }
        do {
            let box = try AES.GCM.SealedBox(combined: sealed)
            return try AES.GCM.open(box, using: keys.encryption, authenticating: head)
        } catch {
            throw .corrupt
        }
    }

    private static func deriveKeys(secret: Data, salt: Data) -> (encryption: SymmetricKey, check: Data) {
        let material = SymmetricKey(data: secret)
        let encryption = HKDF<SHA256>.deriveKey(
            inputKeyMaterial: material, salt: salt, info: encryptionInfo, outputByteCount: 32)
        let check = HKDF<SHA256>.deriveKey(
            inputKeyMaterial: material, salt: salt, info: checkInfo, outputByteCount: checkLength)
        return (encryption, check.withUnsafeBytes { Data($0) })
    }

    private static func constantTimeEqual(_ lhs: Data, _ rhs: Data) -> Bool {
        guard lhs.count == rhs.count else { return false }
        return zip(lhs, rhs).reduce(UInt8(0)) { $0 | ($1.0 ^ $1.1) } == 0
    }
}
