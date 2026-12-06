//  ProfileDiagnosisDraft.swift
//  Studienfinder
//
//  Formularzustand der Grunderkrankung: geführte Formulare Lungenkrebs, Brustkrebs, ALS und der allgemeine Pfad.
//
//  Abbildung ins Profil (Format wie backend/fixtures/patients/*.json):
//  • Grunderkrankung: `primary: true`, ICD-10-GM-Code (Lunge C34.9, Brust C50.9, ALS G12.2 + ORPHA 803,
//    sonst Code aus der Diagnosenliste), `clinical_status: "active"`, `verification: "confirmed"`,
//    `histology`, `stages: [{system: "UICC_AJCC", value: "IVA"}]`, `disease_status: {metastatic: true, …}`.
//  • Metastasen-Orte: eigene bestätigte Diagnosen (C79.5 Knochen, C78.7 Leber, …), nur bei „Fernmetastasen: Ja“.
//  • Hirnmetastasen, PEG, Tracheostoma, Beatmung: `ProfileCodedQuestion` (Nein = `verification: "refuted"`).
//  • ALSFRS-R: Skalenwert `{scale: "ALSFRS_R", value, date}`.
//  • Riluzol/Edaravon (ALS): nur Ergänzen einer laufenden Therapie `{label, therapy_classes: ["specific_substance"],
//    substances, atc_codes}`; Bearbeiten und Entfernen geschieht unter „Therapien“.

import Foundation
import StudienfinderCore

struct ProfileDiagnosisDraft: ProfileDraft {
    static let alsfrsScale = "ALSFRS_R"
    /// Medikamente, die das ALS-Formular direkt als Therapie ergänzen kann (INN)
    static let alsMedications = ["riluzole", "edaravone"]

    /// Gewähltes Formular; nil = noch keine Grunderkrankung
    var kind: ProfileDiseaseKind?
    /// Allgemeiner Pfad: ICD-10-GM-Code und Name der gewählten Erkrankung
    var otherCode: String?
    var otherName: String?
    var lungType: ProfileLungCancerType
    var histology: String?
    /// UICC/AJCC-Stadium, z. B. "IVA"
    var stage: String?
    var onsetDate: String?
    /// Antworten zum Krankheitsverlauf (`disease_status`); fehlender Schlüssel = „Weiß nicht“
    private(set) var status: [String: ProfileAnswer]
    /// Codes der gewählten Metastasen-Orte
    var metastasisSites: Set<String>
    var brainMetastases: ProfileAnswer
    var alsfrs: Int?
    var alsfrsDate: String?
    var gastrostomy: ProfileAnswer
    var tracheostomy: ProfileAnswer
    var ventilation: ProfileAnswer
    /// PEG, Tracheostoma oder Beatmung standen beim Öffnen im Profil. Sie bleiben bei einem Erkrankungswechsel
    /// erhalten (auch andere Studien prüfen sie) und erscheinen dann auch außerhalb von ALS.
    let hadStoredALSAids: Bool
    /// ALS-Medikamente, die schon unter „Therapien“ stehen
    let alsMedicationsPresent: Set<String>
    /// ALS-Medikamente, die beim Speichern als laufende Therapie ergänzt werden
    var alsMedicationsToAdd: Set<String> = []
    /// „Fernmetastasen: Ja“ wurde beim Öffnen aus gespeicherten Metastasen-Orten abgeleitet und steht noch nicht im
    /// Profil (ältere Stände ohne Antwort). Erst „Speichern“ übernimmt es; bis dahin gilt für die Suche „Weiß nicht“.
    private(set) var metastaticDerivedFromSites = false

    init(profile: Profile) {
        let primary = ProfileICD.primaryIndex(in: profile).map { profile.conditions[$0] }
        let kind = primary.map(ProfileDiseaseKind.detect)
        self.kind = kind
        if kind == .other, let primary {
            otherCode = ProfileICD.codes(of: primary).first
            otherName = otherCode.flatMap(ProfileDiagnosisCatalog.entry(forCode:))?.name ?? primary.label
        }
        histology = primary?.histology
        lungType = kind == .lungCancer ? ProfileLungCancerType.from(histology: primary?.histology) : .unknown
        stage = primary?.stages?.first { $0.system == ProfileStages.system }?.value
        onsetDate = primary?.onsetDate
        var status: [String: ProfileAnswer] = [:]
        for (key, value) in primary?.diseaseStatus ?? [:] where ProfileStatusQuestion.managedKeys.contains(key) {
            status[key] = ProfileAnswer(value)
        }
        self.status = status
        metastasisSites = Set(ProfileMetastasisSite.all.filter { site in
            profile.conditions.contains { site.matches($0) && !ProfileICD.isRefuted($0) }
        }.map(\.code))
        brainMetastases = ProfileCodedQuestion.brainMetastases.answer(in: profile)
        let alsfrsScore = ProfileScores.latest(Self.alsfrsScale, in: profile)
        alsfrs = alsfrsScore.map { Int($0.value.rounded()) }
        alsfrsDate = alsfrsScore?.date
        gastrostomy = ProfileCodedQuestion.gastrostomy.answer(in: profile)
        tracheostomy = ProfileCodedQuestion.tracheostomy.answer(in: profile)
        ventilation = ProfileCodedQuestion.ventilation.answer(in: profile)
        hadStoredALSAids = [gastrostomy, tracheostomy, ventilation].contains { $0 != .unknown }
        alsMedicationsPresent = Set(Self.alsMedications.filter { Self.hasTherapy(with: $0, in: profile) })
        // Ein bestätigter Metastasen-Ort bedeutet Fernmetastasen. Ältere Stände konnten Orte mit „Weiß nicht“
        // speichern; ohne diese Ableitung wären die Orte ausgeblendet und gingen beim nächsten Speichern verloren.
        // Die Ableitung wird nicht still gespeichert: Das Formular weist darauf hin, „Speichern“ übernimmt sie
        // (`hasUnsavedAdjustments`).
        if usesMetastases, !metastasisSites.isEmpty, self.status[ProfileStatusQuestion.metastatic.key] == nil {
            self.status[ProfileStatusQuestion.metastatic.key] = .yes
            metastaticDerivedFromSites = true
        }
    }

    private static func hasTherapy(with inn: String, in profile: Profile) -> Bool {
        profile.therapies.contains { therapy in therapy.substances.contains { $0.lowercased() == inn } }
    }

    // MARK: Abgeleitete Eigenschaften

    /// Hilfsmittel (PEG, Tracheostoma, Beatmung) anzeigen und speichern: bei ALS immer, sonst nur gespeicherte.
    var showsALSAids: Bool { kind == .als || hadStoredALSAids }

    /// Krebs (solide), Blut/Lymphsystem oder keine Krebserkrankung – bestimmt die angezeigten Fragen.
    var tumorKind: ProfileTumorKind {
        switch kind {
        case .lungCancer?, .breastCancer?: .solidTumor
        case .als?, nil: .nonCancer
        case .other?: otherCode.map(ProfileDiagnosisCatalog.tumorKind(forCode:)) ?? .nonCancer
        }
    }

    var usesHistology: Bool { tumorKind == .solidTumor }
    var usesStage: Bool { tumorKind == .solidTumor }
    var usesMetastases: Bool { tumorKind == .solidTumor }
    var statusQuestions: [ProfileStatusQuestion] { ProfileStatusQuestion.questions(for: tumorKind) }

    /// Metastasen-Orte gibt es nur bei „Fernmetastasen: Ja“; bei „Nein“ und „Weiß nicht“ sind sie ausgeblendet.
    var asksMetastasisSites: Bool {
        usesMetastases && answer(for: ProfileStatusQuestion.metastatic.key) == .yes
    }

    /// Gewählte Orte, die beim Speichern verworfen werden, weil Fernmetastasen nicht mit „Ja“ beantwortet sind.
    /// Bis zum Speichern bleibt die Auswahl im Entwurf: Zurück auf „Ja“ zeigt sie wieder.
    var metastasisSitesDiscardedOnSave: [ProfileMetastasisSite] {
        guard usesMetastases, !asksMetastasisSites else { return [] }
        return ProfileMetastasisSite.all.filter(isSiteSelected)
    }

    /// Zeigt das Formular „Ja“ bei Fernmetastasen nur wegen der Ableitung aus gespeicherten Orten?
    var showsDerivedMetastaticAnswer: Bool {
        metastaticDerivedFromSites && asksMetastasisSites
    }

    /// Speichern ändert das Profil auch ohne Bearbeitung: Es übernimmt das abgeleitete „Ja“ oder entfernt Orte, die
    /// einem gespeicherten „Nein“/„Weiß nicht“ widersprechen (z. B. aus einem Import).
    var hasUnsavedAdjustments: Bool {
        showsDerivedMetastaticAnswer || !metastasisSitesDiscardedOnSave.isEmpty
    }

    /// Stadien zur Auswahl (inklusive eines vorhandenen Werts, der nicht in der Liste steht).
    var stageOptions: [String] {
        guard let kind else { return [] }
        var options = ProfileStages.options(for: kind)
        if let stage, !options.contains(stage) { options.append(stage) }
        return options
    }

    /// Gewebearten zur Auswahl.
    var histologyOptions: [String] {
        var options: [String]
        switch kind {
        case .lungCancer?:
            options = lungType == .otherTumor ? ProfileHistology.lungOther : ProfileHistology.lungNonSmallCell
        case .breastCancer?:
            options = ProfileHistology.breast
        default:
            options = ProfileHistology.all
        }
        if let histology, !options.contains(histology) { options.append(histology) }
        return options
    }

    /// Fehlt für das Speichern noch etwas Wesentliches? (Allgemeiner Pfad ohne gewählte Erkrankung)
    var needsDiagnosisSelection: Bool { kind == .other && otherCode == nil }

    // MARK: Änderungen aus dem Formular

    func answer(for key: String) -> ProfileAnswer {
        status[key] ?? .unknown
    }

    mutating func setAnswer(_ answer: ProfileAnswer, for key: String) {
        status[key] = answer == .unknown ? nil : answer
    }

    /// Vor dem Wechsel der Grunderkrankung (Bauplan 5.4 `disease.primary`): Status-Antworten, Beginn, Metastasen-Orte
    /// und die Angabe zu Hirnmetastasen gehören zur bisherigen Erkrankung und gehen nicht auf die neue über.
    /// (`setKind` setzt nur Gewebeart, Stadium, Lungenkrebs-Typ und den Code zurück.) Die Einträge C77–C79 entfernt
    /// `apply` nur bei einem soliden Tumor als Ziel; sonst entfernt sie der Aufrufer ausdrücklich.
    mutating func resetForDiseaseChange() {
        status = [:]
        onsetDate = nil
        metastasisSites = []
        brainMetastases = .unknown
        metastaticDerivedFromSites = false
    }

    mutating func setKind(_ newKind: ProfileDiseaseKind) {
        guard newKind != kind else { return }
        kind = newKind
        histology = nil
        stage = nil
        lungType = .unknown
        if newKind != .other {
            otherCode = nil
            otherName = nil
        }
    }

    /// Typ des Lungenkrebses; setzt eine passende Gewebeart vor.
    mutating func setLungType(_ type: ProfileLungCancerType) {
        lungType = type
        switch type {
        case .smallCell:
            histology = "small_cell_carcinoma"
        case .nonSmallCell:
            if !(histology.map(ProfileHistology.lungNonSmallCell.contains) ?? false) {
                histology = "non_small_cell_carcinoma_nos"
            }
        case .otherTumor:
            if !(histology.map(ProfileHistology.lungOther.contains) ?? false) { histology = nil }
        case .unknown:
            histology = nil
        }
    }

    /// Auswahl aus der Diagnosenliste. Lungenkrebs, Brustkrebs und ALS wechseln ins geführte Formular.
    mutating func selectEntry(_ entry: ProfileDiagnosisEntry) {
        if let guided = entry.guidedKind {
            setKind(guided)
            return
        }
        if otherCode != entry.code {
            histology = nil
            stage = nil
        }
        kind = .other
        otherCode = entry.code
        otherName = entry.name
    }

    mutating func setALSFRS(_ value: Int?) {
        alsfrs = value
        if value != nil, alsfrsDate == nil { alsfrsDate = ProfileDates.today() }
    }

    func isSiteSelected(_ site: ProfileMetastasisSite) -> Bool {
        metastasisSites.contains(site.code)
    }

    mutating func setSite(_ site: ProfileMetastasisSite, selected: Bool) {
        if selected { metastasisSites.insert(site.code) } else { metastasisSites.remove(site.code) }
    }

    // MARK: Schreiben

    func apply(to profile: inout Profile) {
        guard let kind, !needsDiagnosisSelection else { return }
        applyPrimary(kind: kind, to: &profile)
        if usesMetastases {
            applyMetastasisSites(to: &profile)
            ProfileCodedQuestion.brainMetastases.apply(brainMetastases, to: &profile)
        }
        if showsALSAids {
            ProfileCodedQuestion.gastrostomy.apply(gastrostomy, to: &profile)
            ProfileCodedQuestion.tracheostomy.apply(tracheostomy, to: &profile)
            ProfileCodedQuestion.ventilation.apply(ventilation, to: &profile)
        }
        if kind == .als {
            ProfileScores.replace(Self.alsfrsScale, value: alsfrs.map(Double.init), date: alsfrsDate, in: &profile)
            for inn in Self.alsMedications where alsMedicationsToAdd.contains(inn) && !Self.hasTherapy(with: inn, in: profile) {
                guard let substance = ProfileTherapyCatalog.substance(inn: inn) else { continue }
                var line = ProfileTherapyLine()
                line.toggle(substance)
                line.setOngoing(true)
                profile.therapies.append(line.makeTherapy())
            }
        }
    }

    private func applyPrimary(kind: ProfileDiseaseKind, to profile: inout Profile) {
        let index = ProfileICD.primaryIndex(in: profile)
        let existing = index.map { profile.conditions[$0] }
        var primary: ProfileCondition
        let isNew: Bool
        if let existing, isSameDisease(existing, kind: kind) {
            primary = existing
            isNew = false
        } else {
            let codes = kind == .other ? otherCode.map { [ProfileICD.code($0)] } ?? [] : kind.defaultCodes
            primary = ProfileCondition(primary: true, codes: codes, clinicalStatus: "active", verification: "confirmed")
            isNew = true
        }
        let previousHistology = primary.histology
        let unchanged = primary

        primary.onsetDate = onsetDate
        if usesHistology { primary.histology = histology }
        if usesStage { primary.stages = updatedStages(primary.stages) }
        primary.diseaseStatus = updatedDiseaseStatus(primary.diseaseStatus)
        // Vorgaben (Status, Bestätigung, Bezeichnung) nur bei einer neuen, geänderten oder widerlegten
        // Grunderkrankung: Ein unveränderter Entwurf ändert das Profil nicht (Bauplan R17).
        let needsDefaults = isNew || primary != unchanged || primary.primary != true || primary.verification == "refuted"
        if needsDefaults {
            primary.primary = true
            if primary.clinicalStatus == nil { primary.clinicalStatus = "active" }
            if primary.verification == nil || primary.verification == "refuted" { primary.verification = "confirmed" }
            if isNew || primary.label == nil || previousHistology != primary.histology {
                primary.label = generatedLabel(kind: kind)
            }
        }

        if let index {
            profile.conditions[index] = primary
        } else {
            profile.conditions.insert(primary, at: 0)
        }
    }

    private func isSameDisease(_ condition: ProfileCondition, kind: ProfileDiseaseKind) -> Bool {
        guard ProfileDiseaseKind.detect(condition) == kind else { return false }
        if kind == .other {
            return ProfileICD.codes(of: condition).first.map(ProfileICD.normalized) == otherCode.map(ProfileICD.normalized)
        }
        return true
    }

    private func updatedStages(_ stages: [ProfileStage]?) -> [ProfileStage]? {
        var result = stages ?? []
        let current = result.first { $0.system == ProfileStages.system }?.value
        guard current != stage else { return stages }
        result.removeAll { $0.system == ProfileStages.system }
        if let stage { result.insert(ProfileStage(system: ProfileStages.system, value: stage), at: 0) }
        return result.isEmpty ? nil : result
    }

    private func updatedDiseaseStatus(_ diseaseStatus: [String: Bool]?) -> [String: Bool]? {
        var result = diseaseStatus ?? [:]
        for question in statusQuestions {
            result[question.key] = answer(for: question.key).boolValue
        }
        if result == (diseaseStatus ?? [:]) { return diseaseStatus }
        return result.isEmpty ? nil : result
    }

    /// Orte nur bei „Fernmetastasen: Ja“; bei „Nein“ oder „Weiß nicht“ werden vorhandene Orte entfernt, damit das
    /// Profil nicht „keine Fernmetastasen“ und zugleich z. B. Knochenmetastasen enthält.
    private func applyMetastasisSites(to profile: inout Profile) {
        for site in ProfileMetastasisSite.all {
            let present = profile.conditions.contains { site.matches($0) && !ProfileICD.isRefuted($0) }
            let wanted = asksMetastasisSites && isSiteSelected(site)
            guard present != wanted else { continue }
            if wanted {
                profile.conditions.append(ProfileCondition(
                    label: site.label,
                    codes: [ProfileICD.code(site.code)],
                    clinicalStatus: "active",
                    verification: "confirmed"
                ))
            } else {
                profile.conditions.removeAll { site.matches($0) && !ProfileICD.isRefuted($0) }
            }
        }
    }

    /// Bezeichnung der Grunderkrankung, z. B. „Lungenkrebs, Adenokarzinom“.
    private func generatedLabel(kind: ProfileDiseaseKind) -> String {
        let histologyName = histology.map { Terminology.histologyDE[$0] ?? $0 }
        switch kind {
        case .lungCancer:
            if let histologyName, histology != "other" { return "Lungenkrebs, \(histologyName)" }
            switch lungType {
            case .nonSmallCell: return "Lungenkrebs, nicht-kleinzellig"
            case .smallCell: return "Lungenkrebs, kleinzellig"
            case .otherTumor, .unknown: return "Lungenkrebs"
            }
        case .breastCancer:
            if let histologyName, histology != "other" { return "Brustkrebs, \(histologyName)" }
            return "Brustkrebs"
        case .als:
            return "Amyotrophe Lateralsklerose (ALS)"
        case .other:
            let name = otherName ?? "Erkrankung"
            if let histologyName, histology != "other", usesHistology { return "\(name), \(histologyName)" }
            return name
        }
    }

    // MARK: Zusammenfassung

    /// Kurztext für die Übersicht, z. B. „Lungenkrebs, Adenokarzinom · Stadium IVA“.
    static func summary(of profile: Profile) -> String? {
        guard let index = ProfileICD.primaryIndex(in: profile) else { return nil }
        let primary = profile.conditions[index]
        var parts = [primary.label ?? ProfileICD.codes(of: primary).first.flatMap(ProfileDiagnosisCatalog.entry(forCode:))?.name ?? "Grunderkrankung"]
        if let stage = primary.stages?.first(where: { $0.system == ProfileStages.system })?.value {
            parts.append("Stadium \(stage)")
        }
        if primary.diseaseStatus?["metastatic"] == true {
            parts.append("metastasiert")
        }
        return parts.joined(separator: " · ")
    }
}
