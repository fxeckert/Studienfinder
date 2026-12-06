//  EngineTextFormatter.swift
//  Studienfinder
//
//  Lesbare deutsche Begründungen aus den Texten der Engine (nur Anzeige). Die Engine bleibt unverändert, weil ihre
//  Texte Teil der Konformität mit der Python-Referenz sind; die App formuliert sie genau an einer Stelle um: wenn
//  `ConditionLine.text` entsteht (`ConditionLine.displayReason(raw:condition:)`). Damit wirkt die Umformulierung auf
//  `reasonText`, `displayText`, die Unterzeilen in Listen und VoiceOver.
//
//  `EngineTextFormatter.german(_:)` ersetzt nur gezielte Muster der Engine-Notation:
//  - ISO-Datum „2026-03-12“ → „12. März 2026“
//  - Dezimalpunkt zwischen Ziffern → Komma („1.5“ → „1,5“); Datumsangaben mit Punkt („04.12.2026“), Versionen und
//    Kennungen mit mehreren Punkten bleiben unberührt
//  - Vielfache der Normgrenze: „= 1.00×ONG“ → „, das ist das 1,00-Fache der oberen Normgrenze“,
//    „≤ 2.5 × ONG“ → „höchstens das 2,5-Fache der oberen Normgrenze“, „1–3 × ONG“ → „das 1- bis 3-Fache …“;
//    UNG → „unteren Normgrenze“
//  - „≤“ → „höchstens“, „≥“ → „mindestens“, „<“ → „unter“, „>“ → „über“, „≈“ → „entspricht etwa“, „≠“ → „ungleich“
//    (nur als eigenes Wort, also nach Anfang, Leerzeichen oder Klammer und vor einem Leerzeichen); „zwischen“ bleibt
//  Text in deutschen Anführungszeichen („…“) ist ein Label aus der Aufbereitung (oft englisch, z. B. „RECIST 1.1“)
//  und bleibt wörtlich.
//
//  `BiomarkerReasonText.german(_:condition:)` ersetzt bei Biomarker-Bedingungen das englische Label aus der
//  Aufbereitung („EGFR exon 19 deletion or exon 21 L858R mutation“) durch den Markernamen und übersetzt Befund und
//  Variante mit den deutschen Namen aus dem Biomarker-Katalog. Der englische Registertext steht weiter als Original
//  auf der Kriterium-Seite.

import Foundation
import StudienfinderCore

enum EngineTextFormatter {
    /// Deutsche Lesefassung eines Engine-Textes (siehe Dateikopf).
    static func german(_ text: String) -> String {
        outsideQuotes(text) { segment in
            var result = isoDates(segment)
            result = decimalCommas(result)
            result = normLimits(result)
            result = symbols(result)
            return result
        }
    }

    // MARK: Bausteine

    private static let months = [
        "Januar", "Februar", "März", "April", "Mai", "Juni", "Juli", "August", "September", "Oktober", "November",
        "Dezember",
    ]

    /// Wendet `transform` nur auf Abschnitte außerhalb von „…“ an.
    private static func outsideQuotes(_ text: String, _ transform: (String) -> String) -> String {
        var result = ""
        var rest = Substring(text)
        while let open = rest.firstIndex(of: "„") {
            result += transform(String(rest[..<open]))
            let afterOpen = rest.index(after: open)
            guard let close = rest[afterOpen...].firstIndex(of: "“") else {
                result += rest[open...]
                return result
            }
            result += rest[open...close]
            rest = rest[rest.index(after: close)...]
        }
        return result + transform(String(rest))
    }

    /// „2026-03-12“ → „12. März 2026“ (nur gültige Monate 01–12 und Tage 01–31).
    private static func isoDates(_ text: String) -> String {
        replace(#"\b(\d{4})-(\d{2})-(\d{2})\b"#, in: text) { groups in
            guard let year = Int(groups[1]), let month = Int(groups[2]), let day = Int(groups[3]),
                  (1...12).contains(month), (1...31).contains(day)
            else { return nil }
            return "\(day). \(months[month - 1]) \(year)"
        }
    }

    /// Dezimalpunkt zwischen Ziffern → Komma, aber nicht in Folgen mit mehreren Punkten (Datum, Version, Kennung).
    private static func decimalCommas(_ text: String) -> String {
        replace(#"(?<![\d.,])(\d+)\.(\d+)(?![.,]?\d)"#, in: text) { groups in
            "\(groups[1]),\(groups[2])"
        }
    }

    /// Vielfache der Normgrenze (nach `decimalCommas`, vor `symbols`): Messwert „ = 1,00×ONG“ → „, das ist das
    /// 1,00-Fache der oberen Normgrenze“, Grenze „2,5 × ONG“ → „das 2,5-Fache …“, Spanne „1–3 × ONG“ → „das 1- bis
    /// 3-Fache …“; UNG → „unteren“.
    private static func normLimits(_ text: String) -> String {
        let number = #"\d+(?:,\d+)?"#
        let ranges = replace("(\(number))–(\(number)) ?× ?(ONG|UNG)\\b", in: text) { groups in
            "das \(groups[1])- bis \(groups[2])-Fache der \(normSide(groups[3])) Normgrenze"
        }
        return replace("( = )?(\(number)) ?× ?(ONG|UNG)\\b", in: ranges) { groups in
            let prefix = groups[1].isEmpty ? "das" : ", das ist das"
            return "\(prefix) \(groups[2])-Fache der \(normSide(groups[3])) Normgrenze"
        }
    }

    private static func normSide(_ tag: String) -> String {
        tag == "ONG" ? "oberen" : "unteren"
    }

    /// Vergleichszeichen als Wörter (nur als eigenes Wort).
    private static func symbols(_ text: String) -> String {
        let words: [Character: String] = [
            "≤": "höchstens", "≥": "mindestens", "<": "unter", ">": "über", "≈": "entspricht etwa", "≠": "ungleich",
        ]
        return replace(#"(^|[\s(])([≤≥<>≈≠]) "#, in: text) { groups in
            guard let symbol = groups[2].first, let word = words[symbol] else { return nil }
            return "\(groups[1])\(word) "
        }
    }

    /// Ersetzt alle Treffer von `pattern`; `replacement` bekommt die Gruppen (0 = ganzer Treffer) und liefert den
    /// neuen Text oder `nil` (Treffer bleibt).
    static func replace(_ pattern: String, in text: String, _ replacement: ([String]) -> String?) -> String {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return text }
        let source = text as NSString
        var result = ""
        var location = 0
        for match in regex.matches(in: text, range: NSRange(location: 0, length: source.length)) {
            let groups = (0..<match.numberOfRanges).map { index -> String in
                let range = match.range(at: index)
                return range.location == NSNotFound ? "" : source.substring(with: range)
            }
            guard let new = replacement(groups) else { continue }
            result += source.substring(with: NSRange(location: location, length: match.range.location - location))
            result += new
            location = match.range.location + match.range.length
        }
        result += source.substring(from: location)
        return result
    }
}

// MARK: - Biomarker

enum BiomarkerReasonText {
    /// Deutsche Begründung einer Biomarker-Bedingung. `reason` ist der Engine-Text ohne Verneinungsklammer. Andere
    /// Bedingungsarten und Texte ohne das Label der Bedingung (z. B. Hormonrezeptor) bleiben unverändert.
    static func german(_ reason: String, condition: Condition) -> String {
        guard condition.kind == "biomarker", let markerRaw = condition.marker, !markerRaw.isEmpty else { return reason }
        // Wie die Engine: das Label der Bedingung, ohne Label der Markername.
        let label = condition.label.flatMap { $0.isEmpty ? nil : $0 } ?? markerRaw
        let prefix = "\(label): "
        guard reason.hasPrefix(prefix) else { return reason }
        let marker = ResultsFormat.nonEmpty(markerRaw) ?? markerRaw
        return "\(marker): \(germanFinding(String(reason.dropFirst(prefix.count))))"
    }

    /// Befundteil nach „{Label}: “ (Muster aus `Evaluator.biomarker`).
    private static func germanFinding(_ text: String) -> String {
        if text == "nicht getestet/keine Angabe" { return "nicht getestet oder keine Angabe" }
        if let groups = match(#"^Befund „(.*)“, gefordert „(.*)“$"#, text) {
            return "Befund „\(result(groups[1]))“, gefordert „\(result(groups[2]))“"
        }
        if let groups = match(#"^Befund „(.*)“ nicht eindeutig vergleichbar mit „(.*)“$"#, text) {
            return "Befund „\(result(groups[1]))“ nicht eindeutig vergleichbar mit „\(result(groups[2]))“"
        }
        if let groups = match(#"^Variante nicht angegeben \(gefordert (.*)\)$"#, text) {
            return "Variante nicht angegeben (gefordert: \(variant(groups[1])))"
        }
        if let groups = match(#"^Variante (.*) – ob „(.*)“ zutrifft, ist nicht automatisch entscheidbar$"#, text) {
            let wanted = variant(groups[2])
            return "Variante \(variant(groups[1])) – ob „\(wanted)“ zutrifft, ist nicht automatisch entscheidbar"
        }
        if let groups = match(#"^Variante (.*), gefordert (.*)$"#, text) {
            return "Variante \(variant(groups[1])), gefordert \(variant(groups[2]))"
        }
        // Erfüllt: „{Befund}“ oder „{Befund} ({Variante})“.
        if let groups = match(#"^(\S+)(?: \((.*)\))?$"#, text), Terminology.biomarkerResults.contains(groups[1]) {
            let note = groups[2].isEmpty ? "" : " (\(variant(groups[2])))"
            return result(groups[1]) + note
        }
        return text
    }

    /// Deutscher Name eines Befundwerts (Biomarker-Katalog); unbekannte Werte bleiben.
    static func result(_ code: String) -> String {
        ProfileBiomarkerCatalog.resultTitle(code)
    }

    /// Deutsche Schreibweise einer Variante: bekannte Varianten aus dem Katalog, sonst einzelne englische Wörter.
    static func variant(_ text: String) -> String {
        if let known = knownVariants[text.lowercased()] { return known }
        return EngineTextFormatter.replace(#"\b[A-Za-z]+\b"#, in: text) { groups in
            variantWords[groups[0].lowercased()]
        }
    }

    private static let knownVariants: [String: String] = [
        "exon 19 deletion": "Exon-19-Deletion",
        "exon 20 insertion": "Exon-20-Insertion",
        "exon 21 l858r": "L858R (Exon 21)",
        "germline": "vererbt (Keimbahn)",
        "somatic": "nur im Tumor (somatisch)",
        "ish positive": "ISH positiv",
        "ish negative": "ISH negativ",
        "ihc 2+, ish negative": "IHC 2+, ISH negativ",
        "other": "andere Variante",
    ]

    private static let variantWords: [String: String] = [
        "exon": "Exon", "deletion": "Deletion", "insertion": "Insertion", "mutation": "Mutation",
        "mutations": "Mutationen", "positive": "positiv", "negative": "negativ", "or": "oder", "and": "und",
        "amplification": "Amplifikation", "fusion": "Fusion", "rearrangement": "Umlagerung", "other": "andere",
        "skipping": "Skipping",
    ]

    private static func match(_ pattern: String, _ text: String) -> [String]? {
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let found = regex.firstMatch(in: text, range: NSRange(location: 0, length: (text as NSString).length))
        else { return nil }
        return (0..<found.numberOfRanges).map { index in
            let range = found.range(at: index)
            return range.location == NSNotFound ? "" : (text as NSString).substring(with: range)
        }
    }
}
