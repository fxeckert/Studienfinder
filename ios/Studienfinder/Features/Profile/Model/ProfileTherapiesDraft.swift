//  ProfileTherapiesDraft.swift
//  Studienfinder
//
//  Formularzustand der Therapien. Eine Zeile entspricht einem Profileintrag:
//  `{label, therapy_classes, substances (INN klein), atc_codes, start_date, end_date, line, setting, outcome}`.

import Foundation
import StudienfinderCore

struct ProfileTherapyLine: Identifiable, Equatable, Sendable {
    let id: UUID
    /// Eigene Bezeichnung; leer = aus Wirkstoffen bzw. Art erzeugt
    var customLabel: String
    var classes: [String]
    /// INN, klein geschrieben (auch Wirkstoffe außerhalb der kuratierten Liste)
    var substances: [String]
    /// ATC-Codes des Originaleintrags, die zu keinem Wirkstoff der kuratierten Liste gehören
    var extraATCCodes: [String]
    var startDate: String?
    var endDate: String?
    var isOngoing: Bool
    var setting: String?
    var line: Int?
    var outcome: String?
    let original: ProfileTherapy?

    /// Neue, leere Zeile.
    init() {
        id = UUID()
        customLabel = ""
        classes = []
        substances = []
        extraATCCodes = []
        isOngoing = false
        original = nil
    }

    init(therapy: ProfileTherapy, id: UUID = UUID()) {
        self.id = id
        classes = therapy.therapyClasses
        substances = therapy.substances.map { $0.lowercased() }
        let curatedATC = Set(substances.compactMap { ProfileTherapyCatalog.substance(inn: $0)?.atc })
        extraATCCodes = therapy.atcCodes.filter { !curatedATC.contains($0.uppercased()) }
        startDate = therapy.startDate
        endDate = therapy.endDate
        isOngoing = therapy.endDate == nil
        setting = therapy.setting
        line = therapy.line
        outcome = therapy.outcome
        original = therapy
        customLabel = ""
        if let label = therapy.label, label != generatedLabel {
            customLabel = label
        }
    }

    // MARK: Abgeleitet

    /// Bezeichnung aus Wirkstoffen („Letrozol + Ribociclib“) oder Art („Operation“).
    var generatedLabel: String {
        if !substances.isEmpty {
            return substances.map(ProfileTherapyCatalog.substanceName).joined(separator: " + ")
        }
        if !classes.isEmpty {
            return classes.map(ProfileTherapyCatalog.classTitle).joined(separator: " + ")
        }
        return "Behandlung"
    }

    var effectiveLabel: String {
        let trimmed = customLabel.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? generatedLabel : trimmed
    }

    var isEmpty: Bool { classes.isEmpty && substances.isEmpty && customLabel.trimmingCharacters(in: .whitespaces).isEmpty }

    /// Weder „läuft noch“ noch ein Enddatum. Das Profil kennt kein „beendet, Ende unbekannt“: `makeTherapy()` schreibt
    /// dann kein Enddatum, und die Engine wertet die Behandlung als laufend (`end_date` fehlt = laufend). Der
    /// Hinzufügen-Ablauf fragt in diesem Fall nach, statt still „laufend“ zu speichern (`TherapyAddFlow`).
    var hasUndecidedEnd: Bool { !isOngoing && endDate == nil }

    var atcCodes: [String] {
        var codes = substances.compactMap { ProfileTherapyCatalog.substance(inn: $0)?.atc }
        for code in extraATCCodes where !codes.contains(code) {
            codes.append(code)
        }
        return codes
    }

    // MARK: Änderungen

    func contains(_ substance: ProfileSubstance) -> Bool {
        substances.contains(substance.inn)
    }

    /// Wirkstoff an- oder abwählen; die Therapieklasse des Wirkstoffs wird dabei ergänzt.
    mutating func toggle(_ substance: ProfileSubstance) {
        if let index = substances.firstIndex(of: substance.inn) {
            substances.remove(at: index)
        } else {
            substances.append(substance.inn)
            if !classes.contains(substance.therapyClass) {
                classes.append(substance.therapyClass)
            }
        }
    }

    mutating func toggleClass(_ key: String) {
        if let index = classes.firstIndex(of: key) {
            classes.remove(at: index)
        } else {
            classes.append(key)
        }
    }

    mutating func setOngoing(_ ongoing: Bool) {
        isOngoing = ongoing
        if ongoing { endDate = nil }
    }

    mutating func setSetting(_ value: String?) {
        setting = value
        if value != "metastatic" { line = nil }
    }

    // MARK: Schreiben

    func makeTherapy() -> ProfileTherapy {
        if let original, ProfileTherapyLine(therapy: original, id: id) == self {
            return original
        }
        var therapy = original ?? ProfileTherapy()
        therapy.label = effectiveLabel
        therapy.therapyClasses = classes
        therapy.substances = substances
        therapy.atcCodes = atcCodes
        therapy.startDate = startDate
        therapy.endDate = isOngoing ? nil : endDate
        therapy.setting = setting
        therapy.line = setting == "metastatic" ? line : nil
        therapy.outcome = outcome
        return therapy
    }

    /// Kurztext für Listen: „03/2025 – 09/2026“, „seit 03/2025“; laufend ohne Beginn „läuft noch, Beginn unbekannt“
    /// (sichtbar, dass die App die Behandlung als laufend zählt).
    var periodText: String {
        if isOngoing {
            return startDate.map { "seit \(ProfileDates.display($0))" } ?? "läuft noch, Beginn unbekannt"
        }
        let start = startDate.map(ProfileDates.display) ?? "Beginn unbekannt"
        return "\(start) – \(endDate.map(ProfileDates.display) ?? "Ende unbekannt")"
    }
}

struct ProfileTherapiesDraft: ProfileDraft {
    var lines: [ProfileTherapyLine]

    init(profile: Profile) {
        lines = profile.therapies.map { ProfileTherapyLine(therapy: $0) }
    }

    mutating func remove(id: UUID) {
        lines.removeAll { $0.id == id }
    }

    /// Zeilen in zeitlicher Reihenfolge (ohne Datum zuletzt).
    var chronological: [ProfileTherapyLine] {
        lines.enumerated().sorted { lhs, rhs in
            switch (lhs.element.startDate, rhs.element.startDate) {
            case let (l?, r?) where l != r: return l < r
            case (nil, _?): return false
            case (_?, nil): return true
            default: return lhs.offset < rhs.offset
            }
        }.map(\.element)
    }

    func apply(to profile: inout Profile) {
        let updated = lines.filter { !$0.isEmpty }.map { $0.makeTherapy() }
        if updated != profile.therapies {
            profile.therapies = updated
        }
    }
}
