//  PathQuestionCatalog+Findings.swift
//  Studienfinder
//
//  Station 3 „Befunde“ (Bauplan 5.4), gesperrt ohne Grunderkrankung: Stadium, Metastasen, Orte, Hirnmetastasen,
//  lokal fortgeschritten, Operation, messbare Herde, Wachstum, Biomarker-Weichen und geführte Marker, Laborwerte,
//  ECOG, ALSFRS-R.

import Foundation
import StudienfinderCore

extension PathQuestionCatalog {
    static let findings: [PathQuestion] =
        [stage, metastatic, sites, brain, locallyAdvanced, unresectable, measurable, progressive, molecularTested, geneTested]
        + allGuidedMarkers.map(markerQuestion)
        + [labs, ecog, alsfrs]

    // MARK: Stadium

    static let stage = PathQuestion(
        id: "findings.stage", station: .findings, shortLabel: "Stadium",
        isApplicable: { $0.isSolid },
        hasStoredValue: { $0.diagnosis.stage != nil && $0.primary != nil },
        title: { _ in "Welches Stadium steht in Ihrem Arztbrief?" },
        companion: { _ in "Zum Beispiel „Stadium IVA“ oder „UICC IV“." },
        choices: { stageChoices($0) },
        preselection: { context in
            guard let stored = context.primary.flatMap({ _ in context.diagnosis.stage }) else {
                if isStageIVUnknown(context) { return pick("stageIVUnknown") }
                return pick(nil, orUnknownIn: context, "findings.stage")
            }
            let card = stageChoices(context).first { $0.value == stored && $0.id != PathOption.saved }
            return pick(card?.id ?? PathOption.saved)
        },
        // Die gewählte Karte steht zusätzlich im Flow (gateAnswer): „IV, Unterstufe nicht bekannt“ ist im Profil
        // nicht von „Weiß nicht“ mit späterem „Metastasen: Ja“ zu unterscheiden.
        write: { input, context in
            guard let choice = input.choice else { return nil }
            var result: PathWrite
            switch choice {
            case PathOption.unknown:
                result = diagnosisWrite { $0.stage = nil }
            case PathOption.saved:
                result = PathWrite()
            case "stageIVUnknown":
                result = diagnosisWrite { draft in
                    draft.stage = nil
                    draft.setAnswer(.yes, for: ProfileStatusQuestion.metastatic.key)
                }
            default:
                guard let value = stageChoices(context).first(where: { $0.id == choice })?.value else { return nil }
                let impliesMetastatic = value.hasPrefix("IV")
                result = diagnosisWrite { draft in
                    draft.stage = value
                    // UICC-Stadium IV heißt M1: Metastasen werden übernommen (Hinweiskasten, Entscheidung P2).
                    if impliesMetastatic { draft.setAnswer(.yes, for: ProfileStatusQuestion.metastatic.key) }
                }
            }
            result.gateAnswer = choice
            return result
        },
        notice: { input, context in
            if let choice = input.choice, choice == "stageIVUnknown"
                || (stageChoices(context).first { $0.id == choice }?.value?.hasPrefix("IV") ?? false),
               context.status(ProfileStatusQuestion.metastatic.key) != true {
                return PathWording.Notices.stageIV
            }
            return unknownReplacesNotice(input, context, "findings.stage") { context in
                context.primary.flatMap { _ in context.diagnosis.stage }.map { "Stadium \($0)" }
            }
        },
        storedText: { context in
            if isStageIVUnknown(context) { return stageIVUnknownText }
            return context.primary.flatMap { _ in context.diagnosis.stage }.map { "Stadium \($0)" }
        },
        writesViaDiagnosisDraft: true,
        editorSection: .diagnosis
    )

    static let stageIVUnknownText = "Stadium IV (Unterstufe nicht bekannt)"

    /// Zuletzt „IV, Unterstufe nicht bekannt“ gewählt und das Profil passt noch dazu (kein Stadium, Metastasen ja)?
    static func isStageIVUnknown(_ context: PathContext) -> Bool {
        guard context.primary != nil, context.diagnosis.stage == nil else { return false }
        return context.gate("findings.stage") == "stageIVUnknown"
            && context.status(ProfileStatusQuestion.metastatic.key) == true
    }

    /// Gruppenkarten „Stadium I“ … „Stadium IV“ (Brust zusätzlich „Stadium 0“) und Unterstufen als Chips (`group`).
    /// Lunge: nur Unterstufen wählbar, dazu „IV, Unterstufe nicht bekannt“. Brust/andere: auch die Gruppe, wenn sie
    /// in der Liste steht.
    static func stageChoices(_ context: PathContext) -> [PathChoice] {
        guard let kind = context.diseaseKind else { return [unknownChoice()] }
        let options = ProfileStages.options(for: kind)
        let groups = kind == .breastCancer ? ["0", "I", "II", "III", "IV"] : ["I", "II", "III", "IV"]
        var choices: [PathChoice] = []
        for group in groups {
            let members = options.filter { stageGroup($0) == group }
            guard !members.isEmpty else { continue }
            let groupIsValue = kind != .lungCancer && members.contains(group)
            choices.append(PathChoice(id: "stage\(group)", title: "Stadium \(group)", pictogram: .stage,
                                      value: groupIsValue ? group : nil))
            for member in members where member != group || !groupIsValue {
                choices.append(PathChoice(id: "stage\(member)", title: member, value: member, isCompact: true,
                                          isFolded: true, group: "stage\(group)"))
            }
            if kind == .lungCancer && group == "IV" {
                choices.append(PathChoice(id: "stageIVUnknown", title: "IV, Unterstufe nicht bekannt", isCompact: true,
                                          isFolded: true, group: "stageIV"))
            }
        }
        if let stored = context.primary.flatMap({ _ in context.diagnosis.stage }), !options.contains(stored) {
            choices.append(PathChoice(id: PathOption.saved, title: PathWording.Answers.saved(stored), pictogram: .stage,
                                      value: stored))
        }
        choices.append(unknownChoice())
        return choices
    }

    /// Gruppe einer Stufe: „IIIA“ → „III“, „IA1“ → „I“, „0“ → „0“.
    static func stageGroup(_ value: String) -> String {
        if value == "0" { return "0" }
        let roman = value.prefix { "IV".contains($0) }
        return String(roman)
    }

    // MARK: Metastasen

    static let metastatic = PathQuestion(
        id: "findings.metastatic", station: .findings, shortLabel: "Metastasen",
        isApplicable: { $0.isSolid },
        hasStoredValue: { $0.status(ProfileStatusQuestion.metastatic.key) != nil },
        dependents: ["findings.sites", "findings.locallyAdvanced", "findings.unresectable"],
        title: { _ in "Hat sich der Krebs in andere Körperteile ausgebreitet?" },
        companion: { _ in "Viele Studien fragen danach." },
        hint: { _ in "z. B. Knochen, Leber – im Befund „Metastasen“" },
        choices: { context in
            yesNoChoices(yes: .spread, no: .local,
                         yesSubtitle: context.diagnosis.showsDerivedMetastaticAnswer
                            ? PathWording.Notices.derivedMetastatic : "an andere Stellen im Körper",
                         noSubtitle: "nur Ursprungsort oder nahe Lymphknoten",
                         unknownSubtitle: "Bleibt offen, später ergänzen")
        },
        preselection: { context in
            // Enthält das abgeleitete „Ja“ aus gespeicherten Orten (`showsDerivedMetastaticAnswer`).
            let answer = context.primary == nil ? ProfileAnswer.unknown
                : context.diagnosis.answer(for: ProfileStatusQuestion.metastatic.key)
            return pick(answer == .unknown ? nil : answer.rawValue, orUnknownIn: context, "findings.metastatic")
        },
        write: { input, _ in
            guard input.choice != nil else { return nil }
            return statusWrite(ProfileStatusQuestion.metastatic.key, profileAnswer(input.choice))
        },
        notice: { input, context in
            guard input.choice != nil else { return nil }
            var draft = context.diagnosis
            draft.setAnswer(profileAnswer(input.choice), for: ProfileStatusQuestion.metastatic.key)
            let names = draft.metastasisSitesDiscardedOnSave.map(\.name)
            if !names.isEmpty { return PathWording.Notices.sitesRemoved(names) }
            return unknownReplacesNotice(input, context, "findings.metastatic") {
                statusText($0.status(ProfileStatusQuestion.metastatic.key))
            }
        },
        storedText: { statusText($0.status(ProfileStatusQuestion.metastatic.key)) },
        writesViaDiagnosisDraft: true,
        editorSection: .diagnosis,
        forcesWrite: { $0.diagnosis.hasUnsavedAdjustments }
    )

    // MARK: Orte der Metastasen

    static let siteOptions: [String: String] = [
        "C79.5": "bone", "C78.7": "liver", "C78.0": "lung", "C78.2": "pleura", "C79.7": "adrenal",
        "C77.9": "lymphNodes", "C78.6": "peritoneum", "C79.2": "skin",
    ]

    static let sites = PathQuestion(
        id: "findings.sites", station: .findings, shortLabel: "Orte der Metastasen", form: .multiple,
        isApplicable: { $0.isSolid && $0.status(ProfileStatusQuestion.metastatic.key) == true },
        hasStoredValue: { context in ProfileMetastasisSite.all.contains(where: context.diagnosis.isSiteSelected) },
        title: { _ in "Wo wurden Metastasen gefunden?" },
        companion: { _ in "Manche Studien fragen nach bestimmten Orten." },
        hint: { _ in "Mehrere Antworten möglich. Nach dem Gehirn fragt die nächste Frage." },
        choices: { _ in
            ProfileMetastasisSite.all.map { site in
                PathChoice(id: siteOptions[site.code] ?? PathOption.camel(site.code), title: site.name, value: site.code,
                           isCompact: true)
            } + [unknownChoice("Weiß nicht genau", exclusive: true)]
        },
        preselection: { context in
            var input = PathInput()
            input.choices = Set(ProfileMetastasisSite.all.filter(context.diagnosis.isSiteSelected).compactMap { siteOptions[$0.code] })
            if input.choices.isEmpty, context.isAnswered("findings.sites") { input.choices = [PathOption.unknown] }
            return input
        },
        write: { input, _ in
            guard !input.choices.isEmpty else { return nil }
            let selected = Set(ProfileMetastasisSite.all.filter { input.choices.contains(siteOptions[$0.code] ?? "") }.map(\.code))
            return diagnosisWrite { draft in
                for site in ProfileMetastasisSite.all {
                    draft.setSite(site, selected: selected.contains(site.code))
                }
            }
        },
        notice: { input, context in
            guard !input.choices.isEmpty else { return nil }
            let dropped = ProfileMetastasisSite.all.filter {
                context.diagnosis.isSiteSelected($0) && !input.choices.contains(siteOptions[$0.code] ?? "")
            }
            return dropped.isEmpty ? nil : PathWording.Notices.savedSitesRemoved
        },
        storedText: { context in
            let names = ProfileMetastasisSite.all.filter(context.diagnosis.isSiteSelected).map(\.name)
            return names.isEmpty ? nil : names.joined(separator: ", ")
        },
        unknownTitle: "Weiß nicht genau",
        writesViaDiagnosisDraft: true,
        editorSection: .diagnosis
    )

    // MARK: Hirnmetastasen

    static let brain = PathQuestion(
        id: "findings.brain", station: .findings, shortLabel: "Hirnmetastasen",
        isApplicable: { $0.isSolid },
        hasStoredValue: { ProfileCodedQuestion.brainMetastases.answer(in: $0.profile) != .unknown },
        title: { _ in "Wurden Metastasen im Gehirn festgestellt?" },
        companion: { _ in "Viele Studien fragen danach – auch nach bereits behandelten Hirnmetastasen." },
        choices: { _ in yesNoChoices(yes: .brain, no: .no) },
        preselection: { context in
            let answer = ProfileCodedQuestion.brainMetastases.answer(in: context.profile)
            return pick(answer == .unknown ? nil : answer.rawValue, orUnknownIn: context, "findings.brain")
        },
        write: { input, _ in
            guard input.choice != nil else { return nil }
            let answer = profileAnswer(input.choice)
            return PathWrite(mutate: { ProfileCodedQuestion.brainMetastases.apply(answer, to: &$0) })
        },
        notice: { input, context in
            unknownReplacesNotice(input, context, "findings.brain") { context in
                let answer = ProfileCodedQuestion.brainMetastases.answer(in: context.profile)
                return answer == .unknown ? nil : answer.title
            }
        },
        storedText: { context in
            let answer = ProfileCodedQuestion.brainMetastases.answer(in: context.profile)
            return answer == .unknown ? nil : answer.title
        },
        editorSection: .exclusions
    )

    // MARK: Status-Fragen (lokal fortgeschritten, Operation, messbar, Wachstum)

    private static func statusQuestion(
        id: String, shortLabel: String, key: String, isApplicable: @escaping PathQuestion.Rule,
        title: String, companion: String, hint: String? = nil, choices: [PathChoice],
        invert: Bool = false
    ) -> PathQuestion {
        // invert: „Ja“ schreibt false (Operation möglich → nicht inoperabel)
        let card: @Sendable (Bool?) -> String? = { value in value.map { ($0 != invert) ? PathOption.yes : PathOption.no } }
        return PathQuestion(
            id: id, station: .findings, shortLabel: shortLabel,
            isApplicable: isApplicable,
            hasStoredValue: { $0.status(key) != nil },
            title: { _ in title },
            companion: { _ in companion },
            hint: { _ in hint },
            choices: { _ in choices },
            preselection: { context in pick(card(context.status(key)), orUnknownIn: context, id) },
            write: { input, _ in
                guard let choice = input.choice else { return nil }
                var answer = profileAnswer(choice)
                if invert, answer != .unknown { answer = answer == .yes ? .no : .yes }
                return statusWrite(key, answer)
            },
            notice: { input, context in
                unknownReplacesNotice(input, context, id) { PathQuestionCatalog.title(of: card($0.status(key)), in: choices) }
            },
            storedText: { PathQuestionCatalog.title(of: card($0.status(key)), in: choices) },
            writesViaDiagnosisDraft: true,
            editorSection: .diagnosis
        )
    }

    static let locallyAdvanced = statusQuestion(
        id: "findings.locallyAdvanced", shortLabel: "Lokal fortgeschritten", key: "locally_advanced",
        isApplicable: { $0.isSolid && $0.status(ProfileStatusQuestion.metastatic.key) != true },
        title: "Ist der Tumor in Nachbargewebe oder nahe Lymphknoten gewachsen?",
        companion: "Davon hängt ab, welche Studien in Frage kommen.",
        hint: "Im Arztbrief: „lokal fortgeschritten“",
        choices: yesNoChoices()
    )

    static let unresectable = statusQuestion(
        id: "findings.unresectable", shortLabel: "Operation möglich", key: "unresectable",
        isApplicable: { $0.isSolid && $0.status(ProfileStatusQuestion.metastatic.key) != true },
        title: "Kann der Tumor operiert werden?",
        companion: "Manche Studien sind für Menschen vor einer Operation, andere für Menschen, bei denen keine Operation möglich ist.",
        choices: yesNoChoices(yesTitle: "Ja, eine Operation ist möglich", noTitle: "Nein, nicht operabel"),
        invert: true
    )

    static let measurable = statusQuestion(
        id: "findings.measurable", shortLabel: "Messbare Herde", key: "measurable_disease",
        isApplicable: { $0.isSolid },
        title: "Gibt es Tumorherde, die man in Bildern messen kann?",
        companion: "Viele Studien fragen danach.",
        hint: "Im Arztbrief oft „messbar nach RECIST“",
        choices: yesNoChoices(yes: .ruler)
    )

    static let progressive = statusQuestion(
        id: "findings.progressive", shortLabel: "Zuletzt gewachsen", key: "progressive",
        isApplicable: { $0.isSolid && $0.status("newly_diagnosed") != true },
        title: "Ist die Erkrankung zuletzt gewachsen?",
        companion: "Manche Studien fragen nach dem Verlauf seit der letzten Behandlung.",
        hint: "z. B. größer oder mit neuen Herden in der letzten Untersuchung",
        choices: yesNoChoices(yes: .spread, no: .local)
    )

    // MARK: Biomarker-Weichen

    private static func testedGate(id: String, shortLabel: String, isApplicable: @escaping PathQuestion.Rule,
                                   title: String, hint: String, companion: String) -> PathQuestion {
        let choices = yesNoChoices(yes: .dna, no: .no)
        let hasMarker: PathQuestion.Rule = { context in context.guidedMarkers.contains { context.hasBiomarker($0.marker) } }
        return PathQuestion(
            id: id, station: .findings, shortLabel: shortLabel,
            isApplicable: isApplicable,
            hasStoredValue: hasMarker,
            dependents: allGuidedMarkers.map { markerQuestionID($0.marker) },
            title: { _ in title },
            companion: { _ in companion },
            hint: { _ in hint },
            choices: { _ in choices },
            preselection: { context in
                pick(context.gate(id) ?? (hasMarker(context) ? PathOption.yes : nil))
            },
            write: { input, _ in input.choice.map { PathWrite(gateAnswer: $0) } },
            storedText: { context in
                PathQuestionCatalog.title(of: context.gate(id) ?? (hasMarker(context) ? PathOption.yes : nil), in: choices)
            },
            editorSection: .biomarkers
        )
    }

    static let molecularTested = testedGate(
        id: "findings.molecularTested", shortLabel: "Biomarker-Test",
        isApplicable: { [.lungCancer, .breastCancer].contains($0.diseaseKind) },
        title: "Wurde Ihr Tumor auf Biomarker untersucht?",
        hint: "z. B. EGFR oder HER2 – steht im Befund der Molekularpathologie",
        companion: "Viele Studien richten sich nach Biomarkern."
    )

    static let geneTested = testedGate(
        id: "findings.geneTested", shortLabel: "ALS-Gentest",
        isApplicable: { $0.diseaseKind == .als },
        title: "Wurde ein ALS-Gentest gemacht?",
        hint: "z. B. SOD1 oder C9orf72",
        companion: "Manche ALS-Studien richten sich nach Genveränderungen."
    )

    // MARK: Geführte Marker

    static func markerQuestion(_ marker: ProfileGuidedMarker) -> PathQuestion {
        let id = markerQuestionID(marker.marker)
        let markerKind: ProfileDiseaseKind? = ProfileDiseaseKind.allCases.first { kind in
            ProfileBiomarkerCatalog.guidedMarkers(for: kind).contains { $0.marker == marker.marker }
        }
        let gateID = markerKind == .als ? "findings.geneTested" : "findings.molecularTested"
        let choices = marker.choices.map { PathChoice(id: $0.id, title: $0.title, value: $0.id, isCompact: true) }
            + [unknownChoice("Nicht getestet oder weiß nicht")]
        let state: @Sendable (PathContext) -> ProfileGuidedMarkerState = { context in
            ProfileBiomarkerDraft(profile: context.profile).state(for: marker)
        }
        let storedText: @Sendable (PathContext) -> String? = { context in
            let current = state(context)
            guard let choice = marker.choice(id: current.choiceID) else { return nil }
            if let value = current.value { return "\(choice.title) · \(ProfileNumbers.display(value)) %" }
            let variant = current.variantText.trimmingCharacters(in: .whitespaces)
            return variant.isEmpty ? choice.title : "\(choice.title) · \(variant)"
        }
        return PathQuestion(
            id: id, station: .findings, shortLabel: marker.title,
            isApplicable: { context in
                context.diseaseKind == markerKind && (context.gate(gateID) == PathOption.yes || context.hasBiomarker(marker.marker))
            },
            hasStoredValue: { $0.hasBiomarker(marker.marker) },
            title: { _ in "Was steht zu \(marker.title) im Befund?" },
            companion: { _ in
                switch markerKind {
                case .lungCancer?: "Viele Lungenkrebs-Studien fragen danach."
                case .breastCancer?: "Viele Brustkrebs-Studien fragen danach."
                default: "Manche ALS-Studien fragen danach."
                }
            },
            hint: { _ in marker.help },
            choices: { _ in choices },
            preselection: { context in
                let current = state(context)
                guard let choiceID = current.choiceID else {
                    return context.hasBiomarker(marker.marker) ? PathInput() : pick(nil, orUnknownIn: context, id)
                }
                var input = pick(choiceID)
                input.number = current.value
                input.text = current.variantText
                return input
            },
            write: { input, _ in
                guard let choiceID = input.choice else { return nil }
                var newState = ProfileGuidedMarkerState()
                if choiceID != PathOption.unknown {
                    guard let choice = marker.choice(id: choiceID) else { return nil }
                    switch choice.detail {
                    case .percentDeterminesResult:
                        guard input.numberIsValid, let value = input.number else { return nil }
                        newState = ProfileGuidedMarkerState(choiceID: choiceID, value: value)
                    case .optionalPercent:
                        guard input.numberIsValid else { return nil }
                        newState = ProfileGuidedMarkerState(choiceID: choiceID, value: input.number)
                    case .variantText:
                        newState = ProfileGuidedMarkerState(choiceID: choiceID, variantText: input.text)
                    case .none:
                        newState = ProfileGuidedMarkerState(choiceID: choiceID)
                    }
                }
                let finalState = newState
                return PathWrite(mutate: { profile in
                    var draft = ProfileBiomarkerDraft(profile: profile)
                    draft.setState(finalState, for: marker)
                    draft.apply(to: &profile)
                })
            },
            notice: { input, context in
                guard input.choice == PathOption.unknown, state(context).choiceID != nil else { return nil }
                return PathWording.Notices.markerRemoved
            },
            mixedState: { context in
                guard context.hasBiomarker(marker.marker), state(context).choiceID == nil else { return nil }
                let stored = context.profile.biomarkers.first {
                    Terminology.normalizeMarker($0.marker) == Terminology.normalizeMarker(marker.marker)
                }
                let result = stored.map { ProfileBiomarkerCatalog.resultTitle($0.result) } ?? ""
                return "\(marker.title): \(result)"
            },
            storedText: storedText,
            unknownTitle: "Nicht getestet oder weiß nicht",
            editorSection: .biomarkers
        )
    }

    /// Detail eines Markers (Prozentwert oder Freitext) zur Options-ID.
    static func markerDetail(questionID: String, choice: String?) -> ProfileMarkerChoice.Detail {
        guard let marker = allGuidedMarkers.first(where: { markerQuestionID($0.marker) == questionID }),
              let option = marker.choice(id: choice) else { return .none }
        return option.detail
    }

    // MARK: Laborwerte

    static let labs = PathQuestion(
        id: "findings.labs", station: .findings, shortLabel: "Laborwerte", form: .list,
        isApplicable: { $0.diseaseKind != nil },
        hasStoredValue: { !$0.profile.observations.isEmpty },
        title: { _ in "Haben Sie Werte aus Ihrem letzten Befund?" },
        companion: { _ in "Studien prüfen oft einzelne Laborwerte." },
        hint: { _ in "Werte, die älter als 6 Monate sind, berücksichtigt die App nicht." },
        choices: { _ in [unknownChoice("Keine Werte zur Hand")] },
        preselection: { context in
            var input = PathInput()
            input.labs = ProfileLabsDraft(profile: context.profile)
            return input
        },
        write: { input, context in
            guard let draft = input.labs else { return PathWrite() }
            guard draft.entries.allSatisfy({ $0.value != nil }) else { return nil }
            var changed = context.profile
            draft.apply(to: &changed)
            guard changed != context.profile else { return PathWrite() }
            return PathWrite(mutate: { draft.apply(to: &$0) })
        },
        storedText: { context in
            context.profile.observations.isEmpty ? nil : PathWording.Answers.values(context.profile.observations.count)
        },
        unknownTitle: "Keine Werte zur Hand",
        editorSection: .labs
    )

    /// Pflichtwerte der Erkrankung (`ProfileOverviewSummary.requiredLabKeys`).
    static func requiredLabKeys(_ context: PathContext) -> [String] {
        ProfileOverviewSummary(profile: context.profile, placeName: context.placeName).requiredLabKeys
    }

    // MARK: ECOG

    static let ecogChoices: [PathChoice] = [
        PathChoice(id: "ecog0", title: "Voll aktiv", subtitle: "ECOG 0 · keine Einschränkungen im Alltag", pictogram: .shoeRun),
        PathChoice(id: "ecog1", title: "Leichte Arbeit geht", subtitle: "ECOG 1 · Anstrengendes nicht mehr", pictogram: .shoeWalk),
        PathChoice(id: "ecog2", title: "Selbstversorgung geht",
                   subtitle: "ECOG 2 · Arbeiten nicht; mehr als den halben Tag auf den Beinen", pictogram: .house),
        PathChoice(id: "ecog3", title: "Oft im Bett oder Sessel",
                   subtitle: "ECOG 3 · mehr als den halben Tag; Selbstversorgung eingeschränkt", pictogram: .armchair),
        PathChoice(id: "ecog4", title: "Ganz auf Hilfe angewiesen", subtitle: "ECOG 4 · an Bett oder Sessel gebunden",
                   pictogram: .bed),
        unknownChoice(),
    ]

    static let ecog = PathQuestion(
        id: "findings.ecog", station: .findings, shortLabel: "Alltag (ECOG)",
        isApplicable: { [.solidTumor, .hematologic].contains($0.tumorKind) },
        hasStoredValue: { ProfileScores.latest(ProfilePerformanceDraft.scale, in: $0.profile) != nil },
        title: { _ in "Wie sehr schränkt die Erkrankung Ihren Alltag ein?" },
        companion: { _ in "Fast alle Krebsstudien fragen danach. Im Arztbrief steht dafür oft „ECOG“." },
        choices: { _ in ecogChoices },
        preselection: { context in
            pick(ProfilePerformanceDraft(profile: context.profile).ecog.map { "ecog\($0)" }, orUnknownIn: context, "findings.ecog")
        },
        write: { input, _ in
            guard let choice = input.choice else { return nil }
            let value = choice == PathOption.unknown ? nil : Int(choice.dropFirst(4))
            if choice != PathOption.unknown, value == nil { return nil }
            return PathWrite(mutate: { profile in
                var draft = ProfilePerformanceDraft(profile: profile)
                draft.setECOG(value)
                draft.apply(to: &profile)
            })
        },
        notice: { input, context in
            unknownReplacesNotice(input, context, "findings.ecog") { ecogText($0) }
        },
        storedText: { ecogText($0) },
        editorSection: .performance
    )

    static func ecogText(_ context: PathContext) -> String? {
        guard let value = ProfilePerformanceDraft(profile: context.profile).ecog else { return nil }
        return ecogChoices.first { $0.id == "ecog\(value)" }.map { "\($0.title) (ECOG \(value))" } ?? "ECOG \(value)"
    }

    // MARK: ALSFRS-R

    static let alsfrsRange: ClosedRange<Double> = 0...48

    static let alsfrs = PathQuestion(
        id: "findings.alsfrs", station: .findings, shortLabel: "ALSFRS-R",
        isApplicable: { $0.diseaseKind == .als },
        hasStoredValue: { ProfileScores.latest(ProfileDiagnosisDraft.alsfrsScale, in: $0.profile) != nil },
        title: { _ in "Wie hoch ist Ihr ALSFRS-R-Wert?" },
        companion: { _ in "Ihre ALS-Ambulanz kennt den Wert. Er liegt zwischen 0 und 48." },
        choices: { _ in
            [PathChoice(id: PathOption.value, title: "Wert eingeben", pictogram: .numberCard), unknownChoice()]
        },
        preselection: { context in
            guard let score = ProfileScores.latest(ProfileDiagnosisDraft.alsfrsScale, in: context.profile) else {
                return pick(nil, orUnknownIn: context, "findings.alsfrs")
            }
            var input = pick(PathOption.value)
            input.number = Double(Int(score.value.rounded()))
            input.date = score.date.flatMap(monthYear)
            return input
        },
        write: { input, context in
            switch input.choice {
            case PathOption.value?:
                guard input.numberIsValid, let number = input.number, alsfrsRange.contains(number) else { return nil }
                let score = ProfileScores.latest(ProfileDiagnosisDraft.alsfrsScale, in: context.profile)
                let value = Int(number.rounded())
                let storedValue = score.map { Int($0.value.rounded()) }
                let storedMonth = score?.date.flatMap(monthYear)
                // Datum nur bei neuem/geändertem Wert oder geändertem Monat/Jahr (R10, R17).
                guard value != storedValue || input.date != storedMonth else { return PathWrite() }
                let date = input.date
                return diagnosisWrite { draft in
                    draft.setALSFRS(value)
                    if let date { draft.alsfrsDate = date }
                }
            case PathOption.unknown?:
                return diagnosisWrite { draft in
                    draft.setALSFRS(nil)
                    draft.alsfrsDate = nil
                }
            default:
                return nil
            }
        },
        notice: { input, context in
            unknownReplacesNotice(input, context, "findings.alsfrs") { alsfrsText($0) }
        },
        storedText: { alsfrsText($0) },
        writesViaDiagnosisDraft: true,
        editorSection: .diagnosis
    )

    static func alsfrsText(_ context: PathContext) -> String? {
        guard let score = ProfileScores.latest(ProfileDiagnosisDraft.alsfrsScale, in: context.profile) else { return nil }
        let value = ProfileNumbers.display(score.value)
        guard let date = score.date else { return value }
        return "\(value) · Stand \(ProfileDates.display(monthYear(date) ?? date))"
    }
}
