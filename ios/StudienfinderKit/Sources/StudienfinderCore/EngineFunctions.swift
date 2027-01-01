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

/// Reine Hilfsfunktionen der Engine (Portierung der Modulfunktionen aus engine.py).
enum EngineFn {
    static let atScreeningDays = 30

    // MARK: - Datum

    /// `parse_date`: „2026“ → 1. Juli, „2026-11“ → 15. November, sonst `date.fromisoformat`.
    static func parseDate(_ s: String?) -> CalendarDate? {
        guard let s, !s.isEmpty else { return nil }
        let parts = Py.split(s, "-")
        if parts.count == 1 {
            guard let y = Py.parseInt(parts[0]), CalendarDate.isValid(y, 7, 1) else { return nil }
            return CalendarDate(year: y, month: 7, day: 1)
        }
        if parts.count == 2 {
            guard let y = Py.parseInt(parts[0]), let m = Py.parseInt(parts[1]), CalendarDate.isValid(y, m, 15) else { return nil }
            return CalendarDate(year: y, month: m, day: 15)
        }
        return CalendarDate.pythonFromISOFormat(s)
    }

    // MARK: - Vergleiche

    static let opDE: [String: String] = ["lt": "<", "le": "≤", "gt": ">", "ge": "≥", "eq": "=", "between": "zwischen"]

    /// `compare`; `nil` = unbekannter Operator (Python: KeyError) oder `between` ohne Obergrenze (Python: ValueError).
    /// Aufrufer werten `nil` als fehlerhaft codierte Bedingung (UNBEKANNT), nie als „nicht erfüllt“.
    static func compare(_ op: String, _ x: Double, _ v: Double, _ vh: Double?) -> Bool? {
        let eps = 1e-9
        switch op {
        case "lt": return x < v - eps
        case "le": return x <= v + eps
        case "gt": return x > v + eps
        case "ge": return x >= v - eps
        case "eq": return abs(x - v) <= eps
        case "between":
            guard let vh else { return nil }
            return v - eps <= x && x <= vh + eps
        default: return nil
        }
    }

    /// `compare_interval`: Profilwert nur als Intervall bekannt (z. B. ECOG → Karnofsky).
    static func compareInterval(_ op: String, _ lo: Double, _ hi: Double, _ v: Double, _ vh: Double?) -> TV? {
        guard let a = compare(op, lo, v, vh), let b = compare(op, hi, v, vh) else { return nil }
        if a && b { return .true }
        let vhOrV = (vh != nil && vh! != 0) ? vh! : v
        if !a && !b && !(op == "between" && lo <= v && hi >= vhOrV) { return .false }
        return .unknown
    }

    static func haversineKm(_ lat1: Double, _ lon1: Double, _ lat2: Double, _ lon2: Double) -> Double {
        let r = 6371.0
        let degToRad = Double.pi / 180.0
        let p1 = lat1 * degToRad, p2 = lat2 * degToRad
        let dp = p2 - p1, dl = (lon2 - lon1) * degToRad
        let a = pow(sin(dp / 2), 2) + cos(p1) * cos(p2) * pow(sin(dl / 2), 2)
        return 2 * r * asin(sqrt(a))
    }

    // MARK: - Codes

    static func icdNorm(_ code: String) -> String {
        if let bytes = icdNormASCII(code) { return String(decoding: bytes, as: UTF8.self) }
        return Py.replace(Py.upper(Py.strip(code)), " ", "")
    }

    /// Schneller Weg für reine ASCII-Codes (der Normalfall): `code.strip().upper().replace(" ", "")` auf Bytes.
    /// Für ASCII ist der Byte-Vergleich identisch mit Pythons Codepoint-Vergleich. `nil` bei Nicht-ASCII.
    @inline(__always)
    static func icdNormASCII(_ code: String) -> [UInt8]? {
        var out: [UInt8] = []
        out.reserveCapacity(code.utf8.count)
        for b in code.utf8 {
            if b >= 0x80 { return nil }
            out.append(b >= 0x61 && b <= 0x7A ? b - 32 : b)
        }
        // strip(): ASCII-Leerraum in Python = \t \n \v \f \r, U+001C…U+001F und Leerzeichen
        @inline(__always) func space(_ b: UInt8) -> Bool { (b >= 0x09 && b <= 0x0D) || (b >= 0x1C && b <= 0x20) }
        var lo = 0, hi = out.count
        while lo < hi && space(out[lo]) { lo += 1 }
        while hi > lo && space(out[hi - 1]) { hi -= 1 }
        var res: [UInt8] = []
        res.reserveCapacity(hi - lo)
        for i in lo..<hi where out[i] != 0x20 { res.append(out[i]) }
        return res
    }

    /// `icd_matches` auf bereits normalisierten ASCII-Codes.
    @inline(__always)
    static func icdMatchesNormalized(_ c: [UInt8], _ p: [UInt8]) -> Bool {
        if let dash = c.firstIndex(of: 0x2D) {
            let lo = c[..<dash].prefix(3), hi = c[(dash + 1)...].prefix(3), p3 = p.prefix(3)
            return !p3.lexicographicallyPrecedes(lo) && !hi.lexicographicallyPrecedes(p3)
        }
        return p.starts(with: c)
    }

    /// ICD-10-GM hierarchisch: C34 trifft C34.1; Bereiche wie C00-C97 auf Kategorieebene.
    static func icdMatches(_ criterionCode: String, _ profileCode: String) -> Bool {
        if let c = icdNormASCII(criterionCode), let p = icdNormASCII(profileCode) {
            return icdMatchesNormalized(c, p)
        }
        let c = icdNorm(criterionCode), p = icdNorm(profileCode)
        let cs = Py.scalars(c)
        if let dash = cs.firstIndex(of: "-") {
            let lo = String(String.UnicodeScalarView(cs[..<dash])), hi = String(String.UnicodeScalarView(cs[(dash + 1)...]))
            let p3 = Py.prefix(p, 3)
            return Py.lessOrEqual(Py.prefix(lo, 3), p3) && Py.lessOrEqual(p3, Py.prefix(hi, 3))
        }
        return Py.startsWith(p, c)
    }

    /// C77–C79: Metastasen (sekundäre Neubildungen).
    static func isSecondaryNeoplasm(_ code: String) -> Bool {
        let k = Py.prefix(icdNorm(code), 3)
        return Py.lessOrEqual("C77", k) && Py.lessOrEqual(k, "C79")
    }

    static func orpha(_ code: String) -> String {
        Py.strip(Py.replace(code, "ORPHA:", ""))
    }

    /// Codes einer Kriteriums-Bedingung gegen einen Profileintrag. `nil`: kein gemeinsames Codesystem.
    static func diseaseCodeMatch(_ critCodes: [Code], _ profCodes: [Code]) -> TV? {
        diseaseCodeMatch(NormalizedCodes(critCodes), NormalizedCodes(profCodes))
    }

    /// Vorverarbeitete Codes eines Eintrags (ICD normalisiert, ORPHA ohne Präfix) – für wiederholte Vergleiche.
    struct NormalizedCodes: Sendable {
        /// ICD-10-GM-Codes: Rohwert und (bei ASCII) normalisierte Bytes
        let icd: [(raw: String, ascii: [UInt8]?)]
        let orpha: Set<String>
        let hasOrpha: Bool

        init(_ codes: [Code]) {
            var icd: [(raw: String, ascii: [UInt8]?)] = []
            var orpha = Set<String>()
            var hasOrpha = false
            for c in codes {
                if c.system == "ICD-10-GM" {
                    icd.append((c.code, EngineFn.icdNormASCII(c.code)))
                } else if c.system == "ORPHA" {
                    hasOrpha = true
                    orpha.insert(EngineFn.orpha(c.code))
                }
            }
            self.icd = icd
            self.orpha = orpha
            self.hasOrpha = hasOrpha
        }
    }

    static func diseaseCodeMatch(_ c: NormalizedCodes, _ p: NormalizedCodes) -> TV? {
        if c.hasOrpha && p.hasOrpha && !c.orpha.isDisjoint(with: p.orpha) { return .true }
        if !c.icd.isEmpty && !p.icd.isEmpty {
            for ci in c.icd {
                for pi in p.icd {
                    let hit: Bool
                    if let cb = ci.ascii, let pb = pi.ascii { hit = icdMatchesNormalized(cb, pb) } else { hit = icdMatches(ci.raw, pi.raw) }
                    if hit { return .true }
                }
            }
            return .false
        }
        if c.hasOrpha && p.hasOrpha { return .false }
        return nil
    }

    // MARK: - Histologie

    static func histologyExpand(_ values: [String]) -> (sure: Set<String>, ambiguous: Set<String>) {
        var sure = Set<String>(), amb = Set<String>()
        for v in values {
            sure.formUnion(Terminology.histologyGroups[v] ?? [v])
            amb.formUnion(Terminology.histologyAmbiguous[v] ?? [])
        }
        return (sure, amb.subtracting(sure))
    }

    static func histologyCheck(_ include: [String], _ exclude: [String], _ histology: String?) -> TV {
        if include.isEmpty && exclude.isEmpty { return .true }
        guard let h = histology, !h.isEmpty, h != "other" else { return .unknown }
        var parts: [TV] = []
        if !include.isEmpty {
            let (sure, amb) = histologyExpand(include)
            parts.append(sure.contains(h) ? .true : amb.contains(h) ? .unknown : .false)
        }
        if !exclude.isEmpty {
            let (sure, amb) = histologyExpand(exclude)
            parts.append(sure.contains(h) ? .false : amb.contains(h) ? .unknown : .true)
        }
        return Kleene.and(parts)
    }

    static func fmtHistology(_ values: [String]) -> String {
        values.map { Terminology.histologyDE[$0] ?? $0 }.joined(separator: " oder ")
    }

    // MARK: - Therapie-Setting und Eingriffe

    private static let settingAdvanced = ["metasta", "advanced", "unresectable", "inoperable", "recurren", "relapse", "palliativ", "refractory"]
    private static let settingEarly = ["adjuvant", "neoadjuvant", "perioperativ", "curative", "early", "localized", "kurativ"]

    /// Behandlungs-Setting grob: „advanced“ oder „early“.
    static func settingGroups(_ text: String?) -> Set<String> {
        let t = Py.lower(text ?? "")
        var out = Set<String>()
        if settingAdvanced.contains(where: { Py.contains(t, $0) }) { out.insert("advanced") }
        if settingEarly.contains(where: { Py.contains(t, $0) }) { out.insert("early") }
        return out
    }

    static let procedureClasses: Set<String> = ["surgery", "radiotherapy"]

    /// `^\s*(any\s+|prior\s+|previous\s+|recent\s+)?(surgery|surgical procedure|operation|radiotherapy|radiation( therapy)?|irradiation)\s*$`
    /// mit `re.IGNORECASE` (handgeschrieben, ohne Regex-Engine).
    static func genericProcedure(_ label: String) -> Bool {
        let s = Py.scalars(label)
        let n = s.count
        func skipSpaces(_ i: Int) -> Int {
            var j = i
            while j < n && Py.isSpace(s[j].value) { j += 1 }
            return j
        }
        func matchesWord(_ i: Int, _ word: String) -> Int? {
            var j = i
            for w in word.unicodeScalars {
                guard j < n, ciEqual(s[j], w) else { return nil }
                j += 1
            }
            return j
        }
        func restIsSpace(_ i: Int) -> Bool { skipSpaces(i) == n }
        func core(_ i: Int) -> Bool {
            for alt in ["surgery", "surgical procedure", "operation", "radiotherapy", "irradiation"] {
                if let e = matchesWord(i, alt), restIsSpace(e) { return true }
            }
            if let e = matchesWord(i, "radiation") {
                if restIsSpace(e) { return true }
                if let e2 = matchesWord(e, " therapy"), restIsSpace(e2) { return true }
            }
            return false
        }
        let start = skipSpaces(0)
        for prefix in ["any", "prior", "previous", "recent"] {
            if let e = matchesWord(start, prefix), e < n, Py.isSpace(s[e].value), core(skipSpaces(e)) { return true }
        }
        return core(start)
    }

    /// Zeichenvergleich wie Pythons `re.IGNORECASE` für ein ASCII-Musterzeichen (Kleinbuchstabe oder Leerzeichen).
    private static func ciEqual(_ ch: Unicode.Scalar, _ pattern: Unicode.Scalar) -> Bool {
        if ch == pattern { return true }
        let v = ch.value
        if v < 0x80 { return v >= 0x41 && v <= 0x5A && v + 32 == pattern.value }
        if pattern == "i" && (v == 0x130 || v == 0x131) { return true }  // İ, ı
        if pattern == "s" && v == 0x17F { return true }  // ſ
        if pattern == "k" && v == 0x212A { return true }  // Kelvin
        let lm = ch.properties.lowercaseMapping.unicodeScalars
        return lm.count == 1 && lm.first! == pattern
    }

    // MARK: - Varianten

    static func variantNorm(_ s: String) -> String {
        var t = Py.lower(s)
        for (a, b) in [("exon", "ex"), ("deletion", "del"), ("insertion", "ins"), ("substitution", ""), ("mutation", ""),
                       ("p.", ""), (" ", ""), ("-", ""), ("_", "")] {
            t = Py.replace(t, a, b)
        }
        return t
    }

    // Erkannte Schreibweisen konkreter Varianten (nach `variantNorm`). Nur zwischen erkannten Schreibweisen ist ein
    // „nicht erfüllt“ sicher; sonst (Freitext, „other“, cDNA, Assay-Namen) bleibt der Vergleich „unbekannt“.

    /// Erkannte Schreibweise einer normalisierten Variante (`variant_notation` in engine.py).
    enum VariantNotation: Equatable, Sendable {
        /// Austausch: Ausgangsaminosäure, Position, Zielaminosäure (`x` = beliebig, `*` = Stopp), z. B. l858r, g719x, v600
        case sub(ref: Unicode.Scalar, pos: Int, alt: Unicode.Scalar)
        /// Deletion/Insertion auf Proteinebene (von, bis, "del" | "ins"), z. B. e746a750del, d770n771inssvd
        case ind(from: Int, to: Int, kind: String)
        /// Exon-Ereignis ("del" | "ins" | "skipping" | `nil` = beliebig), z. B. ex19del, ex14skipping, ex19
        case exon(Int, kind: String?)
    }

    private static let aa1: Set<Unicode.Scalar> = Set("acdefghiklmnpqrstvwy".unicodeScalars)
    private static let aa3: [String: Unicode.Scalar] = [
        "ala": "a", "arg": "r", "asn": "n", "asp": "d", "cys": "c", "gln": "q", "glu": "e", "gly": "g", "his": "h",
        "ile": "i", "leu": "l", "lys": "k", "met": "m", "phe": "f", "pro": "p", "ser": "s", "thr": "t", "trp": "w",
        "tyr": "y", "val": "v",
    ]
    /// Reihenfolge wie `_IND_KINDS` (erstes passendes Präfix gewinnt)
    private static let indKinds: [(prefix: [Unicode.Scalar], kind: String)] = [
        (Array("delins".unicodeScalars), "del"), (Array("del".unicodeScalars), "del"),
        (Array("ins".unicodeScalars), "ins"), (Array("dup".unicodeScalars), "ins"),
    ]
    private static let exonKinds: [(suffix: [Unicode.Scalar], kind: String?)] = [
        ([], nil), (Array("del".unicodeScalars), "del"), (Array("dels".unicodeScalars), "del"),
        (Array("ins".unicodeScalars), "ins"), (Array("inss".unicodeScalars), "ins"),
        (Array("skipping".unicodeScalars), "skipping"), (Array("skip".unicodeScalars), "skipping"),
    ]
    /// Exon-Grenzen (Codons), um Deletionen/Insertionen auf Proteinebene einem Exon-Ereignis zuzuordnen
    static let geneExons: [String: [(exon: Int, lo: Int, hi: Int)]] = [
        "EGFR": [(18, 688, 728), (19, 729, 761), (20, 762, 823), (21, 824, 875)],
    ]
    /// Verneinungen in einer Variantenangabe („without T790M“, „non-V600“, „keine ESR1-Mutation“)
    private static let negationWords: Set<String> = [
        "without", "non", "not", "no", "excluding", "except", "negative", "absent", "absence", "wildtype",
        "kein", "keine", "ohne", "nicht",
    ]
    private static let negationPairs: [(String, String)] = [("other", "than"), ("wild", "type")]
    /// Herkunft (Keimbahn/somatisch); Reihenfolge wie `_ORIGIN_WORDS` (beim Entfernen relevant)
    private static let originWords: [(origin: String, words: [String])] = [
        ("germline", ["germline", "keimbahn"]), ("somatic", ["somatic", "somatisch"]),
    ]

    @inline(__always) private static func isASCIIDigit(_ u: Unicode.Scalar) -> Bool { u.value >= 0x30 && u.value <= 0x39 }

    /// `_ascii_words`: Wörter aus ASCII-Buchstaben/-Ziffern, jedes andere Zeichen trennt.
    static func asciiWords(_ s: String) -> [String] {
        var words: [String] = []
        var cur = String.UnicodeScalarView()
        for u in s.unicodeScalars {
            let v = u.value
            if v < 0x80 && ((v >= 0x30 && v <= 0x39) || (v >= 0x41 && v <= 0x5A) || (v >= 0x61 && v <= 0x7A)) {
                cur.append(u)
            } else if !cur.isEmpty {
                words.append(String(cur))
                cur = String.UnicodeScalarView()
            }
        }
        if !cur.isEmpty { words.append(String(cur)) }
        return words
    }

    static func variantNegated(_ s: String) -> Bool {
        let w = asciiWords(s)
        if w.contains(where: { negationWords.contains($0) }) { return true }
        for i in w.indices.dropLast() where negationPairs.contains(where: { $0.0 == w[i] && $0.1 == w[i + 1] }) { return true }
        return false
    }

    static func variantOrigins(_ s: String) -> Set<String> {
        Set(originWords.filter { o in o.words.contains { Py.contains(s, $0) } }.map(\.origin))
    }

    static func stripOrigin(_ s: String) -> String {
        var t = s
        for o in originWords {
            for w in o.words { t = Py.replace(t, w, "") }
        }
        return t
    }

    /// `_read_residue`: Aminosäure (Ein- oder Dreibuchstabencode) mit Position ab Index i.
    private static func readResidue(_ s: [Unicode.Scalar], _ i: Int) -> (aa: Unicode.Scalar, pos: Int, next: Int)? {
        let n = s.count
        let aa: Unicode.Scalar
        let j: Int
        if i + 1 < n && aa1.contains(s[i]) && isASCIIDigit(s[i + 1]) {
            aa = s[i]
            j = i + 1
        } else if i + 3 < n, let a = aa3Code(s[i..<(i + 3)]), isASCIIDigit(s[i + 3]) {
            aa = a
            j = i + 3
        } else {
            return nil
        }
        var k = j
        while k < n && isASCIIDigit(s[k]) { k += 1 }
        guard k - j <= 5 else { return nil }
        return (aa, number(s[j..<k]), k)
    }

    private static func aa3Code(_ s: ArraySlice<Unicode.Scalar>) -> Unicode.Scalar? {
        guard s.count == 3, s.allSatisfy({ $0.value < 0x80 }) else { return nil }
        return aa3[String(String.UnicodeScalarView(s))]
    }

    /// Dezimalzahl aus ASCII-Ziffern (höchstens 5 Stellen, kein Überlauf).
    private static func number(_ s: ArraySlice<Unicode.Scalar>) -> Int {
        s.reduce(0) { $0 * 10 + Int($1.value - 0x30) }
    }

    /// `variant_notation`: erkannte Schreibweise einer normalisierten Variante, `nil` = nicht erkannt.
    static func variantNotation(_ v: String) -> VariantNotation? {
        let s = Array(v.unicodeScalars)
        let n = s.count
        if n >= 2 && s[0] == "e" && s[1] == "x" {
            var k = 2
            while k < n && isASCIIDigit(s[k]) { k += 1 }
            guard k > 2 && k <= 5 else { return nil }
            let rest = Array(s[k...])
            guard let entry = exonKinds.first(where: { $0.suffix == rest }) else { return nil }
            return .exon(number(s[2..<k]), kind: entry.kind)
        }
        guard let first = readResidue(s, 0) else { return nil }
        var i = first.next
        var rest = Array(s[i...])
        if rest.isEmpty || rest == ["x"] { return .sub(ref: first.aa, pos: first.pos, alt: "x") }
        if rest == ["*"] || rest == ["t", "e", "r"] { return .sub(ref: first.aa, pos: first.pos, alt: "*") }
        if rest.count == 1 && aa1.contains(rest[0]) { return .sub(ref: first.aa, pos: first.pos, alt: rest[0]) }
        if let alt = aa3Code(rest[...]) { return .sub(ref: first.aa, pos: first.pos, alt: alt) }
        var to = first.pos
        if let second = readResidue(s, i) {
            to = second.pos
            i = second.next
            rest = Array(s[i...])
        }
        for k in indKinds where rest.starts(with: k.prefix)
            && rest[k.prefix.count...].allSatisfy({ aa1.contains($0) || $0 == "x" }) {
            return first.pos <= to ? .ind(from: first.pos, to: to, kind: k.kind) : nil
        }
        return nil
    }

    /// `_exon_event`: Exon-Ereignis selbst bzw. Deletion/Insertion, über die Exon-Grenzen des Gens zugeordnet.
    private static func exonEvent(_ marker: String, _ n: VariantNotation) -> (exon: Int, kind: String?)? {
        switch n {
        case .exon(let e, let kind): return (e, kind)
        case .ind(let from, let to, let kind):
            for e in geneExons[marker] ?? [] where e.lo <= from && to <= e.hi { return (e.exon, kind) }
            return nil
        case .sub: return nil
        }
    }

    /// `_compare_notations`: geforderte Variante a gegen Profilvariante p, beide in erkannter Schreibweise.
    private static func compareNotations(_ marker: String, _ a: VariantNotation, _ p: VariantNotation) -> TV {
        if case .sub(let aRef, let aPos, let aAlt) = a, case .sub(let pRef, let pPos, let pAlt) = p {
            if aPos != pPos { return .false }  // andere Position
            if aRef != pRef { return .unknown }  // widersprüchliche Ausgangsaminosäure
            if aAlt == "x" || aAlt == pAlt { return .true }  // „G719X“: jeder Austausch an Position 719
            return pAlt == "x" ? .unknown : .false
        }
        if case .sub = a { return substitutionVersus(p) }
        if case .sub = p { return substitutionVersus(a) }
        if case .ind = a, case .ind = p { return a == p ? .unknown : .false }  // gleiche Position: nur andere Schreibweise
        guard let ea = exonEvent(marker, a), let ep = exonEvent(marker, p) else { return .unknown }
        if ea.exon != ep.exon { return .false }  // anderes Exon
        if case .ind = a {  // bestimmte Deletion/Insertion gefordert, Profil nennt nur das Exon-Ereignis
            return (ep.kind == "del" || ep.kind == "ins") && ep.kind != ea.kind ? .false : .unknown
        }
        if ea.kind == nil || ea.kind == ep.kind { return .true }
        if ep.kind == nil || ea.kind == "skipping" || ep.kind == "skipping" { return .unknown }
        return .false
    }

    /// Ein Austausch ist keine Deletion/Insertion; Exon-Skipping kann aber durch einen Austausch entstehen.
    private static func substitutionVersus(_ other: VariantNotation) -> TV {
        switch other {
        case .ind: return .false
        case .exon(_, let kind): return kind == "del" || kind == "ins" ? .false : .unknown
        case .sub: return .unknown  // nicht erreicht (Austausch gegen Austausch oben)
        }
    }

    /// `_concrete_variant`: konkrete Variante (normalisiert) gegen die normalisierte Profilvariante.
    private static func concreteVariant(_ marker: String, _ a: String, _ pv: String, _ pNotation: VariantNotation?) -> TV {
        if a.isEmpty || pv.isEmpty { return .unknown }
        if a.unicodeScalars.elementsEqual(pv.unicodeScalars) { return .true }
        if let an = variantNotation(a), let pn = pNotation { return compareNotations(marker, an, pn) }
        return Py.contains(pv, a) || Py.contains(a, pv) ? .true : .unknown
    }

    private static let egfrCommon = ["ex19del", "l858r"]
    private static let egfrSensitizing = egfrCommon + ["g719", "l861q", "s768i"]
    private static let activatingVariants: [String: [String]] = [
        "EGFR": egfrSensitizing + ["ex20ins"], "KRAS": ["g12", "g13", "q61"], "NRAS": ["g12", "g13", "q61"],
        "BRAF": ["v600"], "ERBB2": ["ex20ins", "s310", "l755", "v777"], "PIK3CA": ["e542", "e545", "h1047"],
    ]
    /// Reihenfolge wie das Python-Dict (erster Schlüssel, der in der Alternative vorkommt, gewinnt).
    private static let variantClasses: [(String, [String: [String]])] = [
        ("activating", activatingVariants), ("actionable", activatingVariants), ("targetable", activatingVariants),
        ("driver", activatingVariants), ("oncogenic", activatingVariants),
        ("sensitizing", ["EGFR": egfrSensitizing]), ("sensitising", ["EGFR": egfrSensitizing]),
        ("common", ["EGFR": egfrCommon]), ("classical", ["EGFR": egfrCommon]), ("classic", ["EGFR": egfrCommon]),
    ]
    /// Begriffe ohne Einschränkung der Variante. Herkunft (germline/somatic) zählt nicht dazu: Sie muss im Profil stehen.
    private static let genericVariantTerms = ["any", "pathogenic", "deleterious", "mutation", "mutated", "alteration",
                                              "loss of function", "loss-of-function"]

    /// Erfüllt die Profilvariante eine der geforderten Alternativen? (Eingaben kleingeschrieben.)
    ///
    /// Konkrete Varianten (mit Ziffern): gleiche Schreibweise oder Teilstring ⇒ TRUE. FALSE nur, wenn beide Seiten in einer
    /// erkannten, vergleichbaren Schreibweise stehen (`variantNotation`: L858R/G719X, E746_A750del, „exon 19 deletion“),
    /// sonst UNKNOWN. Klassen („activating“) über Tabellen; generische Begriffe genügen. Verneinte Angaben („without T790M“,
    /// „non-V600“) und eine geforderte Herkunft (germline/somatic), die das Profil nicht nennt, ergeben höchstens UNKNOWN.
    static func variantSatisfies(_ marker: String, _ alts: [String], _ profileVariant: String) -> TV {
        if variantNegated(profileVariant) { return .unknown }
        let wanted = alts.reduce(into: Set<String>()) { $0.formUnion(variantOrigins($1)) }
        let originOK = wanted.count != 1 || !wanted.isDisjoint(with: variantOrigins(profileVariant))  // „germline or somatic“: egal
        let pv = variantNorm(stripOrigin(profileVariant))
        let pNotation = variantNotation(pv)
        var pForms = [pv]
        if let pn = pNotation, case .ind = pn, let e = exonEvent(marker, pn) { pForms.append("ex\(e.exon)\(e.kind ?? "")") }
        var undecided = false, found = false
        for alt in alts {
            if variantNegated(alt) {
                undecided = true
                continue
            }
            let a = stripOrigin(alt)
            if asciiWords(a).isEmpty && !variantOrigins(alt).isEmpty {  // nur die Herkunft („germline“)
                found = true
                break
            }
            if a.unicodeScalars.contains(where: Py.isDecimal) {  // konkrete Variante: Exon 19, L858R, G12C, V600E
                let v = concreteVariant(marker, variantNorm(a), pv, pNotation)
                if v == .true {
                    found = true
                    break
                }
                if v == .unknown { undecided = true }
                continue
            }
            if let table = variantClasses.first(where: { Py.contains(a, $0.0) })?.1 {
                if let known = table[marker], !known.isEmpty, !pv.isEmpty,
                   pForms.contains(where: { f in known.contains { Py.startsWith(f, $0) || Py.contains(f, $0) } }) {
                    found = true
                    break
                }
                undecided = true
                continue
            }
            if genericVariantTerms.contains(where: { Py.contains(a, $0) }) {
                found = true
                break
            }
            undecided = true
        }
        if found { return originOK ? .true : .unknown }
        return undecided ? .unknown : .false
    }

    /// `re.split(r"\bor\b|,|/|;", text)`
    static func splitVariantAlternatives(_ text: String) -> [String] {
        let s = Py.scalars(text)
        let n = s.count
        var parts: [String] = []
        var start = 0
        var i = 0
        while i < n {
            let u = s[i]
            if u == "," || u == "/" || u == ";" {
                parts.append(String(String.UnicodeScalarView(s[start..<i])))
                i += 1
                start = i
                continue
            }
            if u == "o", i + 1 < n, s[i + 1] == "r", i == 0 || !Py.isWord(s[i - 1]), i + 2 == n || !Py.isWord(s[i + 2]) {
                parts.append(String(String.UnicodeScalarView(s[start..<i])))
                i += 2
                start = i
                continue
            }
            i += 1
        }
        parts.append(String(String.UnicodeScalarView(s[start..<n])))
        return parts
    }

    /// `[a.strip().lower() for a in re.split(...) if a.strip()]`
    static func variantAlternatives(_ text: String) -> [String] {
        splitVariantAlternatives(text).compactMap { a in
            let t = Py.strip(a)
            return t.isEmpty ? nil : Py.lower(t)
        }
    }

    // MARK: - Stadien

    /// `re.match(r"^(IV|V|I{1,3}|0)", v)` → gefundene Gruppe
    private static func romanPrefix(_ s: [Unicode.Scalar]) -> String? {
        guard let f = s.first else { return nil }
        if f == "I" && s.count > 1 && s[1] == "V" { return "IV" }
        if f == "V" { return "V" }
        if f == "I" {
            var k = 1
            while k < 3 && k < s.count && s[k] == "I" { k += 1 }
            return String(repeating: "I", count: k)
        }
        if f == "0" { return "0" }
        return nil
    }

    static func romanPart(_ value: String) -> String {
        let v = Py.upper(Py.strip(value))
        return romanPrefix(Py.scalars(v)) ?? v
    }

    /// 'III' trifft 'IIIB'; 'IIIB' nur 'IIIB'; 'I' nicht 'IV'; 'M1' trifft 'M1a'.
    static func stageMatches(_ criterionValue: String, _ profileValue: String) -> Bool {
        let c = Py.upper(Py.strip(criterionValue)), p = Py.upper(Py.strip(profileValue))
        if c == p && c.unicodeScalars.elementsEqual(p.unicodeScalars) { return true }
        let cs = Py.scalars(c), ps = Py.scalars(p)
        if romanPrefix(cs) != nil && romanPrefix(ps) != nil {
            return romanPart(c) == romanPart(p) && Py.startsWith(p, c)
        }
        guard Py.startsWith(p, c) else { return false }
        if cs.count < ps.count && Py.isDigit(ps[cs.count]) { return false }
        return true
    }

    // MARK: - Krankheitsbereiche (MeSH)

    static let meshAreas: Set<String> = [
        "Infections", "Neoplasms", "Musculoskeletal Diseases", "Digestive System Diseases", "Stomatognathic Diseases",
        "Respiratory Tract Diseases", "Otorhinolaryngologic Diseases", "Nervous System Diseases", "Eye Diseases",
        "Urogenital Diseases", "Female Urogenital Diseases and Pregnancy Complications", "Male Urogenital Diseases",
        "Cardiovascular Diseases", "Hemic and Lymphatic Diseases",
        "Congenital, Hereditary, and Neonatal Diseases and Abnormalities", "Skin and Connective Tissue Diseases",
        "Nutritional and Metabolic Diseases", "Endocrine System Diseases", "Immune System Diseases",
        "Disorders of Environmental Origin", "Wounds and Injuries", "Mental Disorders", "Chemically-Induced Disorders",
        "Occupational Diseases",
    ]
    private static let congenital = "Congenital, Hereditary, and Neonatal Diseases and Abnormalities"
    private static let urogenital: Set<String> = ["Urogenital Diseases", "Female Urogenital Diseases and Pregnancy Complications", "Male Urogenital Diseases"]
    static let icdAreasTable: [(lo: String, hi: String, areas: Set<String>)] = [
        ("A00", "B99", ["Infections"]),
        ("C00", "D48", ["Neoplasms"]),
        ("D50", "D89", ["Hemic and Lymphatic Diseases", "Immune System Diseases"]),
        ("E00", "E69", ["Endocrine System Diseases", "Nutritional and Metabolic Diseases"]),
        ("E70", "E90", ["Nutritional and Metabolic Diseases", congenital]),
        ("F00", "F03", ["Mental Disorders", "Nervous System Diseases"]),
        ("F04", "F99", ["Mental Disorders"]),
        ("G00", "G99", ["Nervous System Diseases"]),
        ("H00", "H59", ["Eye Diseases"]),
        ("H60", "H95", ["Otorhinolaryngologic Diseases"]),
        ("I00", "I99", ["Cardiovascular Diseases"]),
        ("J00", "J99", ["Respiratory Tract Diseases"]),
        ("K00", "K14", ["Stomatognathic Diseases", "Digestive System Diseases"]),
        ("K20", "K93", ["Digestive System Diseases"]),
        ("L00", "L99", ["Skin and Connective Tissue Diseases"]),
        ("M00", "M99", ["Musculoskeletal Diseases", "Skin and Connective Tissue Diseases"]),
        ("N00", "N99", urogenital),
        ("O00", "O99", ["Female Urogenital Diseases and Pregnancy Complications"]),
        ("P00", "P96", [congenital]),
        ("Q00", "Q99", [congenital]),
        ("S00", "T35", ["Wounds and Injuries"]),
        ("T36", "T65", ["Chemically-Induced Disorders"]),
    ]

    static func icdAreas(_ code: String) -> Set<String> {
        let k = Py.prefix(icdNorm(code), 3)
        guard !k.isEmpty else { return [] }
        var out = Set<String>()
        for e in icdAreasTable where Py.lessOrEqual(e.lo, k) && Py.lessOrEqual(k, e.hi) { out.formUnion(e.areas) }
        return out
    }

    /// Bereiche aller aktiven, nicht verneinten Diagnosen; `nil`, wenn die Grunderkrankung nicht zuordenbar ist
    /// oder keine Bereiche bekannt sind.
    static func profileAreas(_ p: Profile) -> Set<String>? {
        var out = Set<String>()
        for pc in p.conditions {
            if pc.verification == "refuted" { continue }
            if let cs = pc.clinicalStatus, cs != "active" { continue }
            let icd = pc.codes.filter { $0.system == "ICD-10-GM" }.map(\.code)
            var areas = Set<String>()
            for c in icd { areas.formUnion(icdAreas(c)) }
            if areas.isEmpty {
                if pc.primary == true { return nil }
                continue
            }
            out.formUnion(areas)
        }
        return out.isEmpty ? nil : out
    }

    static func trialAreas(_ t: TrialEntry) -> Set<String> {
        Set((t.meshTerms + t.meshAncestors).filter { meshAreas.contains($0) })
    }
}
