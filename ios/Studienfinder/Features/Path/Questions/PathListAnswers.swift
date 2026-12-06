//  PathListAnswers.swift
//  Studienfinder
//
//  Listen-Screens (Bauplan 5.4, R1): weitere Erkrankungen, Laborwerte und Wohnort. Behandlungen stehen in
//  PathTherapyAnswers.swift. Suchfelder immer `.searchable` + `.healthDataSearch()` (5.3).

import SwiftUI
import StudienfinderCore
import Catalog

// MARK: - Weitere Erkrankungen

/// Schnellauswahl, gespeicherte Erkrankungen als gewählte Karten, „Weitere suchen“ und die gleich großen
/// Ausweg-Karten. Abwählen einer gespeicherten Erkrankung nur nach Rückfrage.
struct PathConditionsAnswers: View {
    let question: PathQuestion
    let context: PathContext
    @Binding var input: PathInput

    @State private var isSearching = false
    @State private var pendingRemoval: PathChoice?

    var body: some View {
        let choices = PathQuestionCatalog.otherConditionChoices(context, addedCodes: input.addedCodes)
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            ForEach(choices.filter { !$0.isExclusive }) { choice in
                card(choice, all: choices)
            }
            Button {
                isSearching = true
            } label: {
                Label(PathWording.Lists.searchMore, systemImage: "magnifyingglass")
            }
            .buttonStyle(.secondaryFullWidth)
            .accessibilityIdentifier("question.conditions.search")
            ForEach(choices.filter(\.isExclusive)) { choice in
                card(choice, all: choices)
            }
        }
        .gentleFeedback(.selection, trigger: input.choices)
        .sheet(isPresented: $isSearching) {
            ProfileDiagnosisPickerSheet(title: PathWording.Lists.otherConditionsPicker, excludedCodes: excludedCodes(choices)) {
                entry in
                add(entry)
            }
            .exampleProfileMarker()
        }
        .alert(
            pendingRemoval.map { PathWording.Dialogs.removeTitle($0.title) } ?? "",
            isPresented: Binding(get: { pendingRemoval != nil }, set: { if !$0 { pendingRemoval = nil } }),
            presenting: pendingRemoval
        ) { choice in
            Button(PathWording.Dialogs.remove, role: .destructive) {
                input.choices.remove(choice.id)
            }
            Button(PathWording.Dialogs.cancel, role: .cancel) {}
        }
    }

    private func card(_ choice: PathChoice, all: [PathChoice]) -> some View {
        AnswerCard(
            title: choice.title,
            subtitle: choice.subtitle,
            pictogram: choice.pictogram,
            selection: .multiple,
            isSelected: input.choices.contains(choice.id),
            isEnabled: choice.isEnabled
        ) {
            tap(choice, all: all)
        }
        .accessibilityIdentifier("answer.\(question.id).\(choice.id)")
    }

    private func tap(_ choice: PathChoice, all: [PathChoice]) {
        if input.choices.contains(choice.id) {
            if PathQuestionCatalog.savedRowIndex(choice) != nil {
                pendingRemoval = choice
            } else {
                input.choices.remove(choice.id)
            }
            return
        }
        if choice.isExclusive {
            // Exklusiv zur Schnellauswahl: Gespeicherte Erkrankungen bleiben (die Ausweg-Karten schreiben nichts).
            let saved = all.filter { PathQuestionCatalog.savedRowIndex($0) != nil && input.choices.contains($0.id) }
            input.choices = Set(saved.map(\.id)).union([choice.id])
        } else {
            input.choices.subtract(all.filter(\.isExclusive).map(\.id))
            input.choices.insert(choice.id)
        }
    }

    private func add(_ entry: ProfileDiagnosisEntry) {
        if !input.addedCodes.contains(entry.code) { input.addedCodes.append(entry.code) }
        let choices = PathQuestionCatalog.otherConditionChoices(context, addedCodes: input.addedCodes)
        guard let card = choices.first(where: { $0.value.map(ProfileICD.normalized) == ProfileICD.normalized(entry.code) })
        else { return }
        input.choices.subtract(choices.filter(\.isExclusive).map(\.id))
        input.choices.insert(card.id)
    }

    /// Grunderkrankung, gespeicherte und schon angebotene Erkrankungen erscheinen in der Suche nicht noch einmal.
    private func excludedCodes(_ choices: [PathChoice]) -> Set<String> {
        var codes = Set(choices.compactMap(\.value).filter { !$0.hasPrefix("row:") }.map(ProfileICD.normalized))
        codes.formUnion(ProfileConditionsDraft(profile: context.profile).rows.compactMap { $0.code.map(ProfileICD.normalized) })
        if let index = ProfileICD.primaryIndex(in: context.profile) {
            codes.formUnion(ProfileICD.codes(of: context.profile.conditions[index]).map(ProfileICD.normalized))
        }
        return codes
    }
}

// MARK: - Laborwerte

/// Pflichtwerte der Erkrankung (gespeicherte zuerst), „Weiteren Wert hinzufügen“ und die gleich große Karte
/// „Keine Werte zur Hand“. Ein Eintrag ohne Wert sperrt „Weiter“ (`labValueMissing`).
struct PathLabsAnswers: View {
    let question: PathQuestion
    let context: PathContext
    @Binding var input: PathInput

    @State private var editingID: UUID?
    @State private var isAdding = false

    private var draft: ProfileLabsDraft { input.labs ?? ProfileLabsDraft(profile: context.profile) }

    var body: some View {
        let entries = draft.sorted
        let present = Set(entries.map(\.analyte))
        let missing = PathQuestionCatalog.requiredLabKeys(context).filter { !present.contains($0) }
        let hasNewEntries = entries.contains { $0.original == nil }
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            ForEach(entries) { entry in
                Button {
                    editingID = entry.id
                } label: {
                    ListRowLabel(title: entry.name, subtitle: subtitle(entry), systemImage: "testtube.2")
                }
                .buttonStyle(.plain)
                .accessibilityHint(PathWording.Lists.labEdit)
                .accessibilityIdentifier("question.lab.\(entry.analyte)")
            }
            ForEach(missing, id: \.self) { key in
                Button {
                    addRequired(key)
                } label: {
                    ListRowLabel(title: ProfileLabCatalog.name(key), subtitle: PathWording.Lists.labNoValue,
                                 systemImage: "plus.circle")
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("question.lab.\(key)")
            }
            Button {
                isAdding = true
            } label: {
                Label(PathWording.Lists.addLab, systemImage: "plus")
            }
            .buttonStyle(.secondaryFullWidth)
            .accessibilityIdentifier("question.labs.add")

            if entries.contains(where: { $0.value == nil }) {
                Text(ProfileWording.labValueMissing)
                    .font(Typo.secondary)
                    .foregroundStyle(Palette.warning)
                    .fixedSize(horizontal: false, vertical: true)
            }

            ForEach(question.choices(context)) { choice in
                AnswerCard(title: choice.title, subtitle: choice.subtitle, pictogram: choice.pictogram,
                           isSelected: input.choice == choice.id, isEnabled: !hasNewEntries) {
                    input.choice = input.choice == choice.id ? nil : choice.id
                }
                .accessibilityIdentifier("answer.\(question.id).\(choice.id)")
            }
        }
        .gentleFeedback(.selection, trigger: input.choice)
        .sheet(item: Binding(get: { editingID.map(EditID.init) }, set: { editingID = $0?.id })) { item in
            PathLabEntrySheet(entry: entryBinding(item.id)) {
                var updated = draft
                updated.remove(id: item.id)
                input.labs = updated
            }
        }
        .sheet(isPresented: $isAdding) {
            ProfileAddLabSheet { entry in
                var updated = draft
                updated.entries.append(entry)
                input.labs = updated
                input.choice = nil
            }
            .exampleProfileMarker()
        }
    }

    private struct EditID: Identifiable {
        let id: UUID
    }

    private func subtitle(_ entry: ProfileLabEntry) -> String {
        var text = "\(entry.valueText) · \(ProfileDates.display(entry.date))"
        if entry.value != nil, !entry.isCurrent() { text += " · \(ProfileWording.labOutdated)" }
        return text
    }

    private func addRequired(_ key: String) {
        guard let analyte = ProfileLabCatalog.analyte(key) else { return }
        let entry = ProfileLabEntry(analyte: analyte)
        var updated = draft
        updated.entries.append(entry)
        input.labs = updated
        input.choice = nil
        editingID = entry.id
    }

    private func entryBinding(_ id: UUID) -> Binding<ProfileLabEntry> {
        Binding(
            get: { draft.entries.first { $0.id == id } ?? draft.entries[0] },
            set: { newValue in
                var updated = draft
                if let index = updated.entries.firstIndex(where: { $0.id == id }) {
                    updated.entries[index] = newValue
                    input.labs = updated
                }
            }
        )
    }
}

/// Sheet mit den Feldern eines Werts (`ProfileLabEntryFields`) und „Entfernen“.
private struct PathLabEntrySheet: View {
    @Binding var entry: ProfileLabEntry
    let onRemove: () -> Void
    @State private var validity = ProfileInputValidity()
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                ProfileLabEntryFields(entry: $entry)
                    .listRowBackground(Palette.card)
                Section {
                    Button(PathWording.Dialogs.remove, role: .destructive) {
                        onRemove()
                        dismiss()
                    }
                    .frame(minHeight: Theme.MinHeight.tap)
                    .accessibilityIdentifier("question.lab.remove")
                }
                .listRowBackground(Palette.card)
            }
            .scrollContentBackground(.hidden)
            .background(Palette.page)
            .environment(validity)
            .exampleProfileMarker()
            .navigationTitle(entry.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(PathWording.Question.finish) { dismiss() }
                        .disabled(!validity.isValid)
                        .accessibilityIdentifier("question.lab.done")
                }
            }
        }
    }
}

// MARK: - Wohnort

/// Wohnort aus der Ortsliste des Katalogs: Suche als Unterliste im inneren `NavigationStack` (`.searchable` braucht
/// eine Navigationsleiste, der Frage-Screen hat keine), gewählter Ort als kompakte Karte, dazu „Keinen Ort angeben“.
struct PathPlaceAnswers: View {
    let question: PathQuestion
    let context: PathContext
    let places: [Place]
    @Binding var input: PathInput

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            if places.isEmpty {
                Text(ProfileWording.homeUnavailable)
                    .font(Typo.secondary)
                    .foregroundStyle(Palette.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                NavigationLink {
                    PathPlaceSearchList(places: places, selectedName: selectedName) { name in
                        input.choice = name
                    }
                } label: {
                    ListRowLabel(title: PathWording.Lists.placeSearch, subtitle: PathWording.Lists.placeSearchPrompt,
                                 systemImage: "magnifyingglass")
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("question.place.search")
            }
            ForEach(placeCards, id: \.self) { name in
                AnswerCard(title: name, pictogram: .housePin, isSelected: input.choice == name) {
                    input.choice = name
                }
                .accessibilityIdentifier("answer.\(question.id).\(PathQuestionCatalog.placeOption(name))")
            }
            ForEach(question.choices(context)) { choice in
                AnswerCard(title: choice.title, subtitle: choice.subtitle, pictogram: choice.pictogram,
                           isSelected: input.choice == choice.id) {
                    input.choice = choice.id
                }
                .accessibilityIdentifier("answer.\(question.id).\(choice.id)")
            }
        }
        .gentleFeedback(.selection, trigger: input.choice)
    }

    private var selectedName: String? {
        guard let choice = input.choice, choice != PathOption.unknown else { return nil }
        return choice
    }

    /// Gewählter Ort und – falls abweichend – der gespeicherte.
    private var placeCards: [String] {
        var names: [String] = []
        if let selectedName { names.append(selectedName) }
        if let stored = context.placeName, !names.contains(stored) { names.append(stored) }
        return names
    }
}

/// Ortssuche nach Name (Anfang zuerst) oder Postleitzahl; Treffer als kompakte Karten.
struct PathPlaceSearchList: View {
    let places: [Place]
    let selectedName: String?
    let onSelect: (String) -> Void

    @State private var query = ""
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: Theme.Spacing.s) {
                ForEach(filtered) { place in
                    AnswerCard(title: place.name, isSelected: place.name == selectedName) {
                        onSelect(place.name)
                        dismiss()
                    }
                    .accessibilityIdentifier("question.place.\(PathQuestionCatalog.placeOption(place.name))")
                }
            }
            .padding(Theme.Spacing.l)
            .readableContentWidth()
        }
        .background(Palette.page)
        .overlay {
            if !query.isEmpty && filtered.isEmpty {
                ContentUnavailableView.search(text: query)
            }
        }
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always),
                    prompt: PathWording.Lists.placeSearchPrompt)
        .healthDataSearch()
        .navigationTitle(PathWording.Lists.placeSearch)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .exampleProfileMarker()
    }

    /// Wie `ProfileHomeEditor`: Treffer nach Name (Anfang zuerst) oder Postleitzahl; ohne Suche alle alphabetisch.
    private var filtered: [Place] {
        let needle = query.trimmingCharacters(in: .whitespaces)
        let sorted = places.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        guard !needle.isEmpty else { return sorted }
        let isZip = needle.allSatisfy(\.isNumber)
        let matches = sorted.filter { place in
            isZip ? place.zips.contains { $0.hasPrefix(needle) } : place.name.localizedStandardContains(needle)
        }
        guard !isZip else { return matches }
        let lower = needle.lowercased()
        return matches.filter { $0.name.lowercased().hasPrefix(lower) }
            + matches.filter { !$0.name.lowercased().hasPrefix(lower) }
    }
}
