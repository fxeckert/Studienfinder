//  ProfileConditionsDraft.swift
//  Studienfinder
//
//  Formularzustand „Weitere Erkrankungen“: alle Diagnosen außer der Grunderkrankung, den Metastasen und den
//  Einträgen der Ja/Nein-Fragen (Pflichtfragen, ALS-Hilfsmittel), die eigene Formulare haben.

import Foundation
import StudienfinderCore

/// Eintrag der Liste „Weitere Erkrankungen“.
struct ProfileOtherCondition: Identifiable, Equatable, Sendable {
    enum Status: String, CaseIterable, Identifiable, Hashable, Sendable {
        case active
        case past
        case refuted

        var id: String { rawValue }

        var title: String {
            switch self {
            case .active: "Besteht derzeit"
            case .past: "Früher, heute nicht mehr"
            case .refuted: "Habe ich nicht"
            }
        }

        var detail: String? {
            switch self {
            case .active: nil
            case .past: "Zum Beispiel eine ausgeheilte Erkrankung"
            case .refuted: "Sie verneinen ausdrücklich, dass diese Erkrankung vorliegt"
            }
        }

        var systemImage: String {
            switch self {
            case .active: "circle.fill"
            case .past: "clock.arrow.circlepath"
            case .refuted: "xmark.circle"
            }
        }
    }

    let id: UUID
    var label: String
    /// ICD-10-GM-Code (aus der Diagnosenliste oder dem vorhandenen Eintrag)
    let code: String?
    var status: Status
    var onsetDate: String?
    var abatementDate: String?
    let original: ProfileCondition?

    init(entry: ProfileDiagnosisEntry) {
        id = UUID()
        label = entry.name
        code = entry.code
        status = .active
        original = nil
    }

    init(condition: ProfileCondition) {
        id = UUID()
        label = condition.label
            ?? ProfileICD.codes(of: condition).first.flatMap(ProfileDiagnosisCatalog.entry(forCode:))?.name
            ?? ProfileICD.codes(of: condition).first
            ?? "Erkrankung"
        code = ProfileICD.codes(of: condition).first
        status = Self.status(of: condition)
        onsetDate = condition.onsetDate
        abatementDate = condition.abatementDate
        original = condition
    }

    static func status(of condition: ProfileCondition) -> Status {
        if ProfileICD.isRefuted(condition) { return .refuted }
        if let status = condition.clinicalStatus, ["resolved", "remission", "inactive"].contains(status) { return .past }
        return .active
    }

    func makeCondition() -> ProfileCondition {
        if let original, ProfileOtherCondition(condition: original).hasSameContent(as: self) {
            return original
        }
        var condition = original ?? ProfileCondition(label: label, codes: code.map { [ProfileICD.code($0)] } ?? [])
        condition.label = label
        switch status {
        case .active:
            condition.clinicalStatus = "active"
            condition.verification = "confirmed"
            condition.abatementDate = nil
        case .past:
            condition.clinicalStatus = original.map(Self.status(of:)) == .past ? original?.clinicalStatus : "resolved"
            condition.verification = "confirmed"
            condition.abatementDate = abatementDate
        case .refuted:
            condition.clinicalStatus = nil
            condition.verification = "refuted"
            condition.abatementDate = nil
        }
        condition.onsetDate = status == .refuted ? nil : onsetDate
        return condition
    }

    private func hasSameContent(as other: ProfileOtherCondition) -> Bool {
        label == other.label && status == other.status && onsetDate == other.onsetDate && abatementDate == other.abatementDate
    }
}

struct ProfileConditionsDraft: ProfileDraft {
    var rows: [ProfileOtherCondition]

    init(profile: Profile) {
        rows = profile.conditions.filter(Self.isOtherCondition).map(ProfileOtherCondition.init(condition:))
    }

    /// Gehört die Diagnose in „Weitere Erkrankungen“ (und nicht in ein anderes Formular)?
    static func isOtherCondition(_ condition: ProfileCondition) -> Bool {
        !ProfileICD.isPrimary(condition)
            && !ProfileICD.isSecondaryNeoplasm(condition)
            && !ProfileCodedQuestion.all.contains { $0.matches(condition) }
    }

    /// Codes, die schon in der Liste stehen (für die Auswahl neuer Einträge).
    var usedCodes: Set<String> {
        Set(rows.compactMap { $0.code.map(ProfileICD.normalized) })
    }

    mutating func add(_ entry: ProfileDiagnosisEntry) {
        guard !usedCodes.contains(ProfileICD.normalized(entry.code)) else { return }
        rows.append(ProfileOtherCondition(entry: entry))
    }

    mutating func remove(id: UUID) {
        rows.removeAll { $0.id == id }
    }

    func apply(to profile: inout Profile) {
        var items: [(original: ProfileCondition?, value: ProfileCondition)] = profile.conditions
            .filter { !Self.isOtherCondition($0) }
            .map { ($0, $0) }
        items += rows.map { ($0.original, $0.makeCondition()) }
        let updated = ProfileOrdering.arrange(items, originalOrder: profile.conditions)
        if updated != profile.conditions {
            profile.conditions = updated
        }
    }

    static func count(in profile: Profile) -> Int {
        profile.conditions.filter(isOtherCondition).count
    }
}
