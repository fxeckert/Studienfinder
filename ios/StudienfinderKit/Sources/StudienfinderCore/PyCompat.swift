#if canImport(FoundationEssentials)
import FoundationEssentials
#else
import Foundation
#endif
#if canImport(WASILibc)
import WASILibc
#elseif canImport(Glibc)
import Glibc
#endif

/// Python-kompatible Hilfsfunktionen.
///
/// Die Referenz-Engine ist Python. Entscheidungen und deutsche Begründungstexte müssen Zeichen für Zeichen
/// übereinstimmen, deshalb arbeiten alle Zeichenkettenoperationen hier – wie CPythons `str` – auf
/// Unicode-Codepoints (`Unicode.Scalar`) statt auf Swift-`Character`s (Graphemcluster).
enum Py {
    // MARK: - Zeichenklassen

    /// `str.isspace()` bzw. `\s` in `re` (Py_UNICODE_ISSPACE).
    @inline(__always)
    static func isSpace(_ v: UInt32) -> Bool {
        switch v {
        case 0x09...0x0D, 0x1C...0x20, 0x85, 0xA0, 0x1680, 0x2000...0x200A, 0x2028, 0x2029, 0x202F, 0x205F, 0x3000:
            return true
        default:
            return false
        }
    }

    /// `\d` in `re` bzw. `str.isdecimal()` (Unicode-Kategorie Nd).
    static func isDecimal(_ u: Unicode.Scalar) -> Bool {
        if u.value < 0x80 { return u.value >= 0x30 && u.value <= 0x39 }
        return u.properties.generalCategory == .decimalNumber
    }

    /// `str.isdigit()` für ein Zeichen (Numeric_Type Decimal oder Digit, z. B. auch „²“).
    static func isDigit(_ u: Unicode.Scalar) -> Bool {
        if u.value < 0x80 { return u.value >= 0x30 && u.value <= 0x39 }
        switch u.properties.numericType {
        case .decimal?, .digit?: return true
        default: return false
        }
    }

    /// `\w` in `re` mit str-Muster: alphanumerisch laut `str.isalnum()` oder Unterstrich.
    static func isWord(_ u: Unicode.Scalar) -> Bool {
        let v = u.value
        if v < 0x80 {
            return (v >= 0x30 && v <= 0x39) || (v >= 0x41 && v <= 0x5A) || (v >= 0x61 && v <= 0x7A) || v == 0x5F
        }
        switch u.properties.generalCategory {
        case .uppercaseLetter, .lowercaseLetter, .titlecaseLetter, .modifierLetter, .otherLetter:
            return true
        default:
            return u.properties.numericType != nil
        }
    }

    @inline(__always)
    static func isASCII(_ s: String) -> Bool { s.utf8.allSatisfy { $0 < 0x80 } }

    // MARK: - Groß-/Kleinschreibung, strip

    /// `str.lower()`: volle Unicode-Abbildung inkl. Final-Sigma-Regel.
    static func lower(_ s: String) -> String {
        if isASCII(s) {
            return String(decoding: s.utf8.map { ($0 >= 0x41 && $0 <= 0x5A) ? $0 + 32 : $0 }, as: UTF8.self)
        }
        let a = Array(s.unicodeScalars)
        var out = String.UnicodeScalarView()
        for (i, u) in a.enumerated() {
            if u.value == 0x3A3 {
                out.append(Unicode.Scalar(finalSigma(a, i) ? 0x3C2 : 0x3C3)!)
            } else {
                out.append(contentsOf: u.properties.lowercaseMapping.unicodeScalars)
            }
        }
        return String(out)
    }

    private static func finalSigma(_ a: [Unicode.Scalar], _ i: Int) -> Bool {
        var j = i - 1
        while j >= 0 && a[j].properties.isCaseIgnorable { j -= 1 }
        guard j >= 0 && a[j].properties.isCased else { return false }
        var k = i + 1
        while k < a.count && a[k].properties.isCaseIgnorable { k += 1 }
        return k == a.count || !a[k].properties.isCased
    }

    /// `str.upper()`: volle Unicode-Abbildung (z. B. „ß“ → „SS“).
    static func upper(_ s: String) -> String {
        if isASCII(s) {
            return String(decoding: s.utf8.map { ($0 >= 0x61 && $0 <= 0x7A) ? $0 - 32 : $0 }, as: UTF8.self)
        }
        var out = String.UnicodeScalarView()
        for u in s.unicodeScalars { out.append(contentsOf: u.properties.uppercaseMapping.unicodeScalars) }
        return String(out)
    }

    /// `str.strip()` ohne Argument.
    static func strip(_ s: String) -> String {
        let v = s.unicodeScalars
        guard let first = v.firstIndex(where: { !isSpace($0.value) }) else { return "" }
        let last = v.lastIndex(where: { !isSpace($0.value) })!
        if first == v.startIndex && last == v.index(before: v.endIndex) { return s }
        return String(v[first...last])
    }

    // MARK: - Teilzeichenketten (Codepoint-Semantik)

    @inline(__always)
    static func scalars(_ s: String) -> [Unicode.Scalar] { Array(s.unicodeScalars) }

    /// `needle in hay`
    static func contains(_ hay: String, _ needle: String) -> Bool {
        if needle.isEmpty { return true }
        return find(scalars(hay), scalars(needle), from: 0) != nil
    }

    static func find(_ h: [Unicode.Scalar], _ n: [Unicode.Scalar], from start: Int) -> Int? {
        if n.isEmpty { return start <= h.count ? start : nil }
        if n.count > h.count { return nil }
        var i = start
        let last = h.count - n.count
        while i <= last {
            if h[i] == n[0] {
                var j = 1
                while j < n.count && h[i + j] == n[j] { j += 1 }
                if j == n.count { return i }
            }
            i += 1
        }
        return nil
    }

    /// `s.startswith(prefix)`
    static func startsWith(_ s: String, _ prefix: String) -> Bool {
        s.unicodeScalars.starts(with: prefix.unicodeScalars)
    }

    /// `s[:n]`
    static func prefix(_ s: String, _ n: Int) -> String {
        String(String.UnicodeScalarView(s.unicodeScalars.prefix(n)))
    }

    /// `s.replace(old, new)` (old nicht leer): nicht überlappend, von links.
    static func replace(_ s: String, _ old: String, _ new: String) -> String {
        let h = scalars(s), o = scalars(old)
        guard !o.isEmpty, var hit = find(h, o, from: 0) else { return s }
        var out = String.UnicodeScalarView()
        var pos = 0
        let n = new.unicodeScalars
        while true {
            out.append(contentsOf: h[pos..<hit])
            out.append(contentsOf: n)
            pos = hit + o.count
            guard let next = find(h, o, from: pos) else { break }
            hit = next
        }
        out.append(contentsOf: h[pos...])
        return String(out)
    }

    /// `s.split(sep)` mit einem Trennzeichen (leere Teile bleiben erhalten).
    static func split(_ s: String, _ sep: Unicode.Scalar) -> [String] {
        var parts: [String] = []
        var cur = String.UnicodeScalarView()
        for u in s.unicodeScalars {
            if u == sep {
                parts.append(String(cur))
                cur = String.UnicodeScalarView()
            } else {
                cur.append(u)
            }
        }
        parts.append(String(cur))
        return parts
    }

    /// Python-Ordnung von `str` (Codepoint-weise lexikographisch).
    @inline(__always)
    static func less(_ a: String, _ b: String) -> Bool {
        a.unicodeScalars.lexicographicallyPrecedes(b.unicodeScalars)
    }

    /// `a <= b` für `str`.
    @inline(__always)
    static func lessOrEqual(_ a: String, _ b: String) -> Bool { !less(b, a) }

    /// `sorted(strings)`
    static func sorted<S: Sequence>(_ s: S) -> [String] where S.Element == String {
        s.sorted(by: less)
    }

    /// `f"{x}"` für einen optionalen String (`None` wird zu „None“).
    @inline(__always)
    static func str(_ s: String?) -> String { s ?? "None" }

    /// Python-Wahrheitswert eines optionalen Strings.
    @inline(__always)
    static func truthy(_ s: String?) -> Bool { !(s?.isEmpty ?? true) }

    // MARK: - Zahlenformate

    /// C-`printf` mit einem Double. Pythons `format(x, "g")`, `".0f"`, `".2f"` runden genauso
    /// (korrekt gerundet, Gleichstand zur geraden Ziffer auf dem exakten Binärwert). Swift-Prozesse laufen in der
    /// C-Locale; falls ein Host-Prozess per `setlocale` ein Dezimalkomma eingestellt hat, wird es zurückgesetzt
    /// (diese Formate erzeugen sonst nie ein Komma).
    static func cFormat(_ format: String, _ x: Double) -> String {
        var size = 64
        while true {
            var buf = [CChar](repeating: 0, count: size)
            let n = withVaList([x]) { va in
                buf.withUnsafeMutableBufferPointer { vsnprintf($0.baseAddress, $0.count, format, va) }
            }
            if n < 0 { return "\(x)" }
            if Int(n) < size {
                let out = buf.withUnsafeBufferPointer { String(cString: $0.baseAddress!) }
                return out.contains(",") ? String(out.map { $0 == "," ? "." : $0 }) : out
            }
            size = Int(n) + 1
        }
    }

    /// `f"{x:g}"`
    @inline(__always)
    static func g(_ x: Double) -> String { cFormat("%g", x) }

    /// `f"{x:.0f}"`
    @inline(__always)
    static func f0(_ x: Double) -> String { cFormat("%.0f", x) }

    /// `f"{x:.2f}"`
    @inline(__always)
    static func f2(_ x: Double) -> String { cFormat("%.2f", x) }

    /// `int(text)` für Strings (Leerraum, Vorzeichen, Unterstriche, Unicode-Ziffern). `nil` = ValueError
    /// (oder Werte außerhalb von `Int`, die Python als OverflowError behandeln würde).
    static func parseInt(_ text: String) -> Int? {
        let a = scalars(strip(text))
        guard !a.isEmpty else { return nil }
        var i = 0
        var negative = false
        if a[0] == "+" || a[0] == "-" {
            negative = a[0] == "-"
            i = 1
        }
        guard i < a.count else { return nil }
        var value = 0
        var lastWasSeparator = true  // verbietet führenden und doppelten Unterstrich
        while i < a.count {
            let u = a[i]
            i += 1
            if u == "_" {
                if lastWasSeparator { return nil }
                lastWasSeparator = true
                continue
            }
            guard isDecimal(u), let nv = u.properties.numericValue else { return nil }
            let (m, o1) = value.multipliedReportingOverflow(by: 10)
            let (s, o2) = m.addingReportingOverflow(Int(nv))
            if o1 || o2 { return nil }
            value = s
            lastWasSeparator = false
        }
        if lastWasSeparator { return nil }
        return negative ? -value : value
    }
}
