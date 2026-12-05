import CryptoKit
import Foundation
import Testing
@testable import Catalog

@Suite("Manifest-Signatur")
struct ManifestVerifierTests {
    private let devKeys = CatalogConfiguration.development.trustedPublicKeys

    @Test("Echtes Release verifiziert mit dem Entwicklungsschlüssel")
    func validReleaseVerifies() throws {
        let manifest = try ManifestVerifier.verify(
            manifest: Fixture.manifestData(), signatureBase64: Fixture.signature(), keys: devKeys
        )
        #expect(manifest.keyId == CatalogConfiguration.developmentKeyID)
        #expect(manifest.sequence == 1)
        #expect(manifest.trialCount == 25)
        #expect(manifest.packs.count == 14)
        #expect(manifest.appStatus.mode == "normal")
        #expect(manifest.sources.first?.termsUrl == "https://clinicaltrials.gov/about-site/terms-conditions")
    }

    @Test("key_id des Entwicklungsschlüssels = SHA-256-Präfix wie in publish.py")
    func developmentKeyID() throws {
        let raw = try #require(Data(base64Encoded: CatalogConfiguration.developmentPublicKeyBase64))
        #expect(raw.count == 32)
        #expect(ManifestVerifier.keyID(forPublicKey: raw) == CatalogConfiguration.developmentKeyID)
    }

    @Test("Ein verändertes Byte im Manifest macht die Signatur ungültig")
    func tamperedManifestIsRejected() throws {
        let original = try Fixture.manifestData()
        let tampered = try #require(
            String(data: original, encoding: .utf8)?.replacingOccurrences(of: "\"mode\": \"normal\"", with: "\"mode\": \"disabled\"")
        )
        #expect(Data(tampered.utf8) != original)
        #expect(throws: CatalogError.signatureInvalid) {
            try ManifestVerifier.verify(manifest: Data(tampered.utf8), signatureBase64: Fixture.signature(), keys: devKeys)
        }
        // Auch reine Formatänderungen (Leerzeichen) ändern die signierten Bytes.
        #expect(throws: CatalogError.signatureInvalid) {
            try ManifestVerifier.verify(manifest: original + Data(" ".utf8), signatureBase64: Fixture.signature(), keys: devKeys)
        }
    }

    @Test("Unbekannte key_id wird abgelehnt")
    func unknownKeyIsRejected() throws {
        let other = TestSigner()
        #expect(throws: CatalogError.signatureInvalid) {
            try ManifestVerifier.verify(
                manifest: Fixture.manifestData(), signatureBase64: Fixture.signature(), keys: [other.keyID: other.publicKeyRaw]
            )
        }
        #expect(throws: CatalogError.signatureInvalid) {
            try ManifestVerifier.verify(manifest: Fixture.manifestData(), signatureBase64: Fixture.signature(), keys: [:])
        }
    }

    @Test("Bekannte key_id mit falschem Schlüssel wird abgelehnt")
    func wrongKeyForKnownIDIsRejected() throws {
        let other = TestSigner()
        #expect(throws: CatalogError.signatureInvalid) {
            try ManifestVerifier.verify(
                manifest: Fixture.manifestData(), signatureBase64: Fixture.signature(),
                keys: [CatalogConfiguration.developmentKeyID: other.publicKeyRaw]
            )
        }
        // Kein gültiger 32-Byte-Schlüssel
        #expect(throws: CatalogError.signatureInvalid) {
            try ManifestVerifier.verify(
                manifest: Fixture.manifestData(), signatureBase64: Fixture.signature(),
                keys: [CatalogConfiguration.developmentKeyID: Data([1, 2, 3])]
            )
        }
    }

    @Test("Unlesbare Signatur wird abgelehnt")
    func malformedSignatureIsRejected() throws {
        for signature in ["", "kein base64!", Data(repeating: 0, count: 64).base64EncodedString(), Data(count: 32).base64EncodedString()] {
            #expect(throws: CatalogError.signatureInvalid) {
                try ManifestVerifier.verify(manifest: Fixture.manifestData(), signatureBase64: signature, keys: devKeys)
            }
        }
    }

    @Test("Kein JSON → corrupt")
    func garbageIsCorrupt() {
        #expect(throws: CatalogError.self) {
            try ManifestVerifier.verify(manifest: Data("nicht json".utf8), signatureBase64: "", keys: devKeys)
        }
    }

    @Test("Unbekanntes format oder manifest_version → unsupportedFormat", arguments: ["format", "manifest_version"])
    func unsupportedFormat(field: String) throws {
        let signer = TestSigner()
        var object = try #require(try JSONSerialization.jsonObject(with: Fixture.manifestData()) as? [String: Any])
        object[field] = field == "format" ? "anderes-format" as Any : 2 as Any
        object["key_id"] = signer.keyID
        let data = try JSONSerialization.data(withJSONObject: object)
        #expect {
            try ManifestVerifier.verify(manifest: data, signatureBase64: signer.sign(data), keys: [signer.keyID: signer.publicKeyRaw])
        } throws: { error in
            guard case .unsupportedFormat = error as? CatalogError else { return false }
            return true
        }
    }
}

@Suite("App-Version (semantisch)")
struct AppVersionTests {
    @Test func comparison() throws {
        let v = { (s: String) throws -> AppVersion in try #require(AppVersion(s)) }
        #expect(try v("1.0") == v("1.0.0"))
        #expect(try v("1") == v("1.0.0"))
        #expect(try v("1.10.0") > v("1.9.9"))
        #expect(try v("2") > v("1.99.99"))
        #expect(try v("1.0.1") > v("1.0.0"))
        #expect(try v("1.0.0-beta.2") == v("1.0.0"))
        #expect(try v("1.2.3+45") == v("1.2.3"))
        #expect(AppVersion("") == nil)
        #expect(AppVersion("eins") == nil)
        #expect(AppVersion("1..0") == nil)
        #expect(AppVersion("1.-1") == nil)
        #expect(AppVersion("+1") == nil)
    }
}
