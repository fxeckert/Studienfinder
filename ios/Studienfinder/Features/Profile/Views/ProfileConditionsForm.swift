//  ProfileConditionsForm.swift
//  Studienfinder
//
//  „Weitere Erkrankungen“: Liste aus der Diagnosenliste mit Status (besteht, früher, habe ich nicht) und
//  optionalen Datumsangaben.

import SwiftUI

struct ProfileConditionsForm: View {
    @Binding var draft: ProfileConditionsDraft
    /// Codes der Grunderkrankung (nicht noch einmal anbieten)
    let primaryCodes: Set<String>
    @State private var isAdding = false

    var body: some View {
        ProfileForm {
            Section {
                if draft.rows.isEmpty {
                    Text(ProfileWording.otherConditionsEmpty)
                        .foregroundStyle(Theme.Colors.secondaryText)
                }
                ForEach(draft.rows) { row in
                    NavigationLink {
                        ProfileOtherConditionPage(row: $draft.rows.profileElement(id: row.id, fallback: row)) {
                            draft.remove(id: row.id)
                        }
                    } label: {
                        ProfileOtherConditionRow(row: row)
                    }
                }
                .onDelete { offsets in
                    draft.rows.remove(atOffsets: offsets)
                }
                ProfileAddButton(title: "Erkrankung hinzufügen") { isAdding = true }
                    .accessibilityIdentifier("profile.conditions.add")
            } footer: {
                Text(ProfileWording.otherConditionsFooter)
                    .foregroundStyle(Theme.Colors.secondaryText)
            }
        }
        .sheet(isPresented: $isAdding) {
            ProfileDiagnosisPickerSheet(
                title: "Erkrankung hinzufügen",
                excludedCodes: draft.usedCodes.union(primaryCodes)
            ) { entry in
                draft.add(entry)
            }
        }
    }
}

private struct ProfileOtherConditionRow: View {
    let row: ProfileOtherCondition

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
            Text(row.label)
                .font(.body.weight(.semibold))
                .fixedSize(horizontal: false, vertical: true)
            Label(statusText, systemImage: row.status.systemImage)
                .font(.subheadline)
                .foregroundStyle(Theme.Colors.secondaryText)
        }
        .padding(.vertical, Theme.Spacing.xxs)
        .accessibilityElement(children: .combine)
    }

    private var statusText: String {
        switch row.status {
        case .active:
            row.onsetDate.map { "\(row.status.title), seit \(ProfileDates.display($0))" } ?? row.status.title
        case .past:
            row.abatementDate.map { "\(row.status.title), bis \(ProfileDates.display($0))" } ?? row.status.title
        case .refuted:
            row.status.title
        }
    }
}

private struct ProfileOtherConditionPage: View {
    @Binding var row: ProfileOtherCondition
    let onDelete: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ProfileForm {
            Section {
                ProtectedTextField(accessibilityLabel: "Bezeichnung", text: $row.label)
            } header: {
                Text("Bezeichnung")
            } footer: {
                Group {
                    if row.label.trimmingCharacters(in: .whitespaces).isEmpty {
                        Label("Bitte geben Sie eine Bezeichnung ein.", systemImage: "exclamationmark.triangle")
                    } else if let code = row.code {
                        Text("ICD-10-GM: \(code)")
                    }
                }
                .foregroundStyle(Theme.Colors.secondaryText)
            }

            Section("Status") {
                ForEach(ProfileOtherCondition.Status.allCases) { status in
                    ProfileChoiceRow(title: status.title, detail: status.detail, isSelected: row.status == status) {
                        row.status = status
                    }
                }
            }

            if row.status != .refuted {
                Section {
                    ProfileDateField(title: "Beginn", iso: $row.onsetDate)
                    if row.status == .past {
                        ProfileDateField(title: "Ende", iso: $row.abatementDate)
                    }
                } header: {
                    Text("Zeitraum")
                } footer: {
                    Text("Optional. \(ProfileWording.dateHint)")
                        .foregroundStyle(Theme.Colors.secondaryText)
                }
            }

            ProfileRemoveSection(title: "Erkrankung entfernen") {
                dismiss()
                onDelete()
            }
        }
        .navigationTitle(row.label)
        .navigationBarTitleDisplayMode(.inline)
    }
}
