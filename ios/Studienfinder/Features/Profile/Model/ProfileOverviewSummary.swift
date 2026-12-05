//  ProfileOverviewSummary.swift
//  Studienfinder
//
//  Vollständigkeitsanzeige und Kurztexte je Profilabschnitt für die Profilübersicht.

import Foundation
import StudienfinderCore

/// Ausfüllstand eines Abschnitts (Anzeige immer als Symbol + Text).
enum ProfileSectionStatus: Hashable, Sendable {
    case complete
    case partial
    case open

    var title: String {
        switch self {
        case .complete: "Vollständig"
        case .partial: "Teilweise ausgefüllt"
        case .open: "Noch offen"
        }
    }

    var systemImage: String {
        switch self {
        case .complete: "checkmark.circle.fill"
        case .partial: "circle.lefthalf.filled"
        case .open: "circle.dashed"
        }
    }
}

struct ProfileSectionInfo: Hashable, Sendable {
    let status: ProfileSectionStatus
    let summary: String
}

/// Gruppen der Profilübersicht.
enum ProfileOverviewGroup: String, CaseIterable, Identifiable, Sendable {
    case person = "Person"
    case disease = "Erkrankung"
    case treatment = "Behandlung und Befunde"
    case further = "Weitere Angaben"
    case finish = "Abschluss"

    var id: String { rawValue }

    var sections: [ProfileSection] {
        switch self {
        case .person: [.basics, .home]
        case .disease: [.diagnosis, .biomarkers, .exclusions, .otherConditions]
        case .treatment: [.therapies, .labs, .performance]
        case .further: [.reproductive]
        case .finish: [.completeness]
        }
    }
}

struct ProfileOverviewSummary: Sendable {
    let profile: Profile
    let placeName: String?
    let now: Date

    init(profile: Profile, placeName: String?, now: Date = Date()) {
        self.profile = profile
        self.placeName = placeName
        self.now = now
    }

    /// Sichtbare Abschnitte (Fragen zu Schwangerschaft/Wechseljahren entfallen bei männlichem Geschlecht).
    func isVisible(_ section: ProfileSection) -> Bool {
        section == .reproductive ? profile.sex != "male" : true
    }

    var visibleSections: [ProfileSection] {
        ProfileOverviewGroup.allCases.flatMap(\.sections).filter(isVisible)
    }

    var completeCount: Int {
        visibleSections.filter { info(for: $0).status == .complete }.count
    }

    private var diseaseKind: ProfileDiseaseKind? {
        ProfileICD.primaryIndex(in: profile).map { ProfileDiseaseKind.detect(profile.conditions[$0]) }
    }

    private var isConfirmedComplete: Bool { ProfileCompletenessDraft.isConfirmed(profile) }
    private var conditionsConfirmed: Bool { profile.completeness?.conditions == true }
    private var therapiesConfirmed: Bool { profile.completeness?.therapies == true }

    func info(for section: ProfileSection) -> ProfileSectionInfo {
        switch section {
        case .basics: basics
        case .home: home
        case .diagnosis: diagnosis
        case .biomarkers: biomarkers
        case .exclusions: exclusions
        case .otherConditions: otherConditions
        case .therapies: therapies
        case .labs: labs
        case .performance: performance
        case .reproductive: reproductive
        case .completeness: completeness
        }
    }

    // MARK: Abschnitte

    private var basics: ProfileSectionInfo {
        var parts: [String] = []
        if let birthDate = profile.birthDate { parts.append("Geboren \(ProfileDates.display(birthDate))") }
        if let sex = profile.sex { parts.append(ProfileWording.sexTitle(sex)) }
        let status: ProfileSectionStatus = parts.count == 2 ? .complete : (parts.isEmpty ? .open : .partial)
        return ProfileSectionInfo(status: status, summary: parts.isEmpty ? "Geburtsdatum und Geschlecht fehlen" : parts.joined(separator: " · "))
    }

    private var home: ProfileSectionInfo {
        if let placeName {
            return ProfileSectionInfo(status: .complete, summary: placeName)
        }
        // A home outside the place list (e.g. an example profile whose city is not a trial site): distances are
        // still computed from its coordinates, so it counts as set.
        if let home = profile.home {
            let city = home.city?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            return ProfileSectionInfo(status: .complete, summary: city.isEmpty ? "Wohnort gesetzt" : city)
        }
        return ProfileSectionInfo(status: .open, summary: "Kein Ort gewählt – ohne Ort zeigt die App keine Entfernungen")
    }

    private var diagnosis: ProfileSectionInfo {
        guard let index = ProfileICD.primaryIndex(in: profile), let kind = diseaseKind else {
            return ProfileSectionInfo(status: .open, summary: "Noch keine Grunderkrankung angegeben")
        }
        let primary = profile.conditions[index]
        let summary = ProfileDiagnosisDraft.summary(of: profile) ?? "Grunderkrankung"
        let hasStage = primary.stages?.contains { $0.system == ProfileStages.system } ?? false
        let metastaticKnown = primary.diseaseStatus?["metastatic"] != nil || hasStage
        let checks: [Bool]
        switch kind {
        case .lungCancer, .breastCancer:
            checks = [primary.histology != nil, hasStage, metastaticKnown]
        case .als:
            checks = [primary.onsetDate != nil, ProfileScores.latest(ProfileDiagnosisDraft.alsfrsScale, in: profile) != nil]
        case .other:
            let tumorKind = ProfileICD.codes(of: primary).first.map(ProfileDiagnosisCatalog.tumorKind(forCode:)) ?? .nonCancer
            checks = tumorKind == .solidTumor ? [hasStage || metastaticKnown] : [true]
        }
        let status: ProfileSectionStatus = checks.allSatisfy { $0 } ? .complete : .partial
        return ProfileSectionInfo(status: status, summary: summary)
    }

    private var biomarkers: ProfileSectionInfo {
        let guided = ProfileBiomarkerCatalog.guidedMarkers(for: diseaseKind)
        let summary = ProfileBiomarkerDraft.summary(of: profile) ?? "Keine Befunde eingetragen"
        guard !guided.isEmpty else {
            return ProfileSectionInfo(status: profile.biomarkers.isEmpty ? .open : .complete, summary: summary)
        }
        let present = Set(profile.biomarkers.map { Terminology.normalizeMarker($0.marker) })
        let answered = guided.filter { present.contains(Terminology.normalizeMarker($0.marker)) }.count
        let status: ProfileSectionStatus = answered == guided.count ? .complete : (answered == 0 ? .open : .partial)
        return ProfileSectionInfo(status: status, summary: summary)
    }

    private var exclusions: ProfileSectionInfo {
        let progress = ProfileExclusionsDraft.progress(in: profile)
        let status: ProfileSectionStatus = progress.answered == progress.total ? .complete : (progress.answered == 0 ? .open : .partial)
        return ProfileSectionInfo(status: status, summary: "\(progress.answered) von \(progress.total) Fragen beantwortet")
    }

    private var otherConditions: ProfileSectionInfo {
        let count = ProfileConditionsDraft.count(in: profile)
        let summary = count == 0 ? "Keine eingetragen" : (count == 1 ? "1 Eintrag" : "\(count) Einträge")
        return ProfileSectionInfo(status: count > 0 || conditionsConfirmed ? .complete : .open, summary: summary)
    }

    private var therapies: ProfileSectionInfo {
        let count = profile.therapies.count
        let summary = count == 0 ? "Keine eingetragen" : (count == 1 ? "1 Behandlung" : "\(count) Behandlungen")
        return ProfileSectionInfo(status: count > 0 || therapiesConfirmed ? .complete : .open, summary: summary)
    }

    private var labs: ProfileSectionInfo {
        let counts = ProfileLabsDraft.counts(in: profile, now: now)
        guard counts.total > 0 else {
            return ProfileSectionInfo(status: .open, summary: "Keine Werte eingetragen")
        }
        let summary = counts.current == counts.total
            ? (counts.total == 1 ? "1 Wert" : "\(counts.total) Werte")
            : "\(counts.total) Werte, davon \(counts.current) aus den letzten 6 Monaten"
        let currentKeys = Set(profile.observations
            .filter { ProfileLabEntry(observation: $0).isCurrent(now: now) }
            .map(\.analyte))
        let required = requiredLabKeys
        let status: ProfileSectionStatus
        if required.isEmpty {
            status = currentKeys.isEmpty ? .partial : .complete
        } else {
            let found = required.filter(currentKeys.contains).count
            status = found == required.count ? .complete : (found == 0 ? .open : .partial)
        }
        return ProfileSectionInfo(status: status, summary: summary)
    }

    /// Werte, die Studien dieser Erkrankung fast immer abfragen.
    var requiredLabKeys: [String] {
        switch diseaseKind {
        case .lungCancer?, .breastCancer?:
            return ["hemoglobin", "platelets", "anc", "creatinine", "bilirubin_total", "ast", "alt"]
        case .als?:
            return ["vital_capacity_percent_predicted"]
        case .other?:
            let index = ProfileICD.primaryIndex(in: profile)
            let code = index.flatMap { ProfileICD.codes(of: profile.conditions[$0]).first }
            let kind = code.map(ProfileDiagnosisCatalog.tumorKind(forCode:)) ?? .nonCancer
            return kind == .nonCancer ? [] : ["hemoglobin", "platelets", "anc", "creatinine", "bilirubin_total", "ast", "alt"]
        case nil:
            return []
        }
    }

    private var performance: ProfileSectionInfo {
        guard let score = ProfileScores.latest(ProfilePerformanceDraft.scale, in: profile) else {
            return ProfileSectionInfo(status: .open, summary: "Keine Angabe")
        }
        return ProfileSectionInfo(status: .complete, summary: "ECOG \(Int(score.value.rounded()))")
    }

    private var reproductive: ProfileSectionInfo {
        let answers = [profile.reproductive.childbearingPotential, profile.reproductive.postmenopausal]
        let answered = answers.compactMap { $0 }.count
        let status: ProfileSectionStatus = answered == 2 ? .complete : (answered == 0 ? .open : .partial)
        return ProfileSectionInfo(status: status, summary: "\(answered) von 2 Fragen beantwortet")
    }

    private var completeness: ProfileSectionInfo {
        if isConfirmedComplete {
            return ProfileSectionInfo(status: .complete, summary: "Erkrankungen und Behandlungen als vollständig bestätigt")
        }
        if ProfileCompletenessDraft.isPartlyConfirmed(profile) {
            let which = profile.completeness?.conditions == true ? "Erkrankungen" : "Behandlungen"
            return ProfileSectionInfo(status: .partial, summary: "Teilweise bestätigt: \(which)")
        }
        return ProfileSectionInfo(status: .open, summary: "Noch nicht bestätigt")
    }
}
