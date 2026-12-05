//  ProfileFormatting.swift
//  Studienfinder
//
//  Datumsangaben im Profil (ISO-Strings, auch Teildaten wie „2018“ oder „2018-05“) und deutsche Zahlenformate.

import Foundation

/// Umwandlung zwischen den ISO-Datumsstrings des Profils und `Date` für Datumsauswahlen.
enum ProfileDates {
    private static var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        return calendar
    }

    /// „2026-11-24“ aus einem Datum (Kalendertag in der aktuellen Zeitzone).
    static func isoString(from date: Date) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return "\(padded(parts.year ?? 1970, 4))-\(padded(parts.month ?? 1, 2))-\(padded(parts.day ?? 1, 2))"
    }

    private static func padded(_ value: Int, _ width: Int) -> String {
        let text = String(value)
        return String(repeating: "0", count: max(0, width - text.count)) + text
    }

    /// Datum zu einem ISO-String. Teildaten wie in der Engine: „2018“ → 1. Juli, „2018-05“ → 15. Mai.
    static func date(from iso: String) -> Date? {
        let parts = iso.prefix(10).split(separator: "-").map { Int($0) }
        guard let first = parts.first, let year = first else { return nil }
        var components = DateComponents(year: year, month: 7, day: 1)
        if parts.count >= 2, let month = parts[1] {
            components.month = month
            components.day = 15
        }
        if parts.count >= 3, let day = parts[2] {
            components.day = day
        }
        return calendar.date(from: components)
    }

    /// Nur Jahr oder Jahr und Monat bekannt?
    static func isPartial(_ iso: String) -> Bool {
        iso.prefix(10).split(separator: "-").count < 3
    }

    /// Anzeige: „24.11.2026“, „05/2018“ oder „2018“.
    static func display(_ iso: String?) -> String {
        guard let iso, !iso.isEmpty else { return "–" }
        let parts = iso.prefix(10).split(separator: "-")
        switch parts.count {
        case 3: return "\(parts[2]).\(parts[1]).\(parts[0])"
        case 2: return "\(parts[1])/\(parts[0])"
        default: return String(parts.first ?? Substring(iso))
        }
    }

    static func today() -> String {
        isoString(from: Date())
    }

    /// Tage zwischen einem ISO-Datum und heute (nil bei unlesbarem Datum).
    static func daysSince(_ iso: String?, now: Date = Date()) -> Int? {
        guard let iso, let date = date(from: iso) else { return nil }
        return calendar.dateComponents([.day], from: calendar.startOfDay(for: date), to: calendar.startOfDay(for: now)).day
    }

    /// Erlaubter Bereich für Ereignisse in der Vergangenheit (Diagnose, Therapie, Laborwert).
    static var pastRange: ClosedRange<Date> {
        let start = calendar.date(from: DateComponents(year: 1920, month: 1, day: 1)) ?? .distantPast
        return start...Date()
    }

    /// Erlaubter Bereich für das Geburtsdatum.
    static var birthRange: ClosedRange<Date> {
        let start = calendar.date(from: DateComponents(year: 1900, month: 1, day: 1)) ?? .distantPast
        return start...Date()
    }

    /// Vorgabe beim ersten Antippen des Geburtsdatums.
    static var defaultBirthDate: Date {
        calendar.date(from: DateComponents(year: 1965, month: 1, day: 1)) ?? Date()
    }
}

/// Zahlen im deutschen Format („12,4“) und tolerantes Einlesen („12,4“ oder „12.4“).
enum ProfileNumbers {
    private static let germanLocale = Locale(identifier: "de_DE")

    static func display(_ value: Double) -> String {
        value.formatted(.number.grouping(.never).precision(.fractionLength(0...3)).locale(germanLocale))
    }

    static func parse(_ text: String) -> Double? {
        let cleaned = text
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: ",", with: ".")
        guard !cleaned.isEmpty, let value = Double(cleaned), value.isFinite else { return nil }
        return value
    }
}
