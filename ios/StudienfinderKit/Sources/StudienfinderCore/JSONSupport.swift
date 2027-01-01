#if canImport(FoundationEssentials)
import FoundationEssentials
#else
import Foundation
#endif

/// JSON-Ein-/Ausgabe im snake_case-Format der Fixtures und Release-Pakete.
///
/// Alle Modelltypen haben explizite snake_case-Schlüssel. Deshalb **keine** `keyDecodingStrategy`
/// verwenden (sie würde auch Schlüssel von Wörterbüchern wie `registry_ids` oder `disease_status` umschreiben):
/// immer `StudienfinderJSON.decoder()` / `.encoder()` benutzen.
public enum StudienfinderJSON {
    public static func decoder() -> JSONDecoder {
        JSONDecoder()
    }

    public static func encoder() -> JSONEncoder {
        let e = JSONEncoder()
        e.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        return e
    }

    /// Studien aus `conformance/trials.json` (Array) oder einem Release-Paket (`{"trials": [...]}`).
    /// Einträge, die sich nicht dekodieren lassen (z. B. ohne `nct_id`), werden übersprungen.
    public static func decodeTrials(from data: Data) throws -> [TrialEntry] {
        let dec = decoder()
        if let list = try? dec.decode(LossyList<TrialEntry>.self, from: data) {
            return list.items
        }
        return try dec.decode(TrialPack.self, from: data).trials
    }

    public static func decodeProfile(from data: Data) throws -> Profile {
        try decoder().decode(Profile.self, from: data)
    }
}

/// Release-Paket (`packs/*.json.gz`, entpackt).
public struct TrialPack: Codable, Sendable, Hashable {
    public var formatVersion: Int?
    public var ruleSchemaVersion: String?
    public var shard: Int?
    public var trials: [TrialEntry]

    public init(formatVersion: Int? = nil, ruleSchemaVersion: String? = nil, shard: Int? = nil, trials: [TrialEntry] = []) {
        self.formatVersion = formatVersion
        self.ruleSchemaVersion = ruleSchemaVersion
        self.shard = shard
        self.trials = trials
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: AnyKey.self)
        formatVersion = try? c.flexInt("format_version")
        ruleSchemaVersion = try? c.decodeIfPresent(String.self, forKey: AnyKey("rule_schema_version"))
        shard = try? c.flexInt("shard")
        trials = (try c.decodeIfPresent(LossyList<TrialEntry>.self, forKey: AnyKey("trials")))?.items ?? []
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: AnyKey.self)
        try c.encodeIfPresent(formatVersion, forKey: AnyKey("format_version"))
        try c.encodeIfPresent(ruleSchemaVersion, forKey: AnyKey("rule_schema_version"))
        try c.encodeIfPresent(shard, forKey: AnyKey("shard"))
        try c.encode(trials, forKey: AnyKey("trials"))
    }
}

/// Beliebiger JSON-Wert (für undurchsichtige Felder wie `interventions`).
public enum JSONValue: Codable, Sendable, Hashable {
    case null
    case bool(Bool)
    case number(Double)
    case string(String)
    case array([JSONValue])
    case object([String: JSONValue])

    public init(from decoder: any Decoder) throws {
        let c = try decoder.singleValueContainer()
        if c.decodeNil() {
            self = .null
        } else if let b = try? c.decode(Bool.self) {
            self = .bool(b)
        } else if let d = try? c.decode(Double.self) {
            self = .number(d)
        } else if let s = try? c.decode(String.self) {
            self = .string(s)
        } else if let a = try? c.decode([JSONValue].self) {
            self = .array(a)
        } else {
            self = .object(try c.decode([String: JSONValue].self))
        }
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.singleValueContainer()
        switch self {
        case .null: try c.encodeNil()
        case .bool(let b): try c.encode(b)
        case .number(let d):
            if d.rounded() == d, abs(d) < 1e15 { try c.encode(Int64(d)) } else { try c.encode(d) }
        case .string(let s): try c.encode(s)
        case .array(let a): try c.encode(a)
        case .object(let o): try c.encode(o)
        }
    }

    public subscript(key: String) -> JSONValue? {
        if case .object(let o) = self { return o[key] }
        return nil
    }

    public var stringValue: String? {
        if case .string(let s) = self { return s }
        return nil
    }

    public var doubleValue: Double? {
        if case .number(let d) = self { return d }
        return nil
    }

    public var boolValue: Bool? {
        if case .bool(let b) = self { return b }
        return nil
    }

    public var arrayValue: [JSONValue]? {
        if case .array(let a) = self { return a }
        return nil
    }

    public var isNull: Bool {
        if case .null = self { return true }
        return false
    }
}

// MARK: - Interne Dekodierhilfen

/// String-Schlüssel für handgeschriebene Codable-Implementierungen.
struct AnyKey: CodingKey, Hashable, Sendable {
    let stringValue: String
    var intValue: Int? { nil }
    init(_ s: String) { stringValue = s }
    init?(stringValue: String) { self.stringValue = stringValue }
    init?(intValue: Int) { nil }
}

/// Merkt sich beim Dekodieren, welche Schlüssel explizit `null` waren bzw. fehlten, damit ein erneutes
/// Kodieren dieselben Schlüssel schreibt. Wird bei `==`/`hash` ignoriert.
struct JSONKeyState: Hashable, Sendable {
    var nulls: Set<String> = []
    var absent: Set<String> = []
    static func == (lhs: JSONKeyState, rhs: JSONKeyState) -> Bool { true }
    func hash(into hasher: inout Hasher) {}
}

/// Array, dessen nicht dekodierbare Elemente übersprungen werden.
struct LossyList<T: Decodable>: Decodable {
    var items: [T]
    init(items: [T]) { self.items = items }
    init(from decoder: any Decoder) throws {
        var c = try decoder.unkeyedContainer()
        var out: [T] = []
        while !c.isAtEnd {
            if let v = try? c.decode(T.self) {
                out.append(v)
            } else {
                _ = try c.decode(JSONValue.self)  // Element überspringen
            }
        }
        items = out
    }
}

extension KeyedDecodingContainer where K == AnyKey {
    func has(_ key: String) -> Bool { contains(AnyKey(key)) }

    func isNull(_ key: String) -> Bool {
        let k = AnyKey(key)
        return contains(k) && ((try? decodeNil(forKey: k)) ?? false)
    }

    /// Pflichtfeld.
    func req<T: Decodable>(_ key: String, _ type: T.Type = T.self) throws -> T {
        try decode(T.self, forKey: AnyKey(key))
    }

    /// Optionales Feld; merkt sich explizites `null`.
    func opt<T: Decodable>(_ key: String, _ st: inout JSONKeyState, _ type: T.Type = T.self) throws -> T? {
        let k = AnyKey(key)
        guard contains(k) else { return nil }
        if try decodeNil(forKey: k) {
            st.nulls.insert(key)
            return nil
        }
        return try decode(T.self, forKey: k)
    }

    /// Feld mit Vorgabewert (`dict.get(key, default)`); merkt sich Fehlen bzw. `null`.
    func def<T: Decodable>(_ key: String, _ st: inout JSONKeyState, _ fallback: T) throws -> T {
        let k = AnyKey(key)
        guard contains(k) else {
            st.absent.insert(key)
            return fallback
        }
        if try decodeNil(forKey: k) {
            st.nulls.insert(key)
            return fallback
        }
        return try decode(T.self, forKey: k)
    }

    /// Tolerant: falscher Typ → `nil` und Eintrag in `issues`.
    func lenient<T: Decodable>(_ key: String, _ st: inout JSONKeyState, _ issues: inout [String], _ type: T.Type = T.self) -> T? {
        let k = AnyKey(key)
        guard contains(k) else { return nil }
        if (try? decodeNil(forKey: k)) == true {
            st.nulls.insert(key)
            return nil
        }
        if let v = try? decode(T.self, forKey: k) { return v }
        issues.append("\(key): unerwarteter Typ")
        return nil
    }

    /// Ganzzahl, die auch als `2.0` im JSON stehen darf.
    func flexInt(_ key: String) throws -> Int? {
        let k = AnyKey(key)
        guard contains(k), !(try decodeNil(forKey: k)) else { return nil }
        if let i = try? decode(Int.self, forKey: k) { return i }
        let d = try decode(Double.self, forKey: k)
        guard d.rounded(.towardZero) == d, abs(d) < 9.0e15 else {
            throw DecodingError.dataCorruptedError(forKey: k, in: self, debugDescription: "keine Ganzzahl: \(d)")
        }
        return Int(d)
    }

    func optFlexInt(_ key: String, _ st: inout JSONKeyState) throws -> Int? {
        if isNull(key) {
            st.nulls.insert(key)
            return nil
        }
        return try flexInt(key)
    }
}

extension KeyedEncodingContainer where K == AnyKey {
    mutating func put<T: Encodable>(_ v: T, _ key: String) throws {
        try encode(v, forKey: AnyKey(key))
    }

    /// Optionales Feld: `nil` wird nur geschrieben (als `null`), wenn es beim Dekodieren explizit `null` war.
    mutating func put<T: Encodable>(_ v: T?, _ key: String, _ st: JSONKeyState) throws {
        if let v {
            try encode(v, forKey: AnyKey(key))
        } else if st.nulls.contains(key) {
            try encodeNil(forKey: AnyKey(key))
        }
    }

    /// Feld mit Vorgabewert: leer und ursprünglich fehlend/`null` → wieder fehlend/`null`.
    mutating func putDefault<T: Encodable & Collection>(_ v: T, _ key: String, _ st: JSONKeyState) throws {
        if v.isEmpty {
            if st.absent.contains(key) { return }
            if st.nulls.contains(key) {
                try encodeNil(forKey: AnyKey(key))
                return
            }
        }
        try encode(v, forKey: AnyKey(key))
    }
}
