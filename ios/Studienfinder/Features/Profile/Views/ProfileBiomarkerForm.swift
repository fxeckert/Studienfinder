//  ProfileBiomarkerForm.swift
//  Studienfinder
//
//  Biomarker: geführte Marker passend zur Grunderkrankung (je eine Zeile mit Auswahlseite) und eine freie Liste
//  für weitere Befunde.

import SwiftUI
import StudienfinderCore

struct ProfileBiomarkerForm: View {
    @Binding var draft: ProfileBiomarkerDraft
    @State private var isAdding = false

    var body: some View {
        ProfileForm {
            if draft.guidedMarkers.isEmpty {
                Section {
                    Label(ProfileWording.biomarkerNoDiagnosis, systemImage: "info.circle")
                        .foregroundStyle(Theme.Colors.secondaryText)
                }
            } else {
                Section {
                    ForEach(draft.guidedMarkers) { marker in
                        NavigationLink {
                            ProfileGuidedMarkerPage(marker: marker, state: Binding(
                                get: { draft.state(for: marker) },
                                set: { draft.setState($0, for: marker) }
                            ))
                        } label: {
                            LabeledContent(marker.title) {
                                Text(Self.answerText(marker: marker, state: draft.state(for: marker)))
                                    .multilineTextAlignment(.trailing)
                            }
                        }
                        .accessibilityIdentifier("profile.biomarker.\(marker.marker)")
                    }
                } header: {
                    Text("Biomarker zu Ihrer Erkrankung")
                } footer: {
                    Group {
                        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                            ForEach(draft.markersMissingValue) { marker in
                                Label("\(marker.title): \(ProfileWording.pdl1ValueMissing)", systemImage: "exclamationmark.triangle")
                                    .foregroundStyle(Theme.Colors.warning)
                            }
                            Text(ProfileWording.biomarkerFooter)
                        }
                    }
                    .foregroundStyle(Theme.Colors.secondaryText)
                }
            }

            Section {
                ForEach(draft.others) { row in
                    NavigationLink {
                        ProfileOtherBiomarkerPage(row: $draft.others.profileElement(id: row.id, fallback: row)) {
                            draft.others.removeAll { $0.id == row.id }
                        }
                        .navigationTitle(row.marker.isEmpty ? "Befund" : row.marker)
                    } label: {
                        VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                            Text(row.marker.isEmpty ? "Ohne Namen" : row.marker)
                                .font(.body.weight(.semibold))
                            Text(Self.otherText(row))
                                .font(.subheadline)
                                .foregroundStyle(Theme.Colors.secondaryText)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
                .onDelete { offsets in
                    draft.others.remove(atOffsets: offsets)
                }
                ProfileAddButton(title: "Befund hinzufügen") { isAdding = true }
            } header: {
                Text("Weitere Biomarker")
            } footer: {
                Text(ProfileWording.otherBiomarkersFooter)
                    .foregroundStyle(Theme.Colors.secondaryText)
            }
        }
        .sheet(isPresented: $isAdding) {
            ProfileAddSheet(
                title: "Befund hinzufügen",
                item: ProfileOtherBiomarker(),
                isValid: \.isValid,
                onAdd: { draft.others.append($0) }
            ) { row in
                ProfileOtherBiomarkerPage(row: row, onDelete: nil)
            }
        }
    }

    /// Kurztext der gewählten Antwort, z. B. „Mutation: Exon-19-Deletion“ oder „45 % (positiv)“.
    static func answerText(marker: ProfileGuidedMarker, state: ProfileGuidedMarkerState) -> String {
        guard let choice = marker.choice(id: state.choiceID) else { return ProfileWording.notSpecified }
        switch choice.detail {
        case .none:
            return choice.title
        case .optionalPercent:
            return state.value.map { "\(choice.title), \(ProfileNumbers.display($0)) %" } ?? choice.title
        case .percentDeterminesResult:
            guard let value = state.value else { return "Wert fehlt" }
            let result = ProfileBiomarkerCatalog.resultTitle(ProfileBiomarkerCatalog.pdl1Result(for: value))
            return "\(ProfileNumbers.display(value)) % (\(result))"
        case .variantText:
            let text = state.variantText.trimmingCharacters(in: .whitespacesAndNewlines)
            return text.isEmpty ? choice.title : "\(choice.title): \(text)"
        }
    }

    static func otherText(_ row: ProfileOtherBiomarker) -> String {
        let result = ProfileBiomarkerCatalog.resultTitle(row.result)
        let variant = row.variant.trimmingCharacters(in: .whitespacesAndNewlines)
        return variant.isEmpty ? result : "\(result) · \(variant)"
    }
}

// MARK: - Geführter Marker

private struct ProfileGuidedMarkerPage: View {
    let marker: ProfileGuidedMarker
    @Binding var state: ProfileGuidedMarkerState

    var body: some View {
        ProfileForm {
            Section {
                ForEach(marker.choices) { choice in
                    ProfileChoiceRow(title: choice.title, isSelected: state.choiceID == choice.id) {
                        guard state.choiceID != choice.id else { return }
                        state = ProfileGuidedMarkerState(choiceID: choice.id)
                    }
                }
                ProfileChoiceRow(title: ProfileWording.notTested, isSelected: state.choiceID == nil) {
                    state = ProfileGuidedMarkerState()
                }
            } header: {
                Text("Befund")
            } footer: {
                Group {
                    if let help = marker.help {
                        Text(help)
                    }
                }
                .foregroundStyle(Theme.Colors.secondaryText)
            }

            if let choice = marker.choice(id: state.choiceID) {
                switch choice.detail {
                case .none:
                    EmptyView()
                case .optionalPercent:
                    Section {
                        ProfileNumberField(title: "Anteil der gefärbten Zellen", value: $state.value, unit: "%", range: 0...100)
                    } footer: {
                        Text("Optional. Steht im Befund, zum Beispiel „90 %“.")
                            .foregroundStyle(Theme.Colors.secondaryText)
                    }
                case .percentDeterminesResult:
                    Section {
                        ProfileNumberField(title: "\(marker.title)-Wert", value: $state.value, unit: "%", range: 0...100)
                    } footer: {
                        Group {
                            if let value = state.value {
                                Text("Damit gilt der Befund als „\(ProfileBiomarkerCatalog.resultTitle(ProfileBiomarkerCatalog.pdl1Result(for: value)))“ (unter 1 % negativ, 1 bis 49 % positiv, ab 50 % hoch).")
                            } else {
                                Label(ProfileWording.pdl1ValueMissing, systemImage: "exclamationmark.triangle")
                            }
                        }
                        .foregroundStyle(Theme.Colors.secondaryText)
                    }
                case .variantText:
                    Section {
                        TextField("Bezeichnung der Mutation", text: $state.variantText, prompt: Text("z. B. G719X"))
                            .textInputAutocapitalization(.characters)
                            .healthDataInput()
                            .frame(minHeight: Theme.minTapTarget)
                    } header: {
                        Text("Mutation")
                    } footer: {
                        Text("Optional. Übernehmen Sie die Bezeichnung aus dem Befund.")
                            .foregroundStyle(Theme.Colors.secondaryText)
                    }
                }
            }
        }
        .navigationTitle(marker.title)
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Weiterer Befund

private struct ProfileOtherBiomarkerPage: View {
    @Binding var row: ProfileOtherBiomarker
    let onDelete: (() -> Void)?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ProfileForm {
            Section {
                TextField("Biomarker", text: $row.marker, prompt: Text("z. B. BRAF"))
                    .textInputAutocapitalization(.characters)
                    .healthDataInput()
                    .frame(minHeight: Theme.minTapTarget)
                if !suggestions.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: Theme.Spacing.s) {
                            ForEach(suggestions, id: \.self) { suggestion in
                                Button(suggestion) { row.marker = suggestion }
                                    .buttonStyle(.bordered)
                                    .frame(minHeight: Theme.minTapTarget)
                                    .accessibilityHint("Übernimmt den Namen")
                            }
                        }
                    }
                }
            } header: {
                Text("Biomarker")
            } footer: {
                Group {
                    if onDelete != nil, !row.isValid {
                        Label("Bitte geben Sie den Namen des Biomarkers ein.", systemImage: "exclamationmark.triangle")
                    }
                }
                .foregroundStyle(Theme.Colors.secondaryText)
            }

            Section {
                Picker("Befund", selection: $row.result) {
                    ForEach(Terminology.biomarkerResults, id: \.self) { result in
                        Text(capitalized(ProfileBiomarkerCatalog.resultTitle(result))).tag(result)
                    }
                }
                .frame(minHeight: Theme.minTapTarget)
                TextField("Variante", text: $row.variant, prompt: Text("z. B. V600E (optional)"))
                    .healthDataInput()
                    .frame(minHeight: Theme.minTapTarget)
            } header: {
                Text("Ergebnis")
            } footer: {
                Text("Übernehmen Sie die Angaben aus dem Befund.")
                    .foregroundStyle(Theme.Colors.secondaryText)
            }

            if let onDelete {
                ProfileRemoveSection(title: "Befund entfernen") {
                    dismiss()
                    onDelete()
                }
            }
        }
        .navigationBarTitleDisplayMode(.inline)
    }

    /// Bekannte Namen, die zur Eingabe passen.
    private var suggestions: [String] {
        let text = row.marker.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return [] }
        return ProfileBiomarkerCatalog.commonMarkers.filter {
            $0.localizedStandardContains(text) && $0.caseInsensitiveCompare(text) != .orderedSame
        }
    }

    private func capitalized(_ text: String) -> String {
        text.prefix(1).uppercased() + text.dropFirst()
    }
}
