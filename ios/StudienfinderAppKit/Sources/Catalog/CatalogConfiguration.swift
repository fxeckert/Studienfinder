import Foundation

/// Konfiguration des Katalogs: Quelle für Aktualisierungen, vertrauenswürdige Schlüssel, App-Version.
public struct CatalogConfiguration: Sendable {
    /// Basis-URL des Releases auf dem CDN (`<baseURL>/manifest.json`). `nil` = nur Start-Snapshot aus dem Bundle.
    public var baseURL: URL?
    /// `key_id` → Ed25519-Rohschlüssel (32 Byte). `key_id` = erste 16 Hex-Zeichen von SHA-256 über den Schlüssel.
    public var trustedPublicKeys: [String: Data]
    /// Installierte App-Version (semantische Version), Vergleich mit `min_app_version`.
    public var appVersion: String

    public init(baseURL: URL?, trustedPublicKeys: [String: Data], appVersion: String) {
        self.baseURL = baseURL
        self.trustedPublicKeys = trustedPublicKeys
        self.appVersion = appVersion
    }

    /// Entwicklungsschlüssel `cffc6e50eb114e7a` (nur Entwicklung/TestFlight; vor dem Store-Release durch den
    /// Produktionsschlüssel ersetzen). Ohne `baseURL`, App-Version aus `CFBundleShortVersionString`.
    public static let development = CatalogConfiguration(
        baseURL: nil,
        trustedPublicKeys: [developmentKeyID: Data(base64Encoded: developmentPublicKeyBase64) ?? Data()],
        appVersion: bundleShortVersion(Bundle.main) ?? "0.0.0"
    )

    /// `key_id` des Entwicklungsschlüssels.
    public static let developmentKeyID = "cffc6e50eb114e7a"
    /// Öffentlicher Entwicklungsschlüssel (Ed25519, roh, Base64).
    public static let developmentPublicKeyBase64 = "lUazFXr+yMhamz5EC0yYwfRKYrFeRwLdwhVfIjxBgVU="

    /// `CFBundleShortVersionString` eines Bundles, z. B. `1.0.0`.
    public static func bundleShortVersion(_ bundle: Bundle) -> String? {
        bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
    }
}

/// Semantische Version `MAJOR.MINOR.PATCH` (fehlende Teile = 0, Vor-/Build-Zusätze nach `-`/`+` werden ignoriert).
struct AppVersion: Comparable, Sendable, CustomStringConvertible {
    let components: [Int]

    init?(_ string: String) {
        let core = string.trimmingCharacters(in: .whitespaces)
            .split(separator: "+", maxSplits: 1, omittingEmptySubsequences: false).first?
            .split(separator: "-", maxSplits: 1, omittingEmptySubsequences: false).first ?? ""
        let parts = core.split(separator: ".", omittingEmptySubsequences: false)
        guard !parts.isEmpty, parts.count <= 4 else { return nil }
        var numbers: [Int] = []
        for part in parts {
            guard !part.isEmpty, part.allSatisfy({ ("0"..."9").contains($0) }), let number = Int(part) else { return nil }
            numbers.append(number)
        }
        components = numbers
    }

    var description: String { components.map(String.init).joined(separator: ".") }

    static func < (lhs: AppVersion, rhs: AppVersion) -> Bool {
        let count = max(lhs.components.count, rhs.components.count, 3)
        for index in 0..<count {
            let left = index < lhs.components.count ? lhs.components[index] : 0
            let right = index < rhs.components.count ? rhs.components[index] : 0
            if left != right { return left < right }
        }
        return false
    }

    static func == (lhs: AppVersion, rhs: AppVersion) -> Bool { !(lhs < rhs) && !(rhs < lhs) }
}
