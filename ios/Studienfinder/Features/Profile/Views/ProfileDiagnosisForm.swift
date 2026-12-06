//  ProfileDiagnosisForm.swift
//  Studienfinder
//
//  Formular der Grunderkrankung: geführte Fragen für Lungenkrebs, Brustkrebs und ALS, sonst Auswahl aus der
//  Diagnosenliste mit passenden Fragen (Krebs: Gewebeart, Stadium, Verlauf, Metastasen; Blutkrebs: Verlauf).

import SwiftUI

struct ProfileDiagnosisForm: View {
    @Binding var draft: ProfileDiagnosisDraft
    @State private var isPickingDiagnosis = false

    var body: some View {
        ProfileForm {
            Section {
                ForEach(ProfileDiseaseKind.allCases) { kind in
                    ProfileChoiceRow(title: kind.title, detail: kind.detail, isSelected: draft.kind == kind) {
                        draft.setKind(kind)
                        if kind == .other, draft.otherCode == nil {
                            isPickingDiagnosis = true
                        }
                    }
                }
            } header: {
                Text(ProfileWording.diagnosisKindHeader)
            } footer: {
                Text(ProfileWording.diagnosisKindFooter)
                    .foregroundStyle(Theme.Colors.secondaryText)
            }

            switch draft.kind {
            case .lungCancer?:
                lungSections
            case .breastCancer?:
                histologySection
                stageSection
                statusSections
                metastasisSection
                onsetSection
            case .als?:
                alsSections
            case .other?:
                otherSections
            case nil:
                EmptyView()
            }
            // Nach einem Wechsel weg von ALS bleiben gespeicherte Hilfsmittel sichtbar und löschbar.
            if draft.kind != .als && draft.showsALSAids {
                alsAidsSection
            }
        }
        .sheet(isPresented: $isPickingDiagnosis) {
            ProfileDiagnosisPickerSheet(title: ProfileWording.chooseDiagnosis, selectedCode: draft.otherCode) { entry in
                draft.selectEntry(entry)
            }
        }
    }

    // MARK: Lungenkrebs

    @ViewBuilder private var lungSections: some View {
        Section("Art des Lungenkrebses") {
            ForEach(ProfileLungCancerType.allCases) { type in
                ProfileChoiceRow(title: type.title, detail: type.detail, isSelected: draft.lungType == type) {
                    draft.setLungType(type)
                }
            }
        }
        if draft.lungType == .nonSmallCell || draft.lungType == .otherTumor {
            histologySection
        }
        stageSection
        statusSections
        metastasisSection
        onsetSection
    }

    // MARK: Andere Erkrankung

    @ViewBuilder private var otherSections: some View {
        Section {
            Button {
                isPickingDiagnosis = true
            } label: {
                LabeledContent {
                    Text(draft.otherName ?? ProfileWording.chooseHint)
                        .multilineTextAlignment(.trailing)
                } label: {
                    Text("Erkrankung")
                        .foregroundStyle(.primary)
                }
                .minimumTapTarget()
            }
            .accessibilityIdentifier("profile.diagnosis.choose")
        } footer: {
            Group {
                if draft.needsDiagnosisSelection {
                    Label(ProfileWording.chooseDiagnosisHint, systemImage: "exclamationmark.circle")
                } else if let code = draft.otherCode {
                    Text("ICD-10-GM: \(code)")
                }
            }
            .foregroundStyle(Theme.Colors.secondaryText)
        }

        if draft.otherCode != nil {
            switch draft.tumorKind {
            case .solidTumor:
                histologySection
                stageSection
                statusSections
                metastasisSection
            case .hematologic:
                statusSections
            case .nonCancer:
                EmptyView()
            }
            onsetSection
        }
    }

    // MARK: ALS

    @ViewBuilder private var alsSections: some View {
        Section {
            ProfileDateField(title: "Beginn der ersten Beschwerden", iso: $draft.onsetDate)
        } footer: {
            Text("\(ProfileWording.alsOnsetFooter) \(ProfileWording.dateHint)")
                .foregroundStyle(Theme.Colors.secondaryText)
        }

        Section {
            ProfileNumberField(
                title: "ALSFRS-R",
                value: Binding(
                    get: { draft.alsfrs.map(Double.init) },
                    set: { draft.setALSFRS($0.map { Int($0) }) }
                ),
                unit: "von 48",
                range: 0...48,
                allowsDecimals: false
            )
            if draft.alsfrs != nil {
                ProfileDateField(title: ProfileWording.scoreDate, iso: $draft.alsfrsDate)
            }
        } header: {
            Text("Alltagsfähigkeiten (ALSFRS-R)")
        } footer: {
            Text(ProfileWording.alsfrsFooter)
                .foregroundStyle(Theme.Colors.secondaryText)
        }

        alsAidsSection

        Section {
            ForEach(ProfileDiagnosisDraft.alsMedications, id: \.self) { inn in
                let name = ProfileTherapyCatalog.substanceName(inn)
                if draft.alsMedicationsPresent.contains(inn) {
                    Label(ProfileWording.alsMedicationPresent(name), systemImage: "checkmark.circle")
                        .frame(minHeight: Theme.minTapTarget, alignment: .leading)
                } else {
                    Toggle(ProfileWording.alsMedicationQuestion(name), isOn: Binding(
                        get: { draft.alsMedicationsToAdd.contains(inn) },
                        set: { isOn in
                            if isOn {
                                draft.alsMedicationsToAdd.insert(inn)
                            } else {
                                draft.alsMedicationsToAdd.remove(inn)
                            }
                        }
                    ))
                    .frame(minHeight: Theme.minTapTarget)
                }
            }
        } header: {
            Text("Medikamente gegen ALS")
        } footer: {
            Text(ProfileWording.alsTherapyHint)
                .foregroundStyle(Theme.Colors.secondaryText)
        }
    }

    private var alsAidsSection: some View {
        Section("Hilfsmittel") {
            ProfileAnswerPicker(
                question: ProfileCodedQuestion.gastrostomy.question,
                help: ProfileCodedQuestion.gastrostomy.help,
                selection: $draft.gastrostomy
            )
            ProfileAnswerPicker(
                question: ProfileCodedQuestion.tracheostomy.question,
                help: ProfileCodedQuestion.tracheostomy.help,
                selection: $draft.tracheostomy
            )
            ProfileAnswerPicker(
                question: ProfileCodedQuestion.ventilation.question,
                help: ProfileCodedQuestion.ventilation.help,
                selection: $draft.ventilation
            )
        }
    }

    // MARK: Bausteine

    private var histologySection: some View {
        Section {
            ProfileChoiceLink(
                title: "Gewebeart (Histologie)",
                options: histologyOptions,
                selection: $draft.histology,
                footer: ProfileWording.histologyFooter
            )
        } footer: {
            Text(ProfileWording.histologyFooter)
                .foregroundStyle(Theme.Colors.secondaryText)
        }
    }

    /// Gewebearten; bei Lungenkrebs ohne „Weiß nicht“, weil „Untertyp nicht bekannt“ die Art erhält.
    private var histologyOptions: [ProfileChoiceOption<String?>] {
        let options = draft.histologyOptions.map { ProfileChoiceOption<String?>(value: $0, title: ProfileHistology.name($0)) }
        if draft.kind == .lungCancer { return options }
        return options + [ProfileChoiceOption(value: nil, title: ProfileWording.unknownAnswer)]
    }

    private var stageSection: some View {
        Section {
            ProfileChoiceLink(
                title: "Stadium",
                options: draft.stageOptions.map { ProfileChoiceOption<String?>(value: $0, title: "Stadium \($0)") }
                    + [ProfileChoiceOption(value: nil, title: ProfileWording.unknownAnswer)],
                selection: $draft.stage,
                footer: ProfileWording.stageFooter
            )
        } footer: {
            Text(ProfileWording.stageFooter)
                .foregroundStyle(Theme.Colors.secondaryText)
        }
    }

    @ViewBuilder private var statusSections: some View {
        let questions = draft.statusQuestions
        if !questions.isEmpty {
            Section {
                if questions.contains(ProfileStatusQuestion.metastatic) {
                    statusPicker(ProfileStatusQuestion.metastatic)
                    let further = questions.filter { $0 != ProfileStatusQuestion.metastatic }
                    NavigationLink {
                        ProfileStatusDetailsPage(draft: $draft, questions: further)
                    } label: {
                        LabeledContent("Weitere Angaben zum Verlauf") {
                            Text("\(further.filter { draft.answer(for: $0.key) != .unknown }.count) von \(further.count) beantwortet")
                        }
                    }
                } else {
                    ForEach(questions) { question in
                        statusPicker(question)
                    }
                }
            } header: {
                Text("Krankheitsverlauf")
            } footer: {
                VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                    if draft.showsDerivedMetastaticAnswer {
                        Label(ProfileWording.metastaticDerivedFromSites, systemImage: "exclamationmark.circle")
                            .accessibilityIdentifier("profile.diagnosis.metastaticDerived")
                    }
                    Text(ProfileWording.statusFooter)
                }
                .foregroundStyle(Theme.Colors.secondaryText)
            }
        }
    }

    private func statusPicker(_ question: ProfileStatusQuestion) -> some View {
        ProfileAnswerPicker(
            question: question.question,
            help: question.help,
            selection: Binding(
                get: { draft.answer(for: question.key) },
                set: { draft.setAnswer($0, for: question.key) }
            )
        )
    }

    /// Orte nur bei „Fernmetastasen: Ja“. Eine Auswahl bleibt bis zum Speichern im Entwurf; ein Hinweis nennt die
    /// Orte, die beim Speichern verworfen werden.
    @ViewBuilder private var metastasisSection: some View {
        let showsSites = draft.asksMetastasisSites
        let discardedSites = draft.metastasisSitesDiscardedOnSave
        Section {
            if showsSites {
                ForEach(ProfileMetastasisSite.all) { site in
                    Toggle(site.name, isOn: Binding(
                        get: { draft.isSiteSelected(site) },
                        set: { draft.setSite(site, selected: $0) }
                    ))
                    .frame(minHeight: Theme.minTapTarget)
                }
            }
            ProfileAnswerPicker(
                question: ProfileCodedQuestion.brainMetastases.question,
                help: ProfileCodedQuestion.brainMetastases.help,
                selection: $draft.brainMetastases
            )
        } header: {
            Text(showsSites ? ProfileWording.metastasesHeader : "Hirnmetastasen")
        } footer: {
            VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                if !discardedSites.isEmpty {
                    Label(
                        ProfileWording.metastasisSitesDiscarded(discardedSites.map(\.name)),
                        systemImage: "exclamationmark.circle"
                    )
                    .accessibilityIdentifier("profile.diagnosis.sitesDiscarded")
                }
                Text("Hirnmetastasen fragt die App getrennt, weil viele Studien sie ausschließen.")
            }
            .foregroundStyle(Theme.Colors.secondaryText)
        }
    }

    private var onsetSection: some View {
        Section {
            ProfileDateField(title: "Erstdiagnose", iso: $draft.onsetDate)
        } footer: {
            Text(ProfileWording.dateHint)
                .foregroundStyle(Theme.Colors.secondaryText)
        }
    }
}

// MARK: - Weitere Angaben zum Verlauf

private struct ProfileStatusDetailsPage: View {
    @Binding var draft: ProfileDiagnosisDraft
    let questions: [ProfileStatusQuestion]

    var body: some View {
        ProfileForm {
            Section {
                ForEach(questions) { question in
                    ProfileAnswerPicker(
                        question: question.question,
                        help: question.help,
                        selection: Binding(
                            get: { draft.answer(for: question.key) },
                            set: { draft.setAnswer($0, for: question.key) }
                        )
                    )
                }
            } footer: {
                Text(ProfileWording.statusFooter)
                    .foregroundStyle(Theme.Colors.secondaryText)
            }
        }
        .navigationTitle("Krankheitsverlauf")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Diagnosenliste

/// Durchsuchbare Liste der kuratierten Diagnosen (eigene Namen, ICD-10-GM-Codes).
struct ProfileDiagnosisPickerSheet: View {
    let title: String
    var selectedCode: String?
    var excludedCodes: Set<String> = []
    let onSelect: (ProfileDiagnosisEntry) -> Void
    @State private var query = ""
    @Environment(\.dismiss) private var dismiss

    private struct DiagnosisGroup: Identifiable {
        let title: String
        let entries: [ProfileDiagnosisEntry]
        var id: String { title }
    }

    var body: some View {
        NavigationStack {
            List {
                ForEach(groups) { group in
                    Section(group.title) {
                        ForEach(group.entries) { entry in
                            ProfileChoiceRow(title: entry.name, detail: detail(for: entry), isSelected: isSelected(entry)) {
                                onSelect(entry)
                                dismiss()
                            }
                        }
                    }
                }
                Section {
                    Text(ProfileWording.diagnosisMissingInList)
                        .font(.footnote)
                        .foregroundStyle(Theme.Colors.secondaryText)
                }
            }
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Erkrankung suchen")
            .healthDataSearch()
            .textInputAutocapitalization(.never)
            .overlay {
                if groups.isEmpty {
                    ContentUnavailableView.search(text: query)
                }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(ProfileWording.cancel) { dismiss() }
                }
            }
        }
    }

    private var groups: [DiagnosisGroup] {
        ProfileDiagnosisCatalog.groups.compactMap { group in
            let entries = group.entries.filter { entry in
                !excludedCodes.contains(ProfileICD.normalized(entry.code)) && entry.matches(query)
            }
            return entries.isEmpty ? nil : DiagnosisGroup(title: group.title, entries: entries)
        }
    }

    private func isSelected(_ entry: ProfileDiagnosisEntry) -> Bool {
        selectedCode.map { ProfileICD.normalized($0) == ProfileICD.normalized(entry.code) } ?? false
    }

    private func detail(for entry: ProfileDiagnosisEntry) -> String {
        entry.guidedKind == nil ? "ICD-10-GM \(entry.code)" : "ICD-10-GM \(entry.code) · mit geführten Fragen"
    }
}
