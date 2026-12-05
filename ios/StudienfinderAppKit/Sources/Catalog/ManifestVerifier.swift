import CryptoKit
import Foundation

/// Prüft die Ed25519-Signatur über die exakten Bytes von `manifest.json` und dekodiert das Manifest erst danach.
public enum ManifestVerifier {
    /// Unterstütztes Manifestformat.
    public static let supportedFormat = "studienfinder-manifest"
    /// Unterstützte `manifest_version`.
    public static let supportedManifestVersion = 1

    /// - Parameters:
    ///   - manifest: exakte Bytes von `manifest.json`
    ///   - signatureBase64: Inhalt von `manifest.sig` (Base64, umgebende Leerzeichen/Zeilenumbrüche erlaubt)
    ///   - keys: vertrauenswürdige Schlüssel, `key_id` → Ed25519-Rohschlüssel (32 Byte)
    /// - Throws: `CatalogError.signatureInvalid` (auch bei unbekannter `key_id`), `.unsupportedFormat`, `.corrupt`
    public static func verify(manifest: Data, signatureBase64: String, keys: [String: Data]) throws -> Manifest {
        // 1. Nur `key_id` lesen, um den Schlüssel zu finden. Der Inhalt gilt erst nach der Signaturprüfung.
        let probe: KeyProbe
        do {
            probe = try Manifest.makeDecoder().decode(KeyProbe.self, from: manifest)
        } catch {
            throw CatalogError.corrupt("manifest.json ist kein gültiges Manifest")
        }
        guard let rawKey = keys[probe.keyId],
              let publicKey = try? Curve25519.Signing.PublicKey(rawRepresentation: rawKey)
        else {
            throw CatalogError.signatureInvalid
        }

        // 2. Signatur über die exakten Bytes prüfen.
        let trimmed = signatureBase64.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let signature = Data(base64Encoded: trimmed), signature.count == 64,
              publicKey.isValidSignature(signature, for: manifest)
        else {
            throw CatalogError.signatureInvalid
        }

        // 3. Format vor dem vollständigen Dekodieren prüfen, damit neue Formate als „nicht unterstützt“ gemeldet werden.
        let header: FormatProbe
        do {
            header = try Manifest.makeDecoder().decode(FormatProbe.self, from: manifest)
        } catch {
            throw CatalogError.unsupportedFormat("format/manifest_version fehlt")
        }
        guard header.format == supportedFormat else {
            throw CatalogError.unsupportedFormat("format \(header.format)")
        }
        guard header.manifestVersion == supportedManifestVersion else {
            throw CatalogError.unsupportedFormat("manifest_version \(header.manifestVersion)")
        }

        do {
            return try Manifest.makeDecoder().decode(Manifest.self, from: manifest)
        } catch {
            throw CatalogError.corrupt("manifest.json: \(DecodingDiagnostics.describe(error))")
        }
    }

    /// `key_id` eines öffentlichen Schlüssels wie in `publish.py`: erste 16 Hex-Zeichen von SHA-256 über den Rohschlüssel.
    public static func keyID(forPublicKey rawKey: Data) -> String {
        String(SHA256.hash(data: rawKey).hexString.prefix(16))
    }

    private struct KeyProbe: Decodable { let keyId: String }
    private struct FormatProbe: Decodable { let format: String; let manifestVersion: Int }
}

extension Digest {
    /// Kleingeschriebene Hex-Darstellung.
    var hexString: String {
        map { String(format: "%02x", $0) }.joined()
    }
}

/// Kurze, technische Beschreibung eines Dekodierfehlers (für `CatalogError.corrupt`, ohne Nutzerdaten).
enum DecodingDiagnostics {
    static func describe(_ error: any Error) -> String {
        guard let decodingError = error as? DecodingError else { return String(describing: type(of: error)) }
        switch decodingError {
        case .keyNotFound(let key, let context):
            return "Feld \(path(context.codingPath + [key])) fehlt"
        case .typeMismatch(_, let context), .valueNotFound(_, let context):
            return "Feld \(path(context.codingPath)) hat einen unerwarteten Typ"
        case .dataCorrupted(let context):
            return context.codingPath.isEmpty ? "kein gültiges JSON" : "Feld \(path(context.codingPath)) ist ungültig"
        @unknown default:
            return "Dekodierfehler"
        }
    }

    private static func path(_ keys: [any CodingKey]) -> String {
        keys.map { $0.intValue.map { "[\($0)]" } ?? $0.stringValue }.joined(separator: ".")
    }
}
