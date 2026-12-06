//  ProfileSectionEditor.swift
//  Studienfinder
//
//  Formular eines Profilabschnitts. Wird in einen bestehenden NavigationStack geschoben (Profilübersicht oder
//  „Angabe ergänzen“ in den Ergebnissen) und legt selbst keinen Stapel an. „Speichern“ schreibt nur den eigenen
//  Abschnitt ins Profil (`AppModel.update`) und kehrt zurück; bei ungesicherten Änderungen fragt „Abbrechen“
//  nach. Fiktive Beispielprofile sind nur lesbar: Statt des Formulars zeigt `ProfileReadOnlySection` die gespeicherten
//  Angaben (lesbar in voller Schriftfarbe statt deaktivierter Formularzeilen).

import SwiftUI
import StudienfinderCore
import Catalog

/// Formular zu einem Profilabschnitt, z. B. `ProfileSectionEditor(model: model, section: .forMissingLabel(label))`.
struct ProfileSectionEditor: View {
    let model: AppModel
    let section: ProfileSection

    var body: some View {
        Group {
            if model.isExampleProfile {
                ProfileReadOnlySection(model: model, section: section)
            } else {
                editor
            }
        }
        // FIKTIV-Leiste auf jedem Detail-Editor (4.5); Aufrufer setzen sie nicht noch einmal.
        .exampleProfileMarker(model.showsFictionalMarker)
    }

    @ViewBuilder private var editor: some View {
        switch section {
        case .home:
            ProfileHomeEditor(model: model)
        case .basics:
            ProfileFormScreen(model: model, section: section) { (draft: Binding<ProfileBasicsDraft>) in
                ProfileBasicsForm(draft: draft)
            }
        case .diagnosis:
            ProfileFormScreen(model: model, section: section, canSave: { (draft: ProfileDiagnosisDraft) in
                draft.kind != nil && !draft.needsDiagnosisSelection
            }) { (draft: Binding<ProfileDiagnosisDraft>) in
                ProfileDiagnosisForm(draft: draft)
            }
        case .biomarkers:
            ProfileFormScreen(model: model, section: section, canSave: { (draft: ProfileBiomarkerDraft) in
                draft.markersMissingValue.isEmpty && draft.others.allSatisfy(\.isValid)
            }) { (draft: Binding<ProfileBiomarkerDraft>) in
                ProfileBiomarkerForm(draft: draft)
            }
        case .exclusions:
            ProfileFormScreen(model: model, section: section) { (draft: Binding<ProfileExclusionsDraft>) in
                ProfileExclusionsForm(draft: draft, sex: model.profile?.sex)
            }
        case .otherConditions:
            ProfileFormScreen(model: model, section: section, canSave: { (draft: ProfileConditionsDraft) in
                draft.rows.allSatisfy { !$0.label.trimmingCharacters(in: .whitespaces).isEmpty }
            }) { (draft: Binding<ProfileConditionsDraft>) in
                ProfileConditionsForm(draft: draft, primaryCodes: primaryCodes)
            }
        case .therapies:
            ProfileFormScreen(model: model, section: section) { (draft: Binding<ProfileTherapiesDraft>) in
                ProfileTherapiesForm(draft: draft)
            }
        case .labs:
            ProfileFormScreen(model: model, section: section, canSave: { (draft: ProfileLabsDraft) in
                draft.entries.allSatisfy { $0.value != nil }
            }) { (draft: Binding<ProfileLabsDraft>) in
                ProfileLabsForm(draft: draft)
            }
        case .performance:
            ProfileFormScreen(model: model, section: section) { (draft: Binding<ProfilePerformanceDraft>) in
                ProfilePerformanceForm(draft: draft)
            }
        case .reproductive:
            ProfileFormScreen(model: model, section: section) { (draft: Binding<ProfileReproductiveDraft>) in
                ProfileReproductiveForm(draft: draft, sex: model.profile?.sex)
            }
        case .completeness:
            ProfileFormScreen(model: model, section: section) { (draft: Binding<ProfileCompletenessDraft>) in
                ProfileCompletenessForm(
                    draft: draft,
                    conditionCount: model.profile.map(ProfileConditionsDraft.count(in:)) ?? 0,
                    therapyCount: model.profile?.therapies.count ?? 0
                )
            }
        }
    }

    /// Codes der Grunderkrankung (werden in „Weitere Erkrankungen“ nicht noch einmal angeboten).
    private var primaryCodes: Set<String> {
        guard let profile = model.profile, let index = ProfileICD.primaryIndex(in: profile) else { return [] }
        return Set(ProfileICD.codes(of: profile.conditions[index]).map(ProfileICD.normalized))
    }
}

// MARK: - Rahmen mit Entwurf, Speichern und Abbrechen

/// Hält den Entwurf eines Abschnitts, zeigt „Speichern“ und – bei Änderungen – „Abbrechen“ mit Rückfrage.
struct ProfileFormScreen<Draft: ProfileDraft, Content: View>: View {
    let model: AppModel
    let section: ProfileSection
    let canSave: (Draft) -> Bool
    let content: (Binding<Draft>) -> Content

    @State private var draft: Draft?
    /// Stand beim Öffnen; Vergleich für „ungesicherte Änderungen“
    @State private var baseline: Draft?
    @State private var isConfirmingDiscard = false
    /// Ungültige Zahlen im Formular sperren „Speichern“ (5.7 Nr. 3)
    @State private var validity = ProfileInputValidity()
    @Environment(\.dismiss) private var dismiss

    init(
        model: AppModel,
        section: ProfileSection,
        canSave: @escaping (Draft) -> Bool = { _ in true },
        @ViewBuilder content: @escaping (Binding<Draft>) -> Content
    ) {
        self.model = model
        self.section = section
        self.canSave = canSave
        self.content = content
        let initial = model.profile.map { Draft(profile: $0) }
        _draft = State(initialValue: initial)
        _baseline = State(initialValue: initial)
    }

    private var isReadOnly: Bool { model.isExampleProfile }
    /// Eigene Bearbeitungen seit dem Öffnen (steuern „Abbrechen“ mit Rückfrage)
    private var hasChanges: Bool { draft != baseline }
    /// Speichern nach eigenen Bearbeitungen oder wenn der Entwurf schon beim Öffnen vom gespeicherten Stand abweicht
    private var isSaveEnabled: Bool {
        (hasChanges || draft?.hasUnsavedAdjustments == true) && (draft.map(canSave) ?? false) && validity.isValid
    }

    var body: some View {
        Group {
            if let binding = Binding($draft) {
                content(binding)
            } else {
                ContentUnavailableView(
                    ProfileWording.noProfileTitle,
                    systemImage: "person.crop.circle.badge.questionmark",
                    description: Text(ProfileWording.noProfileBody)
                )
            }
        }
        .environment(\.profileReadOnly, isReadOnly)
        .environment(validity)
        .navigationTitle(section.title)
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(hasChanges)
        .toolbar {
            if !isReadOnly && draft != nil {
                ToolbarItem(placement: .confirmationAction) {
                    Button(ProfileWording.save, action: save)
                        .disabled(!isSaveEnabled)
                        .accessibilityIdentifier("profile.save")
                }
            }
            if hasChanges {
                ToolbarItem(placement: .cancellationAction) {
                    Button(ProfileWording.cancel) { isConfirmingDiscard = true }
                        .accessibilityIdentifier("profile.cancel")
                }
            }
        }
        .confirmationDialog(ProfileWording.discardTitle, isPresented: $isConfirmingDiscard, titleVisibility: .visible) {
            Button(ProfileWording.discard, role: .destructive) {
                draft = baseline
                dismiss()
            }
            Button(ProfileWording.keepEditing, role: .cancel) {}
        }
        .onAppear(perform: refreshIfUnchanged)
        .onChange(of: model.isExampleProfile) {
            reload()
        }
    }

    /// Schreibt den Entwurf in das aktuelle Profil (nur diesen Abschnitt) und kehrt zurück.
    private func save() {
        guard let draft, canSave(draft), validity.isValid else { return }
        baseline = draft
        Task {
            await model.update { profile in
                draft.apply(to: &profile)
            }
        }
        dismiss()
    }

    /// Lädt den Abschnitt neu, wenn das Profil sich seit dem Öffnen geändert hat und noch nichts bearbeitet wurde.
    private func refreshIfUnchanged() {
        guard draft == baseline, let profile = model.profile else { return }
        let fresh = Draft(profile: profile)
        if fresh != baseline {
            draft = fresh
            baseline = fresh
        }
    }

    private func reload() {
        let fresh = model.profile.map { Draft(profile: $0) }
        draft = fresh
        baseline = fresh
    }
}

// MARK: - Wohnort

/// Wohnort aus der Ortsliste des Katalogs (Suche nach Name oder Postleitzahl, keine Standortberechtigung).
/// Die Auswahl wird sofort gesichert.
struct ProfileHomeEditor: View {
    let model: AppModel
    @State private var query = ""
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        List {
            if model.isExampleProfile {
                Section {
                    ProfileExampleNotice(model: model)
                }
            }
            Group {
                if query.isEmpty {
                    Section {
                        Label {
                            Text(ProfileWording.homeIntro)
                                .fixedSize(horizontal: false, vertical: true)
                        } icon: {
                            Image(systemName: "location.slash")
                                .accessibilityHidden(true)
                        }
                        .font(.subheadline)
                        .foregroundStyle(Theme.Colors.secondaryText)
                        ProfileChoiceRow(title: ProfileWording.homeNone, isSelected: selectedName == nil) {
                            select(nil)
                        }
                    }
                }
                if model.places.isEmpty {
                    Section {
                        Text(ProfileWording.homeUnavailable)
                            .foregroundStyle(Theme.Colors.secondaryText)
                    }
                } else {
                    Section {
                        ForEach(filteredPlaces) { place in
                            ProfileChoiceRow(title: place.name, isSelected: place.name == selectedName) {
                                select(place)
                            }
                        }
                    } footer: {
                        Text(ProfileWording.homeListFooter)
                            .foregroundStyle(Theme.Colors.secondaryText)
                    }
                }
            }
            .disabled(model.isExampleProfile)
        }
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: ProfileWording.homeSearchPrompt)
        .healthDataSearch()
        .overlay {
            if !query.isEmpty && filteredPlaces.isEmpty && !model.places.isEmpty {
                ContentUnavailableView.search(text: query)
            }
        }
        .navigationTitle(ProfileSection.home.title)
        .navigationBarTitleDisplayMode(.inline)
    }

    private var selectedName: String? { model.state?.placeName }

    /// Treffer nach Name (Anfang zuerst) oder Postleitzahl; ohne Suche alle Orte alphabetisch.
    private var filteredPlaces: [Place] {
        let needle = query.trimmingCharacters(in: .whitespaces)
        let sorted = model.places.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        guard !needle.isEmpty else { return sorted }
        let isZip = needle.allSatisfy(\.isNumber)
        let matches = sorted.filter { place in
            isZip ? place.zips.contains { $0.hasPrefix(needle) } : place.name.localizedStandardContains(needle)
        }
        guard !isZip else { return matches }
        let prefix = matches.filter { $0.name.lowercased().hasPrefix(needle.lowercased()) }
        return prefix + matches.filter { !$0.name.lowercased().hasPrefix(needle.lowercased()) }
    }

    private func select(_ place: Place?) {
        guard !model.isExampleProfile else { return }
        Task { await model.setPlace(place) }
        dismiss()
    }
}
