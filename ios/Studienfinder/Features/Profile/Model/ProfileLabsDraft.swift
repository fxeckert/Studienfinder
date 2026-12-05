//  ProfileLabsDraft.swift
//  Studienfinder
//
//  Formularzustand der Labor- und Messwerte. Eine Zeile entspricht einem Profileintrag
//  `{analyte, value, unit, date, ref_low, ref_high}`; ältere Werte bleiben als Verlauf erhalten.

import Foundation
import StudienfinderCore

struct ProfileLabEntry: Identifiable, Equatable, Sendable {
    let id: UUID
    let analyte: String
    var value: Double?
    var unit: String?
    var date: String?
    var refLow: Double?
    var refHigh: Double?
    let original: ProfileObservation?

    /// Neuer Wert mit Standardeinheit und heutigem Datum.
    init(analyte: ProfileAnalyte) {
        id = UUID()
        self.analyte = analyte.key
        unit = analyte.defaultUnit
        date = ProfileDates.today()
        original = nil
    }

    init(observation: ProfileObservation, id: UUID = UUID()) {
        self.id = id
        analyte = observation.analyte
        value = observation.value
        unit = observation.unit
        date = observation.date
        refLow = observation.refLow
        refHigh = observation.refHigh
        original = observation
    }

    var name: String { ProfileLabCatalog.name(analyte) }
    var catalogEntry: ProfileAnalyte? { ProfileLabCatalog.analyte(analyte) }

    /// Einheiten zur Auswahl (inklusive einer vorhandenen, die nicht in der Liste steht).
    var unitOptions: [ProfileLabUnit] {
        var units = catalogEntry?.units ?? []
        if let unit, !units.contains(where: { $0.code == unit }) {
            units.append(ProfileLabUnit(code: unit, title: ProfileLabCatalog.unitTitle(unit)))
        }
        return units
    }

    /// „12,4 g/dl“
    var valueText: String {
        guard let value else { return "Kein Wert" }
        return "\(ProfileNumbers.display(value)) \(ProfileLabCatalog.unitTitle(unit))".trimmingCharacters(in: .whitespaces)
    }

    /// Wird der Wert noch ausgewertet? (Die Engine nutzt nur Werte der letzten 6 Monate.)
    func isCurrent(now: Date = Date()) -> Bool {
        guard let days = ProfileDates.daysSince(date, now: now) else { return true }
        return days <= ProfileLabCatalog.maxAgeDays
    }

    func makeObservation() -> ProfileObservation? {
        guard let value else { return nil }
        if let original, ProfileLabEntry(observation: original, id: id) == self {
            return original
        }
        var observation = original ?? ProfileObservation(analyte: analyte, value: value)
        observation.value = value
        observation.unit = unit
        observation.date = date
        observation.refLow = refLow
        observation.refHigh = refHigh
        return observation
    }
}

struct ProfileLabsDraft: ProfileDraft {
    var entries: [ProfileLabEntry]

    init(profile: Profile) {
        entries = profile.observations.map { ProfileLabEntry(observation: $0) }
    }

    mutating func remove(id: UUID) {
        entries.removeAll { $0.id == id }
    }

    /// Nach Name, innerhalb eines Analyten neueste zuerst.
    var sorted: [ProfileLabEntry] {
        entries.sorted { lhs, rhs in
            if lhs.analyte != rhs.analyte {
                return lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
            }
            return (lhs.date ?? "") > (rhs.date ?? "")
        }
    }

    func apply(to profile: inout Profile) {
        let updated = entries.compactMap { $0.makeObservation() }
        if updated != profile.observations {
            profile.observations = updated
        }
    }

    /// (aktuelle Werte, alle Werte) für die Übersicht.
    static func counts(in profile: Profile, now: Date = Date()) -> (current: Int, total: Int) {
        let entries = profile.observations.map { ProfileLabEntry(observation: $0) }
        return (entries.filter { $0.isCurrent(now: now) }.count, entries.count)
    }
}
