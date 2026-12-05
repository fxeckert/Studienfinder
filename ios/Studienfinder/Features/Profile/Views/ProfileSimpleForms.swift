//  ProfileSimpleForms.swift
//  Studienfinder
//
//  Kurze Formulare: Basisdaten, Pflichtfragen, Leistungsstatus (ECOG), Gebärfähigkeit/Wechseljahre und
//  Vollständigkeit.

import SwiftUI

// MARK: - Basisdaten

struct ProfileBasicsForm: View {
    @Binding var draft: ProfileBasicsDraft

    var body: some View {
        ProfileForm {
            Section {
                ProfileDateField(
                    title: "Geburtsdatum",
                    iso: $draft.birthDate,
                    range: ProfileDates.birthRange,
                    defaultDate: ProfileDates.defaultBirthDate
                )
            } footer: {
                Text(ProfileWording.birthDateFooter)
                    .foregroundStyle(Theme.Colors.secondaryText)
            }

            Section {
                ProfileChoiceRow(title: "Weiblich", isSelected: draft.sex == "female") { draft.sex = "female" }
                ProfileChoiceRow(title: "Männlich", isSelected: draft.sex == "male") { draft.sex = "male" }
                if let sex = draft.sex, sex != "female", sex != "male" {
                    ProfileChoiceRow(title: sex, isSelected: true) {}
                }
                ProfileChoiceRow(title: "Keine Angabe", isSelected: draft.sex == nil) { draft.sex = nil }
            } header: {
                Text("Geschlecht")
            } footer: {
                Text(ProfileWording.sexFooter)
                    .foregroundStyle(Theme.Colors.secondaryText)
            }
        }
    }
}

// MARK: - Pflichtfragen

struct ProfileExclusionsForm: View {
    @Binding var draft: ProfileExclusionsDraft
    let sex: String?

    var body: some View {
        ProfileForm {
            Section {
                ForEach(ProfileCodedQuestion.exclusions) { question in
                    ProfileAnswerPicker(
                        question: question.question,
                        help: question.help,
                        selection: Binding(
                            get: { draft.answer(for: question) },
                            set: { draft.setAnswer($0, for: question) }
                        )
                    )
                }
            } footer: {
                Text(ProfileWording.exclusionsFooter)
                    .foregroundStyle(Theme.Colors.secondaryText)
            }

            if sex != "male" {
                Section(ProfileWording.pregnancyHeader) {
                    ProfileAnswerPicker(question: "Sind Sie derzeit schwanger?", selection: $draft.pregnant)
                    ProfileAnswerPicker(question: "Stillen Sie derzeit?", selection: $draft.breastfeeding)
                }
            }
        }
    }
}

// MARK: - Leistungsstatus

struct ProfilePerformanceForm: View {
    @Binding var draft: ProfilePerformanceDraft

    var body: some View {
        ProfileForm {
            Section {
                ForEach(ProfileWording.ecogLevels) { level in
                    ProfileChoiceRow(title: level.title, detail: level.detail, isSelected: draft.ecog == level.value) {
                        draft.setECOG(level.value)
                    }
                }
                ProfileChoiceRow(title: ProfileWording.ecogUnknown, isSelected: draft.ecog == nil) {
                    draft.setECOG(nil)
                }
            } header: {
                Text(ProfileWording.performanceHeader)
            } footer: {
                Text(ProfileWording.performanceFooter)
                    .foregroundStyle(Theme.Colors.secondaryText)
            }

            if draft.ecog != nil {
                Section {
                    ProfileDateField(title: ProfileWording.scoreDate, iso: $draft.date)
                } footer: {
                    Text(ProfileWording.scoreDateFooter)
                        .foregroundStyle(Theme.Colors.secondaryText)
                }
            }
        }
    }
}

// MARK: - Gebärfähigkeit und Wechseljahre

struct ProfileReproductiveForm: View {
    @Binding var draft: ProfileReproductiveDraft
    let sex: String?

    var body: some View {
        ProfileForm {
            if sex == "male" {
                Section {
                    Label(ProfileWording.reproductiveMale, systemImage: "info.circle")
                        .foregroundStyle(Theme.Colors.secondaryText)
                }
            }
            Section {
                ProfileAnswerPicker(
                    question: ProfileWording.childbearingQuestion,
                    help: ProfileWording.childbearingHelp,
                    selection: $draft.childbearingPotential
                )
                ProfileAnswerPicker(
                    question: ProfileWording.postmenopausalQuestion,
                    help: ProfileWording.postmenopausalHelp,
                    selection: $draft.postmenopausal
                )
            } footer: {
                Text(ProfileWording.reproductiveFooter)
                    .foregroundStyle(Theme.Colors.secondaryText)
            }
        }
    }
}

// MARK: - Vollständigkeit

struct ProfileCompletenessForm: View {
    @Binding var draft: ProfileCompletenessDraft
    let conditionCount: Int
    let therapyCount: Int

    var body: some View {
        ProfileForm {
            Section("Ihr Profil enthält") {
                LabeledContent(ProfileSection.otherConditions.title, value: "\(conditionCount)")
                LabeledContent(ProfileSection.therapies.title, value: "\(therapyCount)")
            }
            Section {
                Toggle(ProfileWording.completenessConditionsToggle, isOn: $draft.conditionsConfirmed)
                    .frame(minHeight: Theme.minTapTarget)
                    .accessibilityIdentifier("profile.completeness.conditions")
            } footer: {
                Text(ProfileWording.completenessConditionsFooter)
                    .foregroundStyle(Theme.Colors.secondaryText)
            }
            Section {
                Toggle(ProfileWording.completenessTherapiesToggle, isOn: $draft.therapiesConfirmed)
                    .frame(minHeight: Theme.minTapTarget)
                    .accessibilityIdentifier("profile.completeness.therapies")
            } footer: {
                Text(ProfileWording.completenessTherapiesFooter)
                    .foregroundStyle(Theme.Colors.secondaryText)
            }
        }
    }
}
