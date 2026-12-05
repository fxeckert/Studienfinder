import Foundation
import Testing
@testable import StudienfinderCore

/// Randfälle der Python-Semantik (Zahlenformate, re.split, Regex mit IGNORECASE, Teildaten, Groß-/Kleinschreibung).
@Suite("Python-Parität (Randfälle)")
struct PythonParityTests {
    @Test("format(x, 'g'), '.0f', '.2f' wie CPython (Banker's Rounding auf dem Binärwert)")
    func numberFormats() {
        for (v, g, f0, f2) in pythonNumberFormats {
            #expect(Py.g(v) == g, "g(\(v))")
            #expect(Py.f0(v) == f0, ".0f(\(v))")
            #expect(Py.f2(v) == f2, ".2f(\(v))")
        }
    }

    @Test("round() wie Python (Gleichstand zur geraden Zahl)")
    func pythonRound() {
        #expect(Int(0.5.rounded(.toNearestOrEven)) == 0)
        #expect(Int(1.5.rounded(.toNearestOrEven)) == 2)
        #expect(Int(2.5.rounded(.toNearestOrEven)) == 2)
        #expect(Int(424.5.rounded(.toNearestOrEven)) == 424)
    }

    @Test("re.split(r\"\\bor\\b|,|/|;\", s)")
    func variantSplit() {
        for (s, expected) in pythonVariantSplits {
            #expect(EngineFn.splitVariantAlternatives(s) == expected, "\(s)")
        }
        #expect(MatchingEngine.variantAlternatives("Exon 19 deletion or L858R") == ["exon 19 deletion", "l858r"])
    }

    @Test("Regex für generische Eingriffe (re.IGNORECASE, \\s, $)")
    func genericProcedure() {
        for (label, expected) in pythonGenericProcedure {
            #expect(EngineFn.genericProcedure(label) == expected, "\(label.debugDescription)")
        }
    }

    @Test("parse_date inkl. date.fromisoformat-Eigenheiten und int()-Syntax")
    func parseDates() {
        for (text, expected) in pythonParseDates {
            #expect(MatchingEngine.parseDate(text)?.iso == expected, "\(text.debugDescription)")
        }
        #expect(MatchingEngine.parseDate(nil) == nil)
    }

    @Test("str.lower()/upper() inkl. Final-Sigma und Sonderfällen")
    func caseMapping() {
        for (s, lower, upper) in pythonCaseMapping {
            #expect(Array(Py.lower(s).unicodeScalars) == Array(lower.unicodeScalars), "lower(\(s))")
            #expect(Array(Py.upper(s).unicodeScalars) == Array(upper.unicodeScalars), "upper(\(s))")
        }
    }

    @Test("stage_matches mit Unicode-Ziffern und Großschreibung")
    func stageMatches() {
        for (a, b, expected) in pythonStageMatches {
            #expect(MatchingEngine.stageMatches(a, b) == expected, "\(a) ~ \(b)")
        }
    }

    @Test("str.strip() entfernt Python-Leerraum (auch U+001C…U+001F, NBSP)")
    func strip() {
        #expect(Py.strip("\u{1C} a b\u{A0}\u{3000}") == "a b")
        #expect(Py.strip("   ") == "")
        #expect(Py.strip("x") == "x")
    }

    @Test("Codepoint-Semantik bei startswith/in")
    func codepointSemantics() {
        // Swift-Strings vergleichen kanonisch äquivalent; Python vergleicht Codepoints.
        #expect(Py.startsWith("e\u{301}x", "e"))
        #expect(Py.contains("e\u{301}x", "e"))
        #expect(!Py.contains("\u{E9}", "e"))
        #expect(Py.replace("p.L858R p.", "p.", "") == "L858R ")
    }

    @Test("Kleene-Logik: t_and([]) = TRUE, t_or([]) = UNKNOWN")
    func kleeneEmpty() {
        #expect(Kleene.and([]) == .true)
        #expect(Kleene.or([]) == .unknown)
        #expect(Kleene.and([.true, .unknown]) == .unknown)
        #expect(Kleene.or([.false, .unknown]) == .unknown)
        #expect(Kleene.not(.unknown) == .unknown)
    }

    @Test("Haversine und Tagesdifferenzen")
    func geoAndDates() {
        let km = MatchingEngine.haversineKm(lat1: 50.9375, lon1: 6.9603, lat2: 52.52, lon2: 13.405)
        #expect(km == 477.2599213857775)  // CPython haversine_km, bitgenau
        let a = CalendarDate(year: 2026, month: 12, day: 4), b = CalendarDate(year: 1965, month: 6, day: 14)
        #expect(a.days(since: b) == 22_453)  // (date(2026,12,4) - date(1965,6,14)).days
        #expect(CalendarDate.fromOrdinal(a.ordinal) == a)
        #expect(CalendarDate(year: 1, month: 1, day: 1).ordinal == 1)
    }
}
