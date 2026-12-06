//  PathQuestionCatalog+Disease.swift
//  Studienfinder
//
//  Station 2 „Erkrankung“ (Bauplan 5.4): Grunderkrankung (mit Wechsel über `resetForDiseaseChange()`), Art des
//  Lungenkrebses, Gewebeart, Beginn, Verlauf, Ansprechen, weitere Erkrankungen, Infektionen, ALS-Hilfsmittel,
//  Vollständigkeit der Erkrankungen.

import Foundation
import StudienfinderCore

extension PathQuestionCatalog {
    static let disease: [PathQuestion] = [
        primary, lungType, histology, onset, course, hemaResponse, otherConditions, infections, alsAids,
        conditionsComplete,
    ]

    // MARK: Grunderkrankung

    static let primary = PathQuestion(
        id: "disease.primary", station: .disease, shortLabel: "Erkrankung",
        isApplicable: { _ in true },
        hasStoredValue: { $0.diseaseKind != nil },
        dependents: [
            "disease.lungType", "disease.histology", "disease.onset", "disease.course", "disease.hemaResponse",
            "disease.otherConditions", "disease.infections", "disease.alsAids", "disease.conditionsComplete",
        ],
        title: { _ in "Welche Erkrankung steht bei Ihnen im Mittelpunkt?" },
        companion: { _ in "Danach richten sich die nächsten Fragen." },
        choices: { _ in
            [
                PathChoice(id: "lungCancer", title: "Lungenkrebs", pictogram: .lungs),
                PathChoice(id: "breastCancer", title: "Brustkrebs", pictogram: .breast),
                PathChoice(id: "als", title: "ALS", subtitle: "Amyotrophe Lateralsklerose", pictogram: .neuron),
                PathChoice(id: "other", title: "Andere Erkrankung", subtitle: "aus einer Liste wählen", pictogram: .search),
                unknownChoice(subtitle: "Später ergänzen"),
            ]
        },
        preselection: { context in
            guard let kind = context.diseaseKind else { return pick(nil, orUnknownIn: context, "disease.primary") }
            var input = pick(primaryOption(kind))
            if kind == .other { input.code = context.diagnosis.otherCode }
            return input
        },
        write: { input, context in
            guard let choice = input.choice else { return nil }
            if choice == PathOption.unknown { return PathWrite() }
            let entry = input.code.flatMap(ProfileDiagnosisCatalog.entry(forCode:))
            let target: ProfileDiseaseKind
            switch choice {
            case "lungCancer": target = .lungCancer
            case "breastCancer": target = .breastCancer
            case "als": target = .als
            case "other":
                guard let entry else { return nil }
                target = entry.guidedKind ?? .other
            default: return nil
            }
            guard isDiseaseChange(to: target, code: entry?.code, context) else {
                return diagnosisWrite { $0.setKind(target) }
            }
            // Wechsel (5.4): eigener Reset, weil `setKind` Beginn, Status und Orte nicht zurücksetzt.
            let hadPrimary = ProfileICD.primaryIndex(in: context.profile) != nil
            let leavesALS = isLeavingALS(context)
            var result = PathWrite(mutate: { profile in
                var draft = ProfileDiagnosisDraft(profile: profile)
                if hadPrimary { draft.resetForDiseaseChange() }
                if target == .other, let entry { draft.selectEntry(entry) } else { draft.setKind(target) }
                draft.apply(to: &profile)
                if hadPrimary { removeMetastasisEntries(from: &profile) }
                // Der ALSFRS-R-Wert gilt nur für ALS. PEG, Tracheostoma und Beatmung bleiben (sichtbar über
                // `disease.alsAids` und „Alle Angaben“).
                if leavesALS { ProfileScores.replace(ProfileDiagnosisDraft.alsfrsScale, value: nil, date: nil, in: &profile) }
            })
            result.invalidating = diseaseDependentIDs
            return result
        },
        mixedState: { _ in nil },
        storedText: { context in
            guard context.diseaseKind != nil else { return nil }
            return context.primary?.label ?? ProfileDiagnosisDraft.summary(of: context.profile)
        },
        unknownTitle: PathWording.Answers.unknown,
        editorSection: .diagnosis
    )

    static func primaryOption(_ kind: ProfileDiseaseKind) -> String {
        switch kind {
        case .lungCancer: "lungCancer"
        case .breastCancer: "breastCancer"
        case .als: "als"
        case .other: "other"
        }
    }

    /// Wechselt die Antwort die gespeicherte Grunderkrankung (Art oder, bei „Andere Erkrankung“, den Code)?
    static func isDiseaseChange(to target: ProfileDiseaseKind, code: String?, _ context: PathContext) -> Bool {
        guard let stored = context.diseaseKind else { return true }
        if stored != target { return true }
        guard target == .other else { return false }
        return code.map(ProfileICD.normalized) != context.diagnosis.otherCode.map(ProfileICD.normalized)
    }

    /// Rückfrage „Erkrankung wechseln?“ nur, wenn eine gespeicherte Grunderkrankung ersetzt würde.
    static func requiresDiseaseChangeConfirmation(_ input: PathInput, _ context: PathContext) -> Bool {
        guard context.hasPrimaryDisease, let choice = input.choice, choice != PathOption.unknown else { return false }
        let entry = input.code.flatMap(ProfileDiagnosisCatalog.entry(forCode:))
        let target: ProfileDiseaseKind? = switch choice {
        case "lungCancer": .lungCancer
        case "breastCancer": .breastCancer
        case "als": .als
        case "other": entry.map { $0.guidedKind ?? .other }
        default: nil
        }
        guard let target else { return false }
        return isDiseaseChange(to: target, code: entry?.code, context)
    }

    /// Wechsel weg von einer gespeicherten ALS (Dialogtext, ALSFRS-R entfernen)?
    static func isLeavingALS(_ context: PathContext) -> Bool {
        context.diseaseKind == .als && ProfileICD.primaryIndex(in: context.profile) != nil
    }

    /// Entfernt alle Metastasen-Einträge C77–C79 einschließlich der Angabe zu Hirnmetastasen (C79.3, auch verneint).
    static func removeMetastasisEntries(from profile: inout Profile) {
        ProfileCodedQuestion.brainMetastases.apply(.unknown, to: &profile)
        profile.conditions.removeAll { !ProfileICD.isPrimary($0) && ProfileICD.isSecondaryNeoplasm($0) }
    }

    // MARK: Art des Lungenkrebses

    static let lungTypeChoices: [PathChoice] = [
        PathChoice(id: "nonSmallCell", title: "Nicht-kleinzellig (NSCLC)", subtitle: "häufigste Form, z. B. Adenokarzinom",
                   pictogram: .cellsA),
        PathChoice(id: "smallCell", title: "Kleinzellig (SCLC)", pictogram: .cellsB),
        PathChoice(id: "otherTumor", title: "Anderer Lungentumor", subtitle: "z. B. Karzinoid", pictogram: .cellsC),
        unknownChoice(),
    ]

    static let lungType = PathQuestion(
        id: "disease.lungType", station: .disease, shortLabel: "Art des Lungenkrebses",
        isApplicable: { $0.diseaseKind == .lungCancer },
        hasStoredValue: { $0.lungType != .unknown },
        dependents: ["disease.histology"],
        title: { _ in "Welche Art von Lungenkrebs steht im Befund?" },
        companion: { _ in "Studien unterscheiden die Formen genau." },
        choices: { _ in lungTypeChoices },
        preselection: { context in
            pick(context.lungType == .unknown ? nil : context.lungType.rawValue, orUnknownIn: context, "disease.lungType")
        },
        write: { input, _ in
            guard let choice = input.choice else { return nil }
            let type = ProfileLungCancerType(rawValue: choice) ?? .unknown
            return diagnosisWrite { draft in
                draft.setLungType(type)
                // „Anderer Lungentumor“ ist im Profil nur über die Gewebeart darstellbar (Entscheidung P2).
                if type == .otherTumor, draft.histology == nil { draft.histology = "other" }
            }
        },
        notice: { input, context in
            unknownReplacesNotice(input, context, "disease.lungType") { lungTypeText($0) }
        },
        storedText: { lungTypeText($0) },
        writesViaDiagnosisDraft: true,
        editorSection: .diagnosis
    )

    static func lungTypeText(_ context: PathContext) -> String? {
        context.lungType == .unknown ? nil : title(of: context.lungType.rawValue, in: lungTypeChoices)
    }

    // MARK: Gewebeart

    static let histology = PathQuestion(
        id: "disease.histology", station: .disease, shortLabel: "Gewebeart",
        isApplicable: { context in
            switch context.diseaseKind {
            case .lungCancer?: [.nonSmallCell, .otherTumor].contains(context.lungType)
            case .breastCancer?: true
            case .other?: context.tumorKind == .solidTumor
            default: false
            }
        },
        // Die Platzhalter aus „Art des Lungenkrebses“ (NSCLC ohne Untertyp, anderer Lungentumor) zählen nur mit
        // Flow-Eintrag als beantwortet – sonst würde die Gewebeart nie gefragt.
        hasStoredValue: { context in
            guard let stored = context.primary?.histology else { return false }
            return stored != histologyUnknownValue(context)
        },
        title: { _ in "Welche Gewebeart steht im Befund?" },
        companion: { _ in "Zum Beispiel „Adenokarzinom“ – das steht oft im Arztbrief." },
        choices: { histologyChoices($0) },
        preselection: { context in
            guard let stored = context.primary?.histology else { return pick(nil, orUnknownIn: context, "disease.histology") }
            if stored == histologyUnknownValue(context) { return pick(nil, orUnknownIn: context, "disease.histology") }
            let card = histologyChoices(context).first { $0.value == stored && $0.id != PathOption.unknown }
            return pick(card?.id)
        },
        write: { input, context in
            guard let choice = input.choice, choice != PathOption.more else { return nil }
            let value: String?
            if choice == PathOption.unknown {
                value = histologyUnknownValue(context)
            } else {
                guard let card = histologyChoices(context).first(where: { $0.id == choice }) else { return nil }
                value = card.value
            }
            return diagnosisWrite { $0.histology = value }
        },
        notice: { input, context in
            guard histologyUnknownValue(context) == nil else { return nil }
            return unknownReplacesNotice(input, context, "disease.histology") { context in
                context.primary?.histology.map(ProfileHistology.name)
            }
        },
        storedText: { context in
            guard let stored = context.primary?.histology else { return nil }
            // Platzhalter erst nach der Antwort zeigen; vorher steht die Frage im Steckbrief als „Noch offen“.
            if stored == histologyUnknownValue(context) && !context.isAnswered("disease.histology") { return nil }
            return ProfileHistology.name(stored)
        },
        writesViaDiagnosisDraft: true,
        editorSection: .diagnosis
    )

    /// „Weiß nicht“ bei NSCLC → `non_small_cell_carcinoma_nos` (sonst ginge „nicht-kleinzellig“ verloren), bei einem
    /// anderen Lungentumor → `other`; sonst nil.
    static func histologyUnknownValue(_ context: PathContext) -> String? {
        guard context.diseaseKind == .lungCancer else { return nil }
        switch context.lungType {
        case .nonSmallCell: return "non_small_cell_carcinoma_nos"
        case .otherTumor: return "other"
        default: return nil
        }
    }

    static func histologyChoices(_ context: PathContext) -> [PathChoice] {
        let pictograms: [AnswerPictogram.Kind] = [.cellsA, .cellsB, .cellsC]
        func card(_ value: String, _ index: Int, folded: Bool = false) -> PathChoice {
            PathChoice(id: PathOption.camel(value), title: ProfileHistology.name(value),
                       pictogram: folded ? nil : pictograms[index % pictograms.count], value: value,
                       isCompact: folded, isFolded: folded)
        }
        var choices: [PathChoice] = []
        let options: [String]
        var unknownTitle = PathWording.Answers.unknown
        switch context.diseaseKind {
        case .lungCancer? where context.lungType == .nonSmallCell:
            options = ProfileHistology.lungNonSmallCell.filter { $0 != "non_small_cell_carcinoma_nos" }
            choices = [card("adenocarcinoma", 0), card("squamous_cell_carcinoma", 1),
                       PathChoice(id: PathOption.more, title: "Anderer Untertyp", pictogram: .cellsC)]
            choices += options.filter { !["adenocarcinoma", "squamous_cell_carcinoma"].contains($0) }
                .map { card($0, 0, folded: true) }
            unknownTitle = "Steht nicht im Befund oder weiß nicht"
        case .lungCancer?:
            options = ProfileHistology.lungOther
            choices = options.enumerated().map { card($1, $0) }
        case .breastCancer?:
            options = ProfileHistology.breast
            choices = options.enumerated().map { card($1, $0) }
        default:
            options = ProfileHistology.all
            if options.count > 5 {
                choices = options.prefix(4).enumerated().map { card($1, $0) }
                choices.append(PathChoice(id: PathOption.more, title: PathWording.Answers.showMore, pictogram: .listOpen))
                choices += options.dropFirst(4).map { card($0, 0, folded: true) }
            } else {
                choices = options.enumerated().map { card($1, $0) }
            }
        }
        if let stored = context.primary?.histology, !options.contains(stored), stored != histologyUnknownValue(context) {
            choices.append(PathChoice(id: PathOption.saved, title: PathWording.Answers.saved(ProfileHistology.name(stored)),
                                      pictogram: .cellsC, value: stored))
        }
        choices.append(unknownChoice(unknownTitle))
        return choices
    }

    // MARK: Beginn

    static let onset = PathQuestion(
        id: "disease.onset", station: .disease, shortLabel: "Beginn",
        isApplicable: { $0.diseaseKind != nil && $0.tumorKind == .nonCancer },
        hasStoredValue: { $0.primary?.onsetDate != nil },
        title: { $0.diseaseKind == .als ? "Wann begannen die ersten Beschwerden?" : "Seit wann haben Sie die Erkrankung?" },
        companion: { context in
            context.diseaseKind == .als ? "ALS-Studien fragen nach der Zeit seit Beginn." : "Manche Studien fragen nach der Dauer."
        },
        choices: { context in
            var choices = [PathChoice(id: PathOption.date, title: "Monat und Jahr wählen", pictogram: .calendar)]
            if let stored = context.primary?.onsetDate, monthYear(stored) == nil {
                choices.append(PathChoice(id: PathOption.saved, title: PathWording.Answers.saved(ProfileDates.display(stored)),
                                          pictogram: .calendarCheck))
            }
            choices.append(unknownChoice())
            return choices
        },
        preselection: { context in
            guard let stored = context.primary?.onsetDate else { return pick(nil, orUnknownIn: context, "disease.onset") }
            guard let month = monthYear(stored) else { return pick(PathOption.saved) }
            var input = pick(PathOption.date)
            input.date = month
            return input
        },
        write: { input, context in
            switch input.choice {
            case PathOption.date?:
                guard let date = input.date else { return nil }
                // Nur bei geändertem Monat/Jahr schreiben: ein volles Datum bliebe sonst nicht erhalten (R17).
                if let stored = context.primary?.onsetDate, monthYear(stored) == date { return PathWrite() }
                return diagnosisWrite { $0.onsetDate = date }
            case PathOption.saved?:
                return PathWrite()
            case PathOption.unknown?:
                return diagnosisWrite { $0.onsetDate = nil }
            default:
                return nil
            }
        },
        notice: { input, context in
            unknownReplacesNotice(input, context, "disease.onset") { $0.primary?.onsetDate.map(ProfileDates.display) }
        },
        storedText: { $0.primary?.onsetDate.map(ProfileDates.display) },
        writesViaDiagnosisDraft: true,
        editorSection: .diagnosis
    )

    /// „YYYY-MM“ eines Datums mit Monat; nil bei reinem Jahr oder unlesbarem Wert.
    static func monthYear(_ iso: String) -> String? {
        let parts = iso.prefix(10).split(separator: "-")
        guard parts.count >= 2, parts[0].count == 4, parts[1].count == 2, Int(parts[0]) != nil, Int(parts[1]) != nil else {
            return nil
        }
        return "\(parts[0])-\(parts[1])"
    }

    // MARK: Verlauf

    static let courseChoices: [PathChoice] = [
        PathChoice(id: "newlyDiagnosed", title: "Neu festgestellt, noch unbehandelt", pictogram: .calendar),
        PathChoice(id: "recurrent", title: "Nach einer Behandlung zurückgekehrt", pictogram: .spread),
        PathChoice(id: "ongoing", title: "In Behandlung, kein Rückfall", pictogram: .local),
        unknownChoice(),
    ]

    static let course = PathQuestion(
        id: "disease.course", station: .disease, shortLabel: "Verlauf",
        isApplicable: { [.solidTumor, .hematologic].contains($0.tumorKind) },
        hasStoredValue: { $0.status("newly_diagnosed") != nil || $0.status("recurrent_or_relapsed") != nil },
        dependents: ["disease.hemaResponse", "findings.progressive"],
        title: { _ in "Wie ist der Stand der Erkrankung?" },
        companion: { _ in "Manche Studien suchen neu Erkrankte, andere Menschen nach einem Rückfall." },
        choices: { _ in courseChoices },
        preselection: { context in pairPreselection(context, "disease.course", "newly_diagnosed", "recurrent_or_relapsed",
                                                    first: "newlyDiagnosed", second: "recurrent", neither: "ongoing") },
        write: { input, _ in
            pairWrite(input.choice, "newly_diagnosed", "recurrent_or_relapsed",
                      first: "newlyDiagnosed", second: "recurrent", neither: "ongoing")
        },
        notice: { input, context in
            unknownReplacesNotice(input, context, "disease.course") { context in
                title(of: pairCard(context, "newly_diagnosed", "recurrent_or_relapsed",
                                   first: "newlyDiagnosed", second: "recurrent", neither: "ongoing"), in: courseChoices)
            }
        },
        mixedState: { context in pairMixed(context, "newly_diagnosed", "recurrent_or_relapsed",
                                           names: ("neu festgestellt", "Rückfall")) },
        storedText: { context in
            title(of: pairCard(context, "newly_diagnosed", "recurrent_or_relapsed",
                               first: "newlyDiagnosed", second: "recurrent", neither: "ongoing"), in: courseChoices)
        },
        writesViaDiagnosisDraft: true,
        editorSection: .diagnosis
    )

    // MARK: Ansprechen (Blutkrebs)

    static let hemaResponseChoices: [PathChoice] = [
        PathChoice(id: "remission", title: "Keine Krankheitszeichen mehr (Remission)", pictogram: .circleEmpty),
        PathChoice(id: "refractory", title: "Hat nicht angesprochen", pictogram: .spread),
        PathChoice(id: "partial", title: "Teilweise oder anders", pictogram: .local),
        unknownChoice(),
    ]

    static let hemaResponse = PathQuestion(
        id: "disease.hemaResponse", station: .disease, shortLabel: "Ansprechen",
        isApplicable: { $0.tumorKind == .hematologic && $0.status("newly_diagnosed") != true },
        hasStoredValue: { $0.status("in_remission") != nil || $0.status("refractory") != nil },
        title: { _ in "Wie hat die Erkrankung auf die letzte Behandlung angesprochen?" },
        companion: { _ in "Studien fragen oft nach dem Ergebnis der letzten Behandlung." },
        choices: { _ in hemaResponseChoices },
        preselection: { context in pairPreselection(context, "disease.hemaResponse", "in_remission", "refractory",
                                                    first: "remission", second: "refractory", neither: "partial") },
        write: { input, _ in
            pairWrite(input.choice, "in_remission", "refractory", first: "remission", second: "refractory", neither: "partial")
        },
        notice: { input, context in
            unknownReplacesNotice(input, context, "disease.hemaResponse") { context in
                title(of: pairCard(context, "in_remission", "refractory", first: "remission", second: "refractory",
                                   neither: "partial"), in: hemaResponseChoices)
            }
        },
        mixedState: { context in pairMixed(context, "in_remission", "refractory", names: ("Remission", "refraktär")) },
        storedText: { context in
            title(of: pairCard(context, "in_remission", "refractory", first: "remission", second: "refractory",
                               neither: "partial"), in: hemaResponseChoices)
        },
        writesViaDiagnosisDraft: true,
        editorSection: .diagnosis
    )

    /// Karte zu zwei sich ausschließenden Status-Schlüsseln: (true, ≠true) → first, (≠true, true) → second,
    /// (false, false) → neither; (nil, nil) und Mischstände → nil.
    static func pairCard(_ context: PathContext, _ firstKey: String, _ secondKey: String,
                         first: String, second: String, neither: String) -> String? {
        switch (context.status(firstKey), context.status(secondKey)) {
        case (true?, let other) where other == false: first
        case (let other, true?) where other == false: second
        case (true?, nil): first
        case (nil, true?): second
        case (false?, false?): neither
        default: nil
        }
    }

    static func pairPreselection(_ context: PathContext, _ id: String, _ firstKey: String, _ secondKey: String,
                                 first: String, second: String, neither: String) -> PathInput {
        if pairMixed(context, firstKey, secondKey, names: ("", "")) != nil { return PathInput() }
        return pick(pairCard(context, firstKey, secondKey, first: first, second: second, neither: neither),
                    orUnknownIn: context, id)
    }

    static func pairWrite(_ choice: String?, _ firstKey: String, _ secondKey: String,
                          first: String, second: String, neither: String) -> PathWrite? {
        let answers: (ProfileAnswer, ProfileAnswer)
        switch choice {
        case first?: answers = (.yes, .no)
        case second?: answers = (.no, .yes)
        case neither?: answers = (.no, .no)
        case PathOption.unknown?: answers = (.unknown, .unknown)
        default: return nil
        }
        return diagnosisWrite { draft in
            draft.setAnswer(answers.0, for: firstKey)
            draft.setAnswer(answers.1, for: secondKey)
        }
    }

    /// Mischstand: gespeicherte Werte, die keine Karte abbildet, z. B. (true, true) oder (false, nil).
    static func pairMixed(_ context: PathContext, _ firstKey: String, _ secondKey: String,
                          names: (String, String)) -> String? {
        let values = (context.status(firstKey), context.status(secondKey))
        switch values {
        case (true?, true?), (false?, nil), (nil, false?):
            return "\(names.0): \(ProfileAnswer(values.0).title) · \(names.1): \(ProfileAnswer(values.1).title)"
        default:
            return nil
        }
    }

    // MARK: Weitere Erkrankungen

    /// Schnellauswahl (Code → Options-ID).
    static let quickConditions: [(code: String, option: String)] = [
        ("I10.90", "hypertension"), ("E11.90", "diabetesType2"), ("I25.29", "pastHeartAttack"),
        ("I25.9", "coronaryHeartDisease"), ("I50.9", "heartFailure"), ("J84.1", "pulmonaryFibrosis"),
        ("N18.9", "chronicKidneyDisease"), ("K74.6", "liverCirrhosis"),
    ]

    static let otherConditions = PathQuestion(
        id: "disease.otherConditions", station: .disease, shortLabel: "Weitere Erkrankungen", form: .list,
        isApplicable: { _ in true },
        hasStoredValue: { ProfileConditionsDraft.count(in: $0.profile) > 0 },
        title: { _ in "Haben Sie noch andere Erkrankungen?" },
        companion: { _ in "Manche Studien schließen bestimmte Erkrankungen aus." },
        choices: { otherConditionChoices($0, addedCodes: []) },
        preselection: { context in
            var input = PathInput()
            input.choices = Set(otherConditionChoices(context, addedCodes: []).filter { savedRowIndex($0) != nil }.map(\.id))
            return input
        },
        write: { input, context in
            let rows = ProfileConditionsDraft(profile: context.profile).rows
            let choices = otherConditionChoices(context, addedCodes: input.addedCodes)
            let selected = choices.filter { input.choices.contains($0.id) }
            let removedRows = Set(choices.compactMap { choice -> Int? in
                guard let row = savedRowIndex(choice), !input.choices.contains(choice.id) else { return nil }
                return row
            })
            let newCodes = selected.filter { savedRowIndex($0) == nil }.compactMap(\.value)
            guard !removedRows.isEmpty || !newCodes.isEmpty else { return PathWrite() }
            let expectedCount = rows.count
            return PathWrite(mutate: { profile in
                var draft = ProfileConditionsDraft(profile: profile)
                guard draft.rows.count == expectedCount else { return }
                let ids = removedRows.map { draft.rows[$0].id }
                for id in ids { draft.remove(id: id) }
                for code in newCodes {
                    if let entry = ProfileDiagnosisCatalog.entry(forCode: code) { draft.add(entry) }
                }
                draft.apply(to: &profile)
            })
        },
        notice: { input, context in
            let names = otherConditionChoices(context, addedCodes: input.addedCodes)
                .filter { savedRowIndex($0) != nil && !input.choices.contains($0.id) }
                .map(\.title)
            return names.isEmpty ? nil : PathWording.Notices.conditionsRemoved(names)
        },
        storedText: { context in
            let count = ProfileConditionsDraft.count(in: context.profile)
            return count == 0 ? nil : PathWording.Answers.entries(count)
        },
        editorSection: .otherConditions
    )

    /// Wert einer Karte, die eine gespeicherte Zeile vertritt: „row:<Index>“.
    static func savedRowIndex(_ choice: PathChoice) -> Int? {
        guard let value = choice.value, value.hasPrefix("row:") else { return nil }
        return Int(value.dropFirst(4))
    }

    /// Karten: Schnellauswahl (gespeicherte Einträge mit gleichem Code vertreten), übrige gespeicherte Einträge,
    /// über die Suche ergänzte Erkrankungen und die gleich großen Ausweg-Karten.
    static func otherConditionChoices(_ context: PathContext, addedCodes: [String]) -> [PathChoice] {
        let rows = ProfileConditionsDraft(profile: context.profile).rows
        var usedRows = Set<Int>()
        var choices: [PathChoice] = []
        for quick in quickConditions {
            let name = ProfileDiagnosisCatalog.entry(forCode: quick.code)?.name ?? quick.code
            if let row = rows.firstIndex(where: { $0.code.map(ProfileICD.normalized) == ProfileICD.normalized(quick.code) }) {
                usedRows.insert(row)
                choices.append(PathChoice(id: quick.option, title: name, subtitle: savedRowSubtitle(rows[row]),
                                          value: "row:\(row)", isCompact: true))
            } else {
                choices.append(PathChoice(id: quick.option, title: name, value: quick.code, isCompact: true))
            }
        }
        for (index, row) in rows.enumerated() where !usedRows.contains(index) {
            choices.append(PathChoice(id: "saved\(index + 1)", title: row.label, subtitle: savedRowSubtitle(row),
                                      value: "row:\(index)", isCompact: true))
        }
        let known = Set(choices.compactMap(\.value).map(ProfileICD.normalized)
                        + rows.compactMap { $0.code.map(ProfileICD.normalized) })
        for code in addedCodes where !known.contains(ProfileICD.normalized(code)) {
            guard let entry = ProfileDiagnosisCatalog.entry(forCode: code) else { continue }
            choices.append(PathChoice(id: "added.\(PathOption.camel(entry.code.replacingOccurrences(of: ".", with: "_")))",
                                      title: entry.name, value: entry.code, isCompact: true))
        }
        let hasSaved = !rows.isEmpty
        choices.append(PathChoice(id: PathOption.none, title: "Keine weiteren Erkrankungen",
                                  subtitle: hasSaved ? PathWording.Lists.removeFirst : nil, pictogram: .circleEmpty,
                                  isExclusive: true, isEnabled: !hasSaved))
        choices.append(unknownChoice(exclusive: true))
        return choices
    }

    private static func savedRowSubtitle(_ row: ProfileOtherCondition) -> String? {
        row.status == .active ? nil : row.status.title
    }

    // MARK: Infektionen

    static let infectionRows: [PathMatrixRow] = [
        PathMatrixRow(id: "hiv", title: "HIV-Infektion", question: .hiv),
        PathMatrixRow(id: "hepatitisB", title: "Hepatitis B", question: .hepatitisB),
        PathMatrixRow(id: "hepatitisC", title: "Hepatitis C", question: .hepatitisC),
    ]

    static let infections = PathQuestion(
        id: "disease.infections", station: .disease, shortLabel: "Infektionen", form: .matrix,
        isApplicable: { _ in true },
        hasStoredValue: { context in infectionRows.contains { $0.question.answer(in: context.profile) != .unknown } },
        title: { _ in "Haben Sie eine dieser Infektionen?" },
        companion: { _ in "Viele Studien fragen danach. Eine Impfung zählt nicht." },
        choices: { _ in
            [PathChoice(id: PathOption.none, title: "Keine davon", pictogram: .shieldPlus), unknownChoice()]
        },
        matrixRows: infectionRows,
        preselection: { matrixPreselection($0, "disease.infections", infectionRows) },
        write: { input, _ in matrixWrite(input, infectionRows) },
        notice: { input, context in matrixNotice(input, context, infectionRows) },
        storedText: { matrixText($0, infectionRows) },
        editorSection: .exclusions
    )

    // MARK: ALS-Hilfsmittel

    static let alsAidRows: [PathMatrixRow] = [
        PathMatrixRow(id: "gastrostomy", title: "Ernährungssonde (PEG)", question: .gastrostomy),
        PathMatrixRow(id: "tracheostomy", title: "Tracheostoma", question: .tracheostomy),
        PathMatrixRow(id: "ventilation", title: "Dauerhafte Beatmung", question: .ventilation),
    ]

    static let alsAids = PathQuestion(
        id: "disease.alsAids", station: .disease, shortLabel: "Hilfsmittel", form: .matrix,
        // Außerhalb von ALS nur, solange etwas gespeichert ist (z. B. nach einem Erkrankungswechsel): So bleiben die
        // Angaben sichtbar und löschbar.
        isApplicable: { context in context.diseaseKind == .als || hasStoredALSAid(context) },
        hasStoredValue: { hasStoredALSAid($0) },
        title: { _ in "Nutzen Sie eines dieser Hilfsmittel?" },
        companion: { context in context.diseaseKind == .als ? "ALS-Studien fragen oft danach." : "Manche Studien fragen danach." },
        choices: { _ in
            [PathChoice(id: PathOption.none, title: "Keines davon", pictogram: .shieldPlus), unknownChoice()]
        },
        matrixRows: alsAidRows,
        preselection: { matrixPreselection($0, "disease.alsAids", alsAidRows) },
        write: { input, _ in matrixWrite(input, alsAidRows) },
        notice: { input, context in matrixNotice(input, context, alsAidRows) },
        storedText: { matrixText($0, alsAidRows) },
        editorSection: .diagnosis
    )

    static func hasStoredALSAid(_ context: PathContext) -> Bool {
        alsAidRows.contains { $0.question.answer(in: context.profile) != .unknown }
    }

    static func triState(_ answer: ProfileAnswer) -> TriState {
        switch answer {
        case .yes: .yes
        case .no: .no
        case .unknown: .unknown
        }
    }

    static func profileAnswer(_ state: TriState) -> ProfileAnswer {
        switch state {
        case .yes: .yes
        case .no: .no
        case .unknown: .unknown
        }
    }

    /// Gespeicherte Antworten je Zeile; „Weiß nicht“ nur, wenn die Frage schon beantwortet wurde.
    static func matrixPreselection(_ context: PathContext, _ id: String, _ rows: [PathMatrixRow]) -> PathInput {
        var input = PathInput()
        for row in rows {
            let answer = row.question.answer(in: context.profile)
            if answer != .unknown || context.isAnswered(id) { input.matrix[row.id] = triState(answer) }
        }
        input.choice = matrixCard(input.matrix, rows)
        return input
    }

    /// „Keine davon“, wenn alle Zeilen Nein sind; „Weiß nicht“, wenn alle Zeilen „Weiß nicht“ sind.
    static func matrixCard(_ matrix: [String: TriState], _ rows: [PathMatrixRow]) -> String? {
        let values = rows.map { matrix[$0.id] }
        if values.allSatisfy({ $0 == TriState.no }) { return PathOption.none }
        if values.allSatisfy({ $0 == TriState.unknown }) { return PathOption.unknown }
        return nil
    }

    static func matrixWrite(_ input: PathInput, _ rows: [PathMatrixRow]) -> PathWrite? {
        guard !input.matrix.isEmpty else { return nil }
        let answers = rows.compactMap { row in input.matrix[row.id].map { (row.question, profileAnswer($0)) } }
        return PathWrite(mutate: { profile in
            for (question, answer) in answers {
                question.apply(answer, to: &profile)
            }
        })
    }

    static func matrixNotice(_ input: PathInput, _ context: PathContext, _ rows: [PathMatrixRow]) -> String? {
        let removed = rows.compactMap { row -> String? in
            let stored = row.question.answer(in: context.profile)
            guard stored != .unknown, input.matrix[row.id] == .unknown else { return nil }
            return "\(row.title): \(stored.title)"
        }
        return removed.isEmpty ? nil : PathWording.Notices.willBeRemoved(removed.joined(separator: ", "))
    }

    static func matrixText(_ context: PathContext, _ rows: [PathMatrixRow]) -> String? {
        let answers = rows.map { ($0.title, $0.question.answer(in: context.profile)) }
        guard answers.contains(where: { $0.1 != .unknown }) else { return nil }
        return answers.map { "\($0.0): \($0.1.title)" }.joined(separator: " · ")
    }

    // MARK: Vollständigkeit Erkrankungen

    static let completenessChoices: [PathChoice] = [
        PathChoice(id: PathOption.yes, title: "Ja, vollständig", pictogram: .listCheck),
        PathChoice(id: "notYet", title: "Noch nicht alle", pictogram: .listOpen),
        unknownChoice(),
    ]

    static let conditionsComplete = PathQuestion(
        id: "disease.conditionsComplete", station: .disease, shortLabel: "Vollständigkeit Erkrankungen",
        isApplicable: { _ in true },
        hasStoredValue: { $0.profile.completeness?.conditions == true },
        title: { _ in "Haben Sie damit alle Ihre Erkrankungen genannt?" },
        companion: { _ in "Dann wertet die App Erkrankungen, die fehlen, als „nicht vorhanden“." },
        hint: { _ in "Nur bestätigen, wenn alle bekannten Erkrankungen eingetragen sind." },
        choices: { _ in completenessChoices },
        // Vorauswahl nur bei gespeichertem true: „Noch nicht alle“ und „Weiß nicht“ schreiben beide false (R2, 14.1 R5).
        preselection: { pick($0.profile.completeness?.conditions == true ? PathOption.yes : nil) },
        write: { input, _ in completenessWrite(input.choice) { $0.conditionsConfirmed = $1 } },
        notice: { input, context in
            guard context.profile.completeness?.conditions == true, let choice = input.choice, choice != PathOption.yes
            else { return nil }
            return PathWording.Notices.willBeRemoved("Ja, vollständig")
        },
        storedText: { context in
            completenessText(context.profile.completeness?.conditions, answered: context.isAnswered("disease.conditionsComplete"))
        },
        editorSection: .completeness
    )

    static func completenessWrite(_ choice: String?,
                                  _ set: @escaping @Sendable (inout ProfileCompletenessDraft, Bool) -> Void) -> PathWrite? {
        guard let choice else { return nil }
        let confirmed = choice == PathOption.yes
        return PathWrite(mutate: { profile in
            var draft = ProfileCompletenessDraft(profile: profile)
            set(&draft, confirmed)
            draft.apply(to: &profile)
        })
    }

    static func completenessText(_ value: Bool?, answered: Bool) -> String? {
        if value == true { return "Ja, vollständig" }
        return answered ? "Nicht bestätigt" : nil
    }
}
