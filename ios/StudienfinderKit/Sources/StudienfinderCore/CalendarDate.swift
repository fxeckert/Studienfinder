#if canImport(FoundationEssentials)
import FoundationEssentials
#else
import Foundation
#endif

/// Kalenderdatum ohne Uhrzeit und Zeitzone (proleptischer Gregorianischer Kalender, wie Pythons `datetime.date`).
public struct CalendarDate: Codable, Sendable, Hashable, Comparable, CustomStringConvertible {
    public let year: Int
    public let month: Int
    public let day: Int

    public init(year: Int, month: Int, day: Int) {
        self.year = year
        self.month = month
        self.day = day
    }

    /// Streng `YYYY-MM-DD` (gültiges Datum, Jahr 1–9999).
    public init?(iso: String) {
        let b = Array(iso.utf8)
        guard b.count == 10, b[4] == 0x2D, b[7] == 0x2D,
              let y = CalendarDate.digits(b, 0, 4), let m = CalendarDate.digits(b, 5, 2), let d = CalendarDate.digits(b, 8, 2),
              CalendarDate.isValid(y, m, d)
        else { return nil }
        self.init(year: y, month: m, day: d)
    }

    /// `YYYY-MM-DD` (Jahr vierstellig mit führenden Nullen, wie `date.isoformat()`).
    public var iso: String {
        let y = String(year), m = String(month), d = String(day)
        return String(repeating: "0", count: max(0, 4 - y.count)) + y + "-"
            + (m.count < 2 ? "0" + m : m) + "-" + (d.count < 2 ? "0" + d : d)
    }

    public var description: String { iso }

    /// Heutiges Datum in der angegebenen Zeitzone.
    public static func today(in timeZone: TimeZone = .current) -> CalendarDate {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        let c = cal.dateComponents([.year, .month, .day], from: Date())
        return CalendarDate(year: c.year ?? 1970, month: c.month ?? 1, day: c.day ?? 1)
    }

    public static func < (a: CalendarDate, b: CalendarDate) -> Bool {
        (a.year, a.month, a.day) < (b.year, b.month, b.day)
    }

    /// Ist das Datum gültig (Jahr 1–9999)?
    public var isValid: Bool { CalendarDate.isValid(year, month, day) }

    /// Tage seit dem 1. Januar des Jahres 1 (= 1), wie `date.toordinal()`.
    public var ordinal: Int {
        CalendarDate.daysBeforeYear(year) + CalendarDate.daysBeforeMonth(year, month) + day
    }

    /// `(self - other).days`
    public func days(since other: CalendarDate) -> Int { ordinal - other.ordinal }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.singleValueContainer()
        let s = try c.decode(String.self)
        guard let d = CalendarDate(iso: s) else {
            throw DecodingError.dataCorruptedError(in: c, debugDescription: "kein Datum im Format YYYY-MM-DD: \(s)")
        }
        self = d
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.singleValueContainer()
        try c.encode(iso)
    }

    // MARK: - Kalenderarithmetik (wie CPython _datetimemodule.c)

    static func isLeap(_ y: Int) -> Bool { y % 4 == 0 && (y % 100 != 0 || y % 400 == 0) }

    private static let daysInMonthTable = [0, 31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
    private static let daysBeforeMonthTable = [0, 0, 31, 59, 90, 120, 151, 181, 212, 243, 273, 304, 334]

    static func daysInMonth(_ y: Int, _ m: Int) -> Int {
        m == 2 && isLeap(y) ? 29 : daysInMonthTable[m]
    }

    static func daysBeforeYear(_ y: Int) -> Int {
        let y1 = y - 1
        return y1 * 365 + y1 / 4 - y1 / 100 + y1 / 400
    }

    static func daysBeforeMonth(_ y: Int, _ m: Int) -> Int {
        guard (1...12).contains(m) else { return 0 }
        return daysBeforeMonthTable[m] + (m > 2 && isLeap(y) ? 1 : 0)
    }

    static func isValid(_ y: Int, _ m: Int, _ d: Int) -> Bool {
        (1...9999).contains(y) && (1...12).contains(m) && d >= 1 && d <= daysInMonth(y, m)
    }

    /// Ordinal → Datum (CPython `ord_to_ymd`).
    static func fromOrdinal(_ ordinalIn: Int) -> CalendarDate {
        var n = ordinalIn - 1
        let n400 = n / 146_097
        n %= 146_097
        var year = n400 * 400 + 1
        let n100 = n / 36_524
        n %= 36_524
        let n4 = n / 1_461
        n %= 1_461
        let n1 = n / 365
        n %= 365
        year += n100 * 100 + n4 * 4 + n1
        if n1 == 4 || n100 == 4 {
            return CalendarDate(year: year - 1, month: 12, day: 31)
        }
        let leap = n1 == 3 && (n4 != 24 || n100 == 3)
        var month = (n + 50) >> 5
        var preceding = daysBeforeMonthTable[month] + (month > 2 && leap ? 1 : 0)
        if preceding > n {
            month -= 1
            preceding -= (month == 2 && leap) ? 29 : daysInMonthTable[month]
        }
        n -= preceding
        return CalendarDate(year: year, month: month, day: n + 1)
    }

    private static func digits(_ b: [UInt8], _ start: Int, _ count: Int) -> Int? {
        guard start + count <= b.count else { return nil }
        var v = 0
        for i in start..<(start + count) {
            let c = b[i]
            guard c >= 0x30 && c <= 0x39 else { return nil }
            v = v * 10 + Int(c - 0x30)
        }
        return v
    }

    /// Pythons `date.fromisoformat` (3.12+): `YYYY-MM-DD`, `YYYYMMDD`, `YYYY-Www[-D]`, `YYYYWww[D]`.
    /// Bewusst inklusive der CPython-Eigenheit, dass bei Länge 10 ohne Trenner überzählige Zeichen ignoriert werden.
    static func pythonFromISOFormat(_ s: String) -> CalendarDate? {
        let b = Array(s.utf8)
        let len = b.count
        guard len == 7 || len == 8 || len == 10 else { return nil }
        func at(_ i: Int) -> UInt8 { i < len ? b[i] : 0 }
        guard let year = digits(b, 0, 4) else { return nil }
        var p = 4
        let sep = at(p) == 0x2D
        if sep { p += 1 }
        if at(p) == 0x57 {  // "W": ISO-Kalenderwoche
            p += 1
            guard let week = digits(b, p, 2) else { return nil }
            p += 2
            var isoDay = 1
            if p < len {
                if sep {
                    guard at(p) == 0x2D else { return nil }
                    p += 1
                }
                guard let d = digits(b, p, 1) else { return nil }
                isoDay = d
            }
            return isoToYMD(year, week, isoDay)
        }
        guard let month = digits(b, p, 2) else { return nil }
        p += 2
        if sep {
            guard at(p) == 0x2D else { return nil }
            p += 1
        }
        guard let day = digits(b, p, 2), isValid(year, month, day) else { return nil }
        return CalendarDate(year: year, month: month, day: day)
    }

    private static func isoToYMD(_ isoYear: Int, _ week: Int, _ isoDay: Int) -> CalendarDate? {
        guard (1...9999).contains(isoYear) else { return nil }
        if week <= 0 || week >= 53 {
            var outOfRange = true
            if week == 53 {
                let firstWeekday = (CalendarDate(year: isoYear, month: 1, day: 1).ordinal + 6) % 7
                if firstWeekday == 3 || (firstWeekday == 2 && isLeap(isoYear)) { outOfRange = false }
            }
            if outOfRange { return nil }
        }
        guard isoDay >= 1 && isoDay <= 7 else { return nil }
        let firstDay = CalendarDate(year: isoYear, month: 1, day: 1).ordinal
        let firstWeekday = (firstDay + 6) % 7
        var week1Monday = firstDay - firstWeekday
        if firstWeekday > 3 { week1Monday += 7 }
        let d = fromOrdinal(week1Monday + (week - 1) * 7 + isoDay - 1)
        return d.isValid ? d : nil
    }
}
