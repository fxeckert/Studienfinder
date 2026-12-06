//  PathQuestionCatalog+AboutYou.swift
//  Studienfinder
//
//  Station 1 „Über Sie“ (Bauplan 5.4): Geburtsdatum, Geschlecht, Schwangerschaft/Stillzeit, Schwangerschaft möglich.
//  Frau oder ohne Angabe 4 Fragen, Mann 2.

import Foundation
import StudienfinderCore

extension PathQuestionCatalog {
    static let aboutYou: [PathQuestion] = [birth, sex, pregnancy, childbearing]

    // MARK: Geburtsdatum

    static let birth = PathQuestion(
        id: "about.birth", station: .aboutYou, shortLabel: "Geburtsdatum",
        isApplicable: { _ in true },
        hasStoredValue: { $0.profile.birthDate != nil },
        title: { _ in "Wann sind Sie geboren?" },
        companion: { _ in "Viele Studien haben Altersgrenzen." },
        choices: { context in
            var choices = [PathChoice(id: PathOption.date, title: "Datum wählen", pictogram: .calendar)]
            if let stored = context.profile.birthDate, ProfileDates.isPartial(stored) {
                choices.append(PathChoice(id: PathOption.saved, title: PathWording.Answers.saved(ProfileDates.display(stored)),
                                          pictogram: .calendarCheck))
            }
            choices.append(unknownChoice(PathWording.Answers.notSaying, pictogram: .personNeutral))
            return choices
        },
        preselection: { context in
            guard let stored = context.profile.birthDate else {
                return pick(nil, orUnknownIn: context, "about.birth")
            }
            var input = pick(ProfileDates.isPartial(stored) ? PathOption.saved : PathOption.date)
            input.date = ProfileDates.isPartial(stored) ? nil : stored
            return input
        },
        write: { input, _ in
            switch input.choice {
            case PathOption.date?:
                guard let date = input.date else { return nil }
                return PathWrite(mutate: { profile in
                    var draft = ProfileBasicsDraft(profile: profile)
                    draft.birthDate = date
                    draft.apply(to: &profile)
                })
            case PathOption.saved?:
                return PathWrite()
            case PathOption.unknown?:
                return PathWrite(mutate: { profile in
                    var draft = ProfileBasicsDraft(profile: profile)
                    draft.birthDate = nil
                    draft.apply(to: &profile)
                })
            default:
                return nil
            }
        },
        notice: { input, context in
            unknownReplacesNotice(input, context, "about.birth") { $0.profile.birthDate.map(ProfileDates.display) }
        },
        storedText: { $0.profile.birthDate.map(ProfileDates.display) },
        unknownTitle: PathWording.Answers.notSaying,
        editorSection: .basics
    )

    // MARK: Geschlecht

    static let sex = PathQuestion(
        id: "about.sex", station: .aboutYou, shortLabel: "Geschlecht",
        isApplicable: { _ in true },
        hasStoredValue: { $0.profile.sex != nil },
        dependents: ["about.pregnancy", "about.childbearing"],
        title: { _ in "Welches biologische Geschlecht haben Sie?" },
        companion: { _ in "Manche Studien sind nur für Frauen oder nur für Männer." },
        choices: { context in
            var choices = [
                PathChoice(id: "female", title: "Weiblich", pictogram: .personA),
                PathChoice(id: "male", title: "Männlich", pictogram: .personB),
            ]
            if let stored = context.profile.sex, stored != "female", stored != "male" {
                choices.append(PathChoice(id: PathOption.saved, title: PathWording.Answers.saved(stored), pictogram: .personNeutral))
            }
            choices.append(unknownChoice(PathWording.Answers.notSaying, pictogram: .personNeutral))
            return choices
        },
        preselection: { context in
            switch context.profile.sex {
            case "female"?: pick("female")
            case "male"?: pick("male")
            case .some: pick(PathOption.saved)
            case nil: pick(nil, orUnknownIn: context, "about.sex")
            }
        },
        write: { input, _ in
            let value: String?
            switch input.choice {
            case "female"?: value = "female"
            case "male"?: value = "male"
            case PathOption.saved?: return PathWrite()
            case PathOption.unknown?: value = nil
            default: return nil
            }
            return PathWrite(mutate: { profile in
                var draft = ProfileBasicsDraft(profile: profile)
                draft.sex = value
                draft.apply(to: &profile)
            })
        },
        notice: { input, context in
            unknownReplacesNotice(input, context, "about.sex") { $0.profile.sex.map(sexTitle) }
        },
        storedText: { $0.profile.sex.map(sexTitle) },
        unknownTitle: PathWording.Answers.notSaying,
        editorSection: .basics
    )

    static func sexTitle(_ value: String) -> String {
        switch value {
        case "female": "Weiblich"
        case "male": "Männlich"
        default: value
        }
    }

    // MARK: Schwangerschaft und Stillzeit

    static let pregnancy = PathQuestion(
        id: "about.pregnancy", station: .aboutYou, shortLabel: "Schwangerschaft und Stillzeit",
        isApplicable: { $0.profile.sex != "male" },
        hasStoredValue: { $0.profile.reproductive.pregnant != nil || $0.profile.reproductive.breastfeeding != nil },
        title: { _ in "Sind Sie derzeit schwanger oder stillen Sie?" },
        companion: { _ in "Viele Studien schließen eine Schwangerschaft aus." },
        choices: { _ in
            [
                PathChoice(id: PathOption.no, title: "Nein, beides nicht", pictogram: .circleEmpty),
                PathChoice(id: "pregnant", title: "Ich bin schwanger", pictogram: .circleDot),
                PathChoice(id: "breastfeeding", title: "Ich stille", pictogram: .drop),
                unknownChoice(),
            ]
        },
        preselection: { context in
            // R6: Ein Mischstand wählt keine Karte vor (auch nicht „Weiß nicht“).
            if pregnancyMixedState(context) != nil { return PathInput() }
            return pick(pregnancyCard(context), orUnknownIn: context, "about.pregnancy")
        },
        write: { input, _ in
            let change: @Sendable (inout ProfileExclusionsDraft) -> Void
            // Die Karten schließen sich aus: Ein vorher gespeichertes „Ja“ der anderen Angabe wird zu „keine Angabe“
            // (kein ungefragtes „Nein“).
            switch input.choice {
            case PathOption.no?: change = { $0.pregnant = .no; $0.breastfeeding = .no }
            case "pregnant"?:
                change = { draft in
                    draft.pregnant = .yes
                    if draft.breastfeeding == .yes { draft.breastfeeding = .unknown }
                }
            case "breastfeeding"?:
                change = { draft in
                    draft.breastfeeding = .yes
                    if draft.pregnant == .yes { draft.pregnant = .unknown }
                }
            case PathOption.unknown?: change = { $0.pregnant = .unknown; $0.breastfeeding = .unknown }
            default: return nil
            }
            return PathWrite(mutate: { profile in
                var draft = ProfileExclusionsDraft(profile: profile)
                change(&draft)
                draft.apply(to: &profile)
            })
        },
        notice: { input, context in
            unknownReplacesNotice(input, context, "about.pregnancy") { pregnancyText($0) }
        },
        mixedState: { pregnancyMixedState($0) },
        storedText: { pregnancyText($0) },
        editorSection: .exclusions
    )

    /// Karte zum gespeicherten Stand; nil bei (nil, nil) und bei Mischständen.
    static func pregnancyCard(_ context: PathContext) -> String? {
        let pregnant = context.profile.reproductive.pregnant
        let breastfeeding = context.profile.reproductive.breastfeeding
        switch (pregnant, breastfeeding) {
        case (false?, false?): return PathOption.no
        case (true?, let other) where other != true: return "pregnant"
        case (let other, true?) where other != true: return "breastfeeding"
        default: return nil
        }
    }

    /// Mischstand (R6): gespeicherte Werte, die keine Karte abbildet, z. B. (ja, ja) oder (nein, keine Angabe).
    static func pregnancyMixedState(_ context: PathContext) -> String? {
        guard pregnancyCard(context) == nil, context.profile.reproductive.pregnant != nil
                || context.profile.reproductive.breastfeeding != nil else { return nil }
        return pregnancySummary(context)
    }

    static func pregnancyText(_ context: PathContext) -> String? {
        switch pregnancyCard(context) {
        case PathOption.no?: "Nein, beides nicht"
        case "pregnant"?: "Ich bin schwanger"
        case "breastfeeding"?: "Ich stille"
        default: context.profile.reproductive.pregnant == nil && context.profile.reproductive.breastfeeding == nil
            ? nil : pregnancySummary(context)
        }
    }

    private static func pregnancySummary(_ context: PathContext) -> String {
        "Schwanger: \(ProfileAnswer(context.profile.reproductive.pregnant).title) · "
            + "Stillend: \(ProfileAnswer(context.profile.reproductive.breastfeeding).title)"
    }

    // MARK: Schwangerschaft möglich

    static let childbearing = PathQuestion(
        id: "about.childbearing", station: .aboutYou, shortLabel: "Schwangerschaft möglich",
        isApplicable: { $0.profile.sex != "male" },
        hasStoredValue: { $0.profile.reproductive.childbearingPotential != nil },
        title: { _ in "Könnten Sie derzeit schwanger werden?" },
        companion: { _ in "Dann verlangen Studien oft eine sichere Verhütung." },
        choices: { _ in childbearingChoices },
        preselection: { context in pick(childbearingCard(context), orUnknownIn: context, "about.childbearing") },
        write: { input, context in
            // „Wechseljahre“ stammt nur aus dieser Frage, ebenso das „Nein“ dazu bei „Ja, das ist möglich“. Beim Wechsel
            // auf „Anderer Grund“ oder „Weiß nicht“ wird es zu „keine Angabe“: Auch nach einer Operation kann eine
            // Person nach den Wechseljahren sein, ein erfundenes „Nein“ würde Kriterien endgültig verneinen.
            let card = childbearingCard(context)
            let resetsPostmenopausal = card == PathOption.yes || card == "postmenopausal"
            let change: @Sendable (inout ProfileReproductiveDraft) -> Void
            switch input.choice {
            case PathOption.yes?: change = { $0.childbearingPotential = .yes; $0.postmenopausal = .no }
            case "postmenopausal"?: change = { $0.childbearingPotential = .no; $0.postmenopausal = .yes }
            case "otherReason"?:
                change = { draft in
                    draft.childbearingPotential = .no
                    if resetsPostmenopausal { draft.postmenopausal = .unknown }
                }
            case PathOption.unknown?:
                change = { draft in
                    draft.childbearingPotential = .unknown
                    if resetsPostmenopausal { draft.postmenopausal = .unknown }
                }
            default: return nil
            }
            return PathWrite(mutate: { profile in
                var draft = ProfileReproductiveDraft(profile: profile)
                change(&draft)
                draft.apply(to: &profile)
            })
        },
        notice: { input, context in
            unknownReplacesNotice(input, context, "about.childbearing") { context in
                title(of: childbearingCard(context), in: childbearingChoices)
            }
        },
        storedText: { context in title(of: childbearingCard(context), in: childbearingChoices) },
        editorSection: .reproductive
    )

    static let childbearingChoices: [PathChoice] = [
        PathChoice(id: PathOption.yes, title: "Ja, das ist möglich", pictogram: .moon),
        PathChoice(id: "postmenopausal", title: "Nein, die Wechseljahre liegen hinter mir",
                   subtitle: "seit mindestens 12 Monaten keine Regelblutung", pictogram: .calendarCheck),
        PathChoice(id: "otherReason", title: "Nein, aus einem anderen Grund", subtitle: "z. B. nach einer Operation",
                   pictogram: .shield),
        unknownChoice(),
    ]

    static func childbearingCard(_ context: PathContext) -> String? {
        switch (context.profile.reproductive.childbearingPotential, context.profile.reproductive.postmenopausal) {
        case (true?, _): PathOption.yes
        case (false?, true?): "postmenopausal"
        case (false?, _): "otherReason"
        default: nil
        }
    }
}
