//  ProfileLabsForm.swift
//  Studienfinder
//
//  Labor- und Messwerte mit Einheit, Datum und – wo Studien danach fragen – Normgrenze (`ref_high` bzw.
//  `ref_low`). Werte älter als 6 Monate sind gekennzeichnet, weil die Engine sie nicht auswertet.

import SwiftUI

struct ProfileLabsForm: View {
    @Binding var draft: ProfileLabsDraft
    @State private var isAdding = false

    var body: some View {
        ProfileForm {
            Section {
                if draft.entries.isEmpty {
                    Text(ProfileWording.labsEmpty)
                        .foregroundStyle(Theme.Colors.secondaryText)
                }
                let entries = draft.sorted
                ForEach(entries) { entry in
                    NavigationLink {
                        ProfileLabEntryPage(entry: $draft.entries.profileElement(id: entry.id, fallback: entry)) {
                            draft.remove(id: entry.id)
                        }
                    } label: {
                        ProfileLabRow(entry: entry)
                    }
                }
                .onDelete { offsets in
                    let ids = offsets.map { entries[$0].id }
                    draft.entries.removeAll { ids.contains($0.id) }
                }
                ProfileAddButton(title: "Wert hinzufügen") { isAdding = true }
                    .accessibilityIdentifier("profile.labs.add")
            } header: {
                Text(ProfileWording.labsHeader)
            } footer: {
                Text(ProfileWording.labsFooter)
                    .foregroundStyle(Theme.Colors.secondaryText)
            }
        }
        .sheet(isPresented: $isAdding) {
            ProfileAddLabSheet { draft.entries.append($0) }
        }
    }
}

private struct ProfileLabRow: View {
    let entry: ProfileLabEntry

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
            Text(entry.name)
                .font(.body.weight(.semibold))
                .fixedSize(horizontal: false, vertical: true)
            Text("\(entry.valueText) · \(ProfileDates.display(entry.date))")
                .font(.subheadline)
                .foregroundStyle(Theme.Colors.secondaryText)
            if entry.value == nil {
                Label(ProfileWording.labValueMissing, systemImage: "exclamationmark.triangle")
                    .font(.footnote)
                    .foregroundStyle(Theme.Colors.warning)
                    .fixedSize(horizontal: false, vertical: true)
            } else if !entry.isCurrent() {
                Label(ProfileWording.labOutdated, systemImage: "clock.badge.exclamationmark")
                    .font(.footnote)
                    .foregroundStyle(Theme.Colors.warning)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, Theme.Spacing.xxs)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Ein Wert

private struct ProfileLabEntryPage: View {
    @Binding var entry: ProfileLabEntry
    let onDelete: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ProfileForm {
            ProfileLabEntryFields(entry: $entry)
            ProfileRemoveSection(title: "Wert entfernen") {
                dismiss()
                onDelete()
            }
        }
        .navigationTitle(entry.name)
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// Felder eines Werts: Zahl, Einheit, Datum und ggf. Normgrenze.
struct ProfileLabEntryFields: View {
    @Binding var entry: ProfileLabEntry

    var body: some View {
        Section {
            ProfileNumberField(title: "Wert", value: $entry.value)
                .font(Typo.body)
                .foregroundStyle(Palette.ink)
            let units = entry.unitOptions
            if units.count > 1 {
                Picker("Einheit", selection: $entry.unit) {
                    ForEach(units) { unit in
                        Text(unit.title).tag(String?.some(unit.code))
                    }
                }
                .frame(minHeight: Theme.minTapTarget)
            } else if let unit = units.first {
                LabeledContent("Einheit", value: unit.title)
            }
            ProfileDateField(title: "Datum der Messung", iso: $entry.date)
        } header: {
            Text(entry.name)
                .font(Typo.cardTitle)
                .foregroundStyle(Palette.inkSecondary)
        } footer: {
            Group {
                if !entry.isCurrent() {
                    Label(ProfileWording.labOutdated, systemImage: "clock.badge.exclamationmark")
                } else {
                    Text("Übernehmen Sie Wert und Einheit genau so, wie sie im Befund stehen.")
                }
            }
            .font(Typo.footnote)
            .foregroundStyle(Palette.inkSecondary)
        }

        switch entry.catalogEntry?.limit {
        case .upper?:
            Section {
                ProfileNumberField(title: "Oberer Normwert", value: $entry.refHigh, unit: ProfileLabCatalog.unitTitle(entry.unit))
            } header: {
                Text("Normbereich")
            } footer: {
                Text(ProfileWording.labUpperLimitFooter)
                    .font(Typo.footnote)
                    .foregroundStyle(Palette.inkSecondary)
            }
        case .lower?:
            Section {
                ProfileNumberField(title: "Unterer Normwert", value: $entry.refLow, unit: ProfileLabCatalog.unitTitle(entry.unit))
            } header: {
                Text("Normbereich")
            } footer: {
                Text(ProfileWording.labLowerLimitFooter)
                    .font(Typo.footnote)
                    .foregroundStyle(Palette.inkSecondary)
            }
        default:
            EmptyView()
        }
    }
}

// MARK: - Wert hinzufügen

/// Auswahl des Werts (häufige zuerst, durchsuchbar), danach Eingabe auf einer eigenen Seite.
struct ProfileAddLabSheet: View {
    let onAdd: (ProfileLabEntry) -> Void
    @State private var query = ""
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                let needle = query.trimmingCharacters(in: .whitespaces)
                if needle.isEmpty {
                    Section("Häufig gefragt") {
                        analyteLinks(ProfileLabCatalog.common)
                    }
                    Section("Weitere Werte") {
                        analyteLinks(ProfileLabCatalog.others.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending })
                    }
                } else {
                    let matches = ProfileLabCatalog.analytes.filter { $0.name.localizedStandardContains(needle) }
                    if matches.isEmpty {
                        ContentUnavailableView.search(text: needle)
                    } else {
                        Section("Treffer") {
                            analyteLinks(matches)
                        }
                    }
                }
            }
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Wert suchen")
            .healthDataSearch()
            .textInputAutocapitalization(.never)
            .navigationTitle("Wert hinzufügen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(ProfileWording.cancel) { dismiss() }
                }
            }
        }
    }

    private func analyteLinks(_ analytes: [ProfileAnalyte]) -> some View {
        ForEach(analytes) { analyte in
            NavigationLink(analyte.name) {
                ProfileNewLabEntryPage(analyte: analyte) { entry in
                    onAdd(entry)
                    dismiss()
                }
            }
            .frame(minHeight: Theme.minTapTarget)
        }
    }
}

private struct ProfileNewLabEntryPage: View {
    let onAdd: (ProfileLabEntry) -> Void
    @State private var entry: ProfileLabEntry

    init(analyte: ProfileAnalyte, onAdd: @escaping (ProfileLabEntry) -> Void) {
        self.onAdd = onAdd
        _entry = State(initialValue: ProfileLabEntry(analyte: analyte))
    }

    var body: some View {
        ProfileForm {
            ProfileLabEntryFields(entry: $entry)
        }
        .navigationTitle(entry.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button(ProfileWording.add) { onAdd(entry) }
                    .disabled(entry.value == nil)
            }
        }
    }
}
