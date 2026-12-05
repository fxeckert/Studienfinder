import Foundation

/// `rule_schema_version` aus Manifest und Paketen, streng nach SemVer: genau `MAJOR.MINOR.PATCH` aus ASCII-Ziffern,
/// ohne führende Nullen, ohne Vorzeichen, Leerzeichen oder Zusätze (`-rc.1`, `+build`). publish.py erzeugt nur diese
/// Form; alles andere gilt als unlesbar und damit als nicht unterstützt.
///
/// Schutz in der Tiefe: Vorrangig verhindert `min_app_version` auf dem Server, dass eine App Regeln eines neueren
/// Schemas bekommt. Rutscht ein solches Release trotzdem durch, würde StudienfinderCore unbekannte Werte auf feste
/// Bedeutungen abbilden; deshalb nimmt der Katalog nur Releases der unterstützten Linie an.
struct RuleSchemaVersion: Hashable, Sendable, CustomStringConvertible {
    let major: Int
    let minor: Int
    let patch: Int

    init?(_ string: String) {
        let parts = string.utf8.split(separator: UInt8(ascii: "."), omittingEmptySubsequences: false)
        guard parts.count == 3 else { return nil }
        var numbers: [Int] = []
        for part in parts {
            guard let first = part.first,
                  part.allSatisfy({ (UInt8(ascii: "0")...UInt8(ascii: "9")).contains($0) }),
                  first != UInt8(ascii: "0") || part.count == 1,
                  let number = Int(String(decoding: part, as: UTF8.self))  // nil bei Überlauf
            else { return nil }
            numbers.append(number)
        }
        major = numbers[0]
        minor = numbers[1]
        patch = numbers[2]
    }

    var description: String { "\(major).\(minor).\(patch)" }

    /// Schemalinie `MAJOR.MINOR`: PATCH-Versionen ändern weder Bedeutung noch Wertebereiche der Regeln; jede neue
    /// MINOR- oder MAJOR-Version kann Werte einführen, die die Engine dieser App nicht kennt.
    struct Line: Hashable, Sendable, CustomStringConvertible {
        let major: Int
        let minor: Int

        func contains(_ version: RuleSchemaVersion) -> Bool {
            version.major == major && version.minor == minor
        }

        var description: String { "\(major).\(minor).x" }
    }

    /// Die einzige Linie, die diese App versteht (Regelschema, das StudienfinderCore auswertet). Zusammen mit dem
    /// Schema in StudienfinderCore anheben (Gegenstück: `SCHEMA_VERSION` in backend/studienfinder/rules_schema.py).
    static let supported = Line(major: 0, minor: 2)

    /// Ob `string` eine lesbare Version der Linie `line` ist; unlesbar = nicht unterstützt.
    static func isSupported(_ string: String, by line: Line = supported) -> Bool {
        RuleSchemaVersion(string).map(line.contains) ?? false
    }
}
