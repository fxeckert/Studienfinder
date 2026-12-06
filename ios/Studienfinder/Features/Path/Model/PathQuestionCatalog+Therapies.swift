//  PathQuestionCatalog+Therapies.swift
//  Studienfinder
//
//  Station 4 „Therapien“ (Bauplan 5.4), gesperrt ohne Grunderkrankung: Weiche „Behandelt“, Liste der Behandlungen,
//  ALS-Medikamente, regelmäßige Medikamente, Vollständigkeit der Behandlungen. Station 5 „Wohnort“.

import Foundation
import StudienfinderCore

extension PathQuestionCatalog {
    static let therapies: [PathQuestion] = [treated, therapyList, alsMeds, comedication, therapiesComplete]
    static let home: [PathQuestion] = [place]

    // MARK: Behandelt (Weiche)

    static let treatedChoices: [PathChoice] = [
        PathChoice(id: PathOption.yes, title: PathWording.Answers.yes, pictogram: .pill),
        PathChoice(id: PathOption.no, title: "Nein, noch nicht", pictogram: .circleEmpty),
        unknownChoice(),
    ]

    static let treated = PathQuestion(
        id: "therapies.treated", station: .therapies, shortLabel: "Behandelt",
        isApplicable: { _ in true },
        hasStoredValue: { !treatmentLines($0.profile).isEmpty },
        dependents: ["therapies.list"],
        title: { _ in "Wurde Ihre Erkrankung schon behandelt?" },
        companion: { _ in "Viele Studien fragen nach Vorbehandlungen." },
        hint: { _ in "Auch eine Operation oder Bestrahlung zählt." },
        choices: { _ in treatedChoices },
        preselection: { context in
            pick(context.gate("therapies.treated") ?? (treatmentLines(context.profile).isEmpty ? nil : PathOption.yes))
        },
        // Schreibt keine Profildaten; „Nein“ löscht nie eine gespeicherte Behandlung.
        write: { input, _ in input.choice.map { PathWrite(gateAnswer: $0) } },
        storedText: { context in
            title(of: context.gate("therapies.treated") ?? (treatmentLines(context.profile).isEmpty ? nil : PathOption.yes),
                  in: treatedChoices)
        },
        editorSection: .therapies
    )

    // MARK: Behandlungen

    static let therapyList = PathQuestion(
        id: "therapies.list", station: .therapies, shortLabel: "Behandlungen", form: .list,
        // Anwendbar auch mit nur regelmäßigen Medikamenten, damit sie hier bearbeitbar bleiben.
        isApplicable: { $0.gate("therapies.treated") == PathOption.yes || !$0.profile.therapies.isEmpty },
        hasStoredValue: { !treatmentLines($0.profile).isEmpty },
        title: { _ in "Welche Behandlungen hatten oder haben Sie?" },
        companion: { _ in "Tragen Sie jede Behandlung einzeln ein – das steht meist im Arztbrief." },
        preselection: { _ in PathInput() },
        // „Weiter“ ist immer aktiv; jede Behandlung wird schon mit „Behandlung speichern“ gesichert.
        write: { _, _ in PathWrite() },
        storedText: { context in
            let lines = treatmentLines(context.profile)
            return lines.isEmpty ? nil : PathWording.Answers.treatments(lines.count)
        },
        editorSection: .therapies
    )

    /// Behandlungen ohne die reinen Einträge aus „Regelmäßige Medikamente“ (Klassen nur aus `comedicationClasses`).
    /// Eine Zeile ohne Klasse (nur Wirkstoff oder Bezeichnung) zählt als Behandlung, ebenso ALS-Medikamente und
    /// Behandlungen nicht-onkologischer Erkrankungen.
    static func treatmentLines(_ profile: Profile) -> [ProfileTherapy] {
        let comedication = Set(comedicationClasses.map(\.key))
        return profile.therapies.filter { therapy in
            therapy.therapyClasses.isEmpty || !Set(therapy.therapyClasses).isSubset(of: comedication)
        }
    }

    /// Neue Behandlung anhängen (Schreibblock von „Behandlung speichern“).
    static func appendTherapy(_ line: ProfileTherapyLine) -> @Sendable (inout Profile) -> Void {
        // Nur die neue Zeile ergänzen; die übrigen Einträge bleiben wörtlich erhalten.
        { profile in
            guard !line.isEmpty else { return }
            profile.therapies.append(line.makeTherapy())
        }
    }

    /// Gespeicherte Behandlung ersetzen oder (line == nil) entfernen. Index aus der Reihenfolge im Profil.
    static func replaceTherapy(at index: Int, original: ProfileTherapy, with line: ProfileTherapyLine?)
        -> @Sendable (inout Profile) -> Void {
        { profile in
            guard profile.therapies.indices.contains(index), profile.therapies[index] == original else { return }
            if let line, !line.isEmpty {
                profile.therapies[index] = line.makeTherapy()
            } else {
                profile.therapies.remove(at: index)
            }
        }
    }

    // MARK: ALS-Medikamente

    static let alsMedicationOptions: [(inn: String, option: String, title: String)] = [
        ("riluzole", "riluzole", "Riluzol"), ("edaravone", "edaravone", "Edaravon"),
    ]

    static let alsMeds = PathQuestion(
        id: "therapies.alsMeds", station: .therapies, shortLabel: "ALS-Medikamente", form: .multiple,
        isApplicable: { $0.diseaseKind == .als },
        hasStoredValue: { !$0.diagnosis.alsMedicationsPresent.isEmpty },
        title: { _ in "Nehmen Sie Riluzol oder Edaravon?" },
        companion: { _ in "ALS-Studien fragen oft danach." },
        choices: { context in
            let present = context.diagnosis.alsMedicationsPresent
            return alsMedicationOptions.map { medication in
                let isPresent = present.contains(medication.inn)
                return PathChoice(id: medication.option, title: medication.title,
                                  subtitle: isPresent ? PathWording.Lists.alreadyInTherapies : nil, pictogram: .pill,
                                  value: medication.inn, isEnabled: !isPresent)
            } + [
                PathChoice(id: PathOption.none, title: "Keines davon", pictogram: .circleEmpty, isExclusive: true,
                           isEnabled: present.isEmpty),
                unknownChoice(exclusive: true),
            ]
        },
        preselection: { context in
            var input = PathInput()
            input.choices = Set(alsMedicationOptions.filter { context.diagnosis.alsMedicationsPresent.contains($0.inn) }.map(\.option))
            return input
        },
        write: { input, context in
            guard !input.choices.isEmpty else { return nil }
            let toAdd = Set(alsMedicationOptions.filter {
                input.choices.contains($0.option) && !context.diagnosis.alsMedicationsPresent.contains($0.inn)
            }.map(\.inn))
            guard !toAdd.isEmpty else { return PathWrite() }
            // Ergänzt nur (ProfileDiagnosisDraft.apply); Entfernen geschieht unter „Alle Angaben“.
            return diagnosisWrite { $0.alsMedicationsToAdd = toAdd }
        },
        storedText: { context in
            let names = alsMedicationOptions.filter { context.diagnosis.alsMedicationsPresent.contains($0.inn) }.map(\.title)
            return names.isEmpty ? nil : names.joined(separator: ", ")
        },
        writesViaDiagnosisDraft: true,
        editorSection: .therapies
    )

    // MARK: Regelmäßige Medikamente

    static let comedicationClasses: [(key: String, title: String, subtitle: String)] = [
        ("anticoagulants", "Blutverdünner", "Gerinnungshemmer, z. B. Apixaban oder Phenprocoumon"),
        ("systemic_corticosteroids", "Kortison", "als Tabletten oder Infusion"),
        ("immunosuppressants", "Immunsuppressiva", "z. B. nach einer Organtransplantation"),
    ]

    /// Klassen mit einer laufenden Behandlung.
    static func ongoingClasses(_ profile: Profile) -> Set<String> {
        Set(profile.therapies.filter { $0.endDate == nil }.flatMap(\.therapyClasses))
    }

    static let comedication = PathQuestion(
        id: "therapies.comedication", station: .therapies, shortLabel: "Regelmäßige Medikamente", form: .multiple,
        isApplicable: { _ in true },
        hasStoredValue: { context in
            let ongoing = ongoingClasses(context.profile)
            return comedicationClasses.contains { ongoing.contains($0.key) }
        },
        title: { _ in "Nehmen Sie eines dieser Medikamente regelmäßig?" },
        companion: { _ in "Manche Studien schließen diese Medikamente aus." },
        choices: { context in
            let ongoing = ongoingClasses(context.profile)
            let hasSaved = comedicationClasses.contains { ongoing.contains($0.key) }
            return comedicationClasses.map { item in
                let isSaved = ongoing.contains(item.key)
                return PathChoice(id: PathOption.camel(item.key), title: item.title,
                                  subtitle: isSaved ? PathWording.Lists.removeInAllDetails : item.subtitle,
                                  pictogram: .pill, value: item.key, isEnabled: !isSaved)
            } + [
                PathChoice(id: PathOption.none, title: "Keines davon", pictogram: .circleEmpty, isExclusive: true,
                           isEnabled: !hasSaved),
                unknownChoice(exclusive: true),
            ]
        },
        preselection: { context in
            var input = PathInput()
            let ongoing = ongoingClasses(context.profile)
            input.choices = Set(comedicationClasses.filter { ongoing.contains($0.key) }.map { PathOption.camel($0.key) })
            return input
        },
        write: { input, context in
            guard !input.choices.isEmpty else { return nil }
            let ongoing = ongoingClasses(context.profile)
            let newClasses = comedicationClasses.filter {
                input.choices.contains(PathOption.camel($0.key)) && !ongoing.contains($0.key)
            }.map(\.key)
            guard !newClasses.isEmpty else { return PathWrite() }
            return PathWrite(mutate: { profile in
                let running = ongoingClasses(profile)
                for key in newClasses where !running.contains(key) {
                    var line = ProfileTherapyLine()
                    line.toggleClass(key)
                    line.setOngoing(true)
                    var therapy = line.makeTherapy()
                    therapy.label = ProfileTherapyCatalog.classTitle(key)
                    profile.therapies.append(therapy)
                }
            })
        },
        storedText: { context in
            let ongoing = ongoingClasses(context.profile)
            let names = comedicationClasses.filter { ongoing.contains($0.key) }.map(\.title)
            return names.isEmpty ? nil : names.joined(separator: ", ")
        },
        editorSection: .therapies
    )

    // MARK: Vollständigkeit Behandlungen

    static let therapiesComplete = PathQuestion(
        id: "therapies.complete", station: .therapies, shortLabel: "Vollständigkeit Behandlungen",
        isApplicable: { _ in true },
        hasStoredValue: { $0.profile.completeness?.therapies == true },
        title: { _ in "Haben Sie alle Behandlungen und regelmäßigen Medikamente genannt?" },
        companion: { _ in "Dann wertet die App fehlende Vorbehandlungen als „nicht vorhanden“." },
        hint: { _ in "Auch Medikamente, die Sie regelmäßig nehmen, zählen dazu." },
        choices: { _ in completenessChoices },
        preselection: { pick($0.profile.completeness?.therapies == true ? PathOption.yes : nil) },
        write: { input, _ in completenessWrite(input.choice) { $0.therapiesConfirmed = $1 } },
        notice: { input, context in
            guard context.profile.completeness?.therapies == true, let choice = input.choice, choice != PathOption.yes
            else { return nil }
            return PathWording.Notices.willBeRemoved("Ja, vollständig")
        },
        storedText: { context in
            completenessText(context.profile.completeness?.therapies, answered: context.isAnswered("therapies.complete"))
        },
        editorSection: .completeness
    )

    // MARK: Wohnort

    static let place = PathQuestion(
        id: "home.place", station: .home, shortLabel: "Wohnort", form: .list,
        isApplicable: { _ in true },
        hasStoredValue: { $0.placeName != nil },
        title: { _ in "Wo wohnen Sie ungefähr?" },
        companion: { _ in "Nur für die Entfernung zu Studienzentren. Ihr Standort wird nicht abgefragt." },
        choices: { _ in [unknownChoice("Keinen Ort angeben", pictogram: .map)] },
        preselection: { context in
            pick(context.placeName ?? (context.isAnswered("home.place") ? PathOption.unknown : nil))
        },
        write: { input, _ in
            guard let choice = input.choice else { return nil }
            return PathWrite(placeName: .some(choice == PathOption.unknown ? nil : choice))
        },
        notice: { input, context in
            unknownReplacesNotice(input, context, "home.place") { $0.placeName }
        },
        storedText: { $0.placeName },
        unknownTitle: "Keinen Ort angeben",
        editorSection: .home
    )

    /// Options-ID einer Ortskarte: „place“ + Name ohne Leer- und Sonderzeichen.
    static func placeOption(_ name: String) -> String {
        "place" + name.filter { $0.isLetter || $0.isNumber }
    }
}
