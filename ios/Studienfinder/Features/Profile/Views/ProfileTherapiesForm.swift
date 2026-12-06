//  ProfileTherapiesForm.swift
//  Studienfinder
//
//  Therapien: je Behandlung Art (laienverständlich), Wirkstoffe aus einer kuratierten Liste (INN, ATC),
//  Zeitraum, Situation (metastasiert, adjuvant, neoadjuvant, kurativ) und Verlauf.

import SwiftUI

struct ProfileTherapiesForm: View {
    @Binding var draft: ProfileTherapiesDraft
    @State private var isAdding = false

    var body: some View {
        ProfileForm {
            Section {
                if draft.lines.isEmpty {
                    Text(ProfileWording.therapiesEmpty)
                        .foregroundStyle(Theme.Colors.secondaryText)
                }
                let lines = draft.chronological
                ForEach(lines) { line in
                    NavigationLink {
                        ProfileTherapyLinePage(line: $draft.lines.profileElement(id: line.id, fallback: line)) {
                            draft.remove(id: line.id)
                        }
                    } label: {
                        ProfileTherapyRow(line: line)
                    }
                }
                .onDelete { offsets in
                    let ids = offsets.map { lines[$0].id }
                    draft.lines.removeAll { ids.contains($0.id) }
                }
                ProfileAddButton(title: "Behandlung hinzufügen") { isAdding = true }
                    .accessibilityIdentifier("profile.therapies.add")
            } header: {
                Text(ProfileWording.therapiesHeader)
            } footer: {
                Text(ProfileWording.therapiesFooter)
                    .foregroundStyle(Theme.Colors.secondaryText)
            }
        }
        .sheet(isPresented: $isAdding) {
            ProfileAddSheet(
                title: "Behandlung hinzufügen",
                item: ProfileTherapyLine(),
                isValid: { !$0.isEmpty },
                onAdd: { draft.lines.append($0) }
            ) { line in
                ProfileForm {
                    ProfileTherapyLineFields(line: line)
                }
            }
        }
    }
}

private struct ProfileTherapyRow: View {
    let line: ProfileTherapyLine

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
            Text(line.effectiveLabel)
                .font(.body.weight(.semibold))
                .fixedSize(horizontal: false, vertical: true)
            Text(line.periodText)
                .font(.subheadline)
                .foregroundStyle(Theme.Colors.secondaryText)
            if let outcome = line.outcome {
                Text(ProfileTherapyCatalog.outcomeTitle(outcome))
                    .font(.subheadline)
                    .foregroundStyle(Theme.Colors.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, Theme.Spacing.xxs)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Eine Behandlung

private struct ProfileTherapyLinePage: View {
    @Binding var line: ProfileTherapyLine
    let onDelete: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ProfileForm {
            ProfileTherapyLineFields(line: $line)
            ProfileRemoveSection(title: "Behandlung entfernen") {
                dismiss()
                onDelete()
            }
        }
        .navigationTitle(line.effectiveLabel)
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// Felder einer Behandlung (für Detailseite und „Behandlung hinzufügen“).
struct ProfileTherapyLineFields: View {
    @Binding var line: ProfileTherapyLine

    var body: some View {
        Section {
            NavigationLink {
                ProfileTherapyClassPage(line: $line)
            } label: {
                LabeledContent("Art der Behandlung") {
                    Text(line.classes.isEmpty ? ProfileWording.chooseHint : line.classes.map(ProfileTherapyCatalog.classTitle).joined(separator: ", "))
                        .multilineTextAlignment(.trailing)
                }
            }
            NavigationLink {
                ProfileSubstancePage(line: $line)
            } label: {
                LabeledContent("Wirkstoffe") {
                    Text(line.substances.isEmpty ? "Keine gewählt" : line.substances.map(ProfileTherapyCatalog.substanceName).joined(separator: ", "))
                        .multilineTextAlignment(.trailing)
                }
            }
        } header: {
            Text("Behandlung")
                .font(Typo.cardTitle)
                .foregroundStyle(Palette.inkSecondary)
        } footer: {
            Text("Bei Medikamenten wählen Sie die Wirkstoffe; die Namen stehen im Arztbrief oder auf der Packung.")
                .font(Typo.footnote)
                .foregroundStyle(Palette.inkSecondary)
        }

        Section {
            ProtectedTextField(accessibilityLabel: "Eigene Bezeichnung", text: $line.customLabel, placeholder: line.generatedLabel)
        } header: {
            Text("Bezeichnung")
                .font(Typo.cardTitle)
                .foregroundStyle(Palette.inkSecondary)
        } footer: {
            Text(ProfileWording.therapyLabelFooter)
                .font(Typo.footnote)
                .foregroundStyle(Palette.inkSecondary)
        }

        Section {
            ProfileDateField(title: "Beginn", iso: $line.startDate)
            Toggle("Läuft noch", isOn: Binding(
                get: { line.isOngoing },
                set: { line.setOngoing($0) }
            ))
            .frame(minHeight: Theme.minTapTarget)
            if !line.isOngoing {
                ProfileDateField(title: "Ende", iso: $line.endDate)
            }
        } header: {
            Text("Zeitraum")
                .font(Typo.cardTitle)
                .foregroundStyle(Palette.inkSecondary)
        } footer: {
            VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                // Das Datenmodell kennt kein „beendet, Ende unbekannt“: ohne Enddatum gilt die Behandlung als laufend.
                if !line.isOngoing && line.endDate == nil {
                    Label(PathWording.Therapy.noEndCountsAsOngoing, systemImage: "info.circle")
                        .accessibilityIdentifier("profile.therapy.noEndNotice")
                }
                Text(ProfileWording.dateHint)
            }
            .font(Typo.footnote)
            .foregroundStyle(Palette.inkSecondary)
        }

        Section {
            Picker("Situation", selection: Binding(
                get: { line.setting },
                set: { line.setSetting($0) }
            )) {
                Text("Nicht bekannt").tag(String?.none)
                ForEach(ProfileTherapyCatalog.settings, id: \.value) { setting in
                    Text(setting.title).tag(String?.some(setting.value))
                }
            }
            .pickerStyle(.navigationLink)
            if line.setting == "metastatic" {
                Picker("Therapielinie", selection: $line.line) {
                    Text("Nicht bekannt").tag(Int?.none)
                    ForEach(1...6, id: \.self) { number in
                        Text("\(number). Linie").tag(Int?.some(number))
                    }
                }
                .frame(minHeight: Theme.minTapTarget)
            }
            Picker("Verlauf", selection: $line.outcome) {
                Text("Nicht bekannt").tag(String?.none)
                ForEach(ProfileTherapyCatalog.outcomes, id: \.value) { outcome in
                    Text(outcome.title).tag(String?.some(outcome.value))
                }
            }
            .pickerStyle(.navigationLink)
        } header: {
            Text("Situation und Verlauf")
                .font(Typo.cardTitle)
                .foregroundStyle(Palette.inkSecondary)
        } footer: {
            Text("Die Therapielinie zählt die Behandlungen im metastasierten Stadium: die erste ist die 1. Linie.")
                .font(Typo.footnote)
                .foregroundStyle(Palette.inkSecondary)
        }
    }
}

// MARK: - Art der Behandlung

private struct ProfileTherapyClassPage: View {
    @Binding var line: ProfileTherapyLine

    var body: some View {
        ProfileForm {
            ForEach(ProfileTherapyClass.Group.allCases, id: \.self) { group in
                Section(group.rawValue) {
                    ForEach(ProfileTherapyCatalog.classes.filter { $0.group == group }) { therapyClass in
                        ProfileChoiceRow(title: therapyClass.title, isSelected: line.classes.contains(therapyClass.key)) {
                            line.toggleClass(therapyClass.key)
                        }
                    }
                }
            }
            let unknown = line.classes.filter { ProfileTherapyCatalog.therapyClass($0) == nil }
            if !unknown.isEmpty {
                Section("Aus Ihrem Profil") {
                    ForEach(unknown, id: \.self) { key in
                        ProfileChoiceRow(title: ProfileTherapyCatalog.classTitle(key), isSelected: true) {
                            line.toggleClass(key)
                        }
                    }
                }
            }
        }
        .navigationTitle("Art der Behandlung")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Wirkstoffe

private struct ProfileSubstancePage: View {
    @Binding var line: ProfileTherapyLine
    @State private var query = ""

    var body: some View {
        List {
            let needle = query.trimmingCharacters(in: .whitespaces)
            if needle.isEmpty {
                if !line.substances.isEmpty {
                    Section("Ausgewählt") {
                        ForEach(line.substances, id: \.self) { inn in
                            ProfileChoiceRow(title: ProfileTherapyCatalog.substanceName(inn), detail: substanceDetail(inn), isSelected: true) {
                                line.substances.removeAll { $0 == inn }
                            }
                        }
                    }
                }
                ForEach(line.classes, id: \.self) { key in
                    let substances = ProfileTherapyCatalog.substances(in: key)
                    if !substances.isEmpty {
                        Section(ProfileTherapyCatalog.classTitle(key)) {
                            substanceRows(substances)
                        }
                    }
                }
                Section("Alle Wirkstoffe") {
                    substanceRows(ProfileTherapyCatalog.substances.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending })
                }
            } else {
                let matches = ProfileTherapyCatalog.substances.filter { substance in
                    substance.name.localizedStandardContains(needle)
                        || substance.inn.localizedStandardContains(needle)
                        || (substance.atc?.localizedStandardContains(needle) ?? false)
                }
                if !matches.isEmpty {
                    Section("Treffer") {
                        substanceRows(matches)
                    }
                }
                let inn = needle.lowercased()
                if !matches.contains(where: { $0.inn == inn }) && !line.substances.contains(inn) {
                    Section {
                        Button {
                            line.substances.append(inn)
                            query = ""
                        } label: {
                            Label("„\(needle)“ als Wirkstoff übernehmen", systemImage: "plus.circle")
                                .minimumTapTarget()
                        }
                    } footer: {
                        Text("Nicht in der Liste? Übernehmen Sie den Wirkstoffnamen aus dem Arztbrief (nicht den Markennamen).")
                            .foregroundStyle(Theme.Colors.secondaryText)
                    }
                }
            }
        }
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Wirkstoff suchen")
        .healthDataSearch()
        .textInputAutocapitalization(.never)
        .navigationTitle("Wirkstoffe")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func substanceRows(_ substances: [ProfileSubstance]) -> some View {
        ForEach(substances) { substance in
            ProfileChoiceRow(
                title: substance.name,
                detail: ProfileTherapyCatalog.classTitle(substance.therapyClass),
                isSelected: line.contains(substance)
            ) {
                line.toggle(substance)
            }
        }
    }

    private func substanceDetail(_ inn: String) -> String? {
        guard let substance = ProfileTherapyCatalog.substance(inn: inn) else { return nil }
        return ProfileTherapyCatalog.classTitle(substance.therapyClass)
    }
}
