//  ProfileReadOnlySection.swift
//  Studienfinder
//
//  Nur-Lese-Ansicht eines Profilabschnitts für fiktive Beispielprofile (statt eines deaktivierten Formulars mit
//  hellgrauen, kaum lesbaren Zeilen): oben der Beispielhinweis mit „Eigenes Profil anlegen“, darunter je Angabe eine
//  `SummaryRow` mit Kurzlabel und gespeichertem Wert in voller Schriftfarbe. Die Zeilen kommen aus dem Fragenkatalog
//  von „Mein Weg“ (`editorSection`, Antworttext wie im Steckbrief); Listen (weitere Erkrankungen, Laborwerte,
//  Behandlungen, weitere Biomarker) stehen je Eintrag da. IDs: `profile.readOnly`, Zeilen `profile.readOnly.row`.

import SwiftUI
import StudienfinderCore

struct ProfileReadOnlySection: View {
    let model: AppModel
    let section: ProfileSection

    var body: some View {
        Group {
            if let context = PathFlowController.context(of: model) {
                content(Self.rows(for: section, context: context))
            } else {
                ContentUnavailableView(
                    ProfileWording.noProfileTitle,
                    systemImage: "person.crop.circle.badge.questionmark",
                    description: Text(ProfileWording.noProfileBody)
                )
            }
        }
        .background(Palette.page)
        .navigationTitle(section.title)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func content(_ rows: [Row]) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.l) {
                ProfileExampleNotice(model: model)
                    .sfCard(padding: Theme.Spacing.l)
                VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                    if rows.isEmpty {
                        SummaryRow(title: ProfileWording.readOnlyEmpty, detail: "")
                    }
                    ForEach(rows) { row in
                        SummaryRow(title: row.title, detail: row.detail)
                            .accessibilityIdentifier("profile.readOnly.row")
                    }
                }
            }
            .padding(Theme.Spacing.l)
            .frame(maxWidth: .infinity, alignment: .leading)
            .readableContentWidth()
        }
        .accessibilityIdentifier("profile.readOnly")
    }

    // MARK: Zeilen

    struct Row: Identifiable, Hashable {
        let id: String
        let title: String
        let detail: String
    }

    /// Zeilen eines Abschnitts: anwendbare Fragen mit diesem Detail-Editor, Listen je Eintrag.
    static func rows(for section: ProfileSection, context: PathContext) -> [Row] {
        let profile = context.profile
        var rows: [Row] = []
        for question in PathQuestionCatalog.ordered where question.editorSection == section && question.isApplicable(context) {
            let items = listRows(for: question.id, profile: profile)
            if items.isEmpty {
                rows.append(Row(id: question.id, title: question.shortLabel, detail: question.answerText(context)))
            } else {
                rows += items
            }
        }
        if section == .biomarkers {
            rows += ProfileBiomarkerDraft(profile: profile).others.enumerated().map { index, other in
                Row(id: "biomarker.\(index)", title: other.marker, detail: ProfileBiomarkerForm.otherText(other))
            }
        }
        return rows
    }

    /// Einträge eines Listen-Screens; leer = die Frage selbst als Zeile.
    private static func listRows(for questionID: String, profile: Profile) -> [Row] {
        switch questionID {
        case "disease.otherConditions":
            return ProfileConditionsDraft(profile: profile).rows.enumerated().map { index, row in
                Row(id: "condition.\(index)", title: row.label, detail: row.status.title)
            }
        case "findings.labs":
            return ProfileLabsDraft(profile: profile).entries.enumerated().map { index, entry in
                let date = entry.date.map(ProfileDates.display)
                return Row(id: "lab.\(index)", title: entry.name,
                           detail: [entry.valueText, date].compactMap { $0 }.joined(separator: " · "))
            }
        case "therapies.list":
            return profile.therapies.enumerated().map { index, therapy in
                let line = ProfileTherapyLine(therapy: therapy)
                return Row(id: "therapy.\(index)", title: line.effectiveLabel, detail: line.periodText)
            }
        default:
            return []
        }
    }
}
