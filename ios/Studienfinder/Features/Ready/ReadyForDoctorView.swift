//  ReadyForDoctorView.swift
//  Studienfinder
//
//  Zielknoten „Bereit fürs Arztgespräch“ (Bauplan 6.8), gepusht von „Mein Weg“ (`path.goal`). Signatur
//  `ReadyForDoctorView(model:)` eingefroren (13.4). ID `ready.view`, FIKTIV-Leiste bei Beispiel oder Fixture (4.5).
//
//  Symbol, Titel, ein Satz und die Checkliste (`ReadyChecklist`, nichts wird zusätzlich gespeichert):
//  • „Mein Weg: {n} von 5 Stationen“ – Haken nur hier und nur bei 5 → zurück zu „Mein Weg“ (ID `ready.path`)
//  • „Merkliste“ mit Zahl, nie ein Haken → Tab „Merkliste“ (ID `ready.saved`)
//  • „Fragen fürs Arztgespräch“ (nur mit gemerkten Studien) → `DoctorQuestionsView` (ID `ready.questions`)
//  • „Liste teilen oder drucken“ (nur mit gemerkten Studien und eigenem Profil) → `SavedListShareView` (ID `ready.share`)

import SwiftUI

struct ReadyForDoctorView: View {
    let model: AppModel

    @Environment(\.dismiss) private var dismiss
    @ScaledMetric(relativeTo: .headline) private var iconSize: CGFloat = 72

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.l) {
                VStack(spacing: Theme.Spacing.m) {
                    StationIcon(.goal, state: .open)
                        .frame(width: min(iconSize, 96), height: min(iconSize, 96))
                        .accessibilityHidden(true)
                    Text(ReadyWording.title)
                        .font(Typo.display)
                        .tracking(Typo.displayTracking)
                        .foregroundStyle(Palette.ink)
                        .accessibilityAddTraits(.isHeader)
                    Text(ReadyWording.text)
                        .font(Typo.body)
                        .lineSpacing(Typo.bodyLineSpacing)
                        .foregroundStyle(Palette.inkSecondary)
                }
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity)
                .padding(.top, Theme.Spacing.s)

                VStack(spacing: Theme.Spacing.s) {
                    ForEach(checklist.rows) { row in
                        rowView(row)
                    }
                }
            }
            .padding(Theme.Spacing.l)
            .readableContentWidth()
        }
        .background(Palette.page)
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("ready.view")
        .exampleProfileMarker(model.showsFictionalMarker)
    }

    private var checklist: ReadyChecklist {
        let completed = model.profile.map {
            PathProgress(
                profile: $0, flow: model.questionFlow, placeName: model.state?.placeName,
                isExample: model.isExampleProfile
            ).completedCount
        } ?? 0
        let items = model.savedItems
        return ReadyChecklist(
            completedStations: completed,
            savedCount: items.count,
            questionCount: SavedNotes.questionCount(items),
            isExample: model.isExampleProfile
        )
    }

    @ViewBuilder private func rowView(_ row: ReadyChecklist.Row) -> some View {
        switch row.kind {
        case .path:
            Button {
                model.selectedTab = .path
                dismiss()
            } label: {
                label(row, systemImage: "signpost.right")
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("ready.path")
        case .saved:
            Button {
                model.selectedTab = .saved
            } label: {
                label(row, systemImage: "bookmark")
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("ready.saved")
        case .questions:
            NavigationLink {
                DoctorQuestionsView(model: model)
            } label: {
                label(row, symbol: .question)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("ready.questions")
        case .share:
            NavigationLink {
                SavedListShareView(model: model)
            } label: {
                label(row, systemImage: "square.and.arrow.up")
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("ready.share")
        }
    }

    private func label(_ row: ReadyChecklist.Row, symbol: RowSymbol.Kind? = nil, systemImage: String? = nil) -> some View {
        ListRowLabel(
            title: row.title,
            subtitle: row.subtitle,
            count: row.count,
            countLabel: row.countLabel,
            symbol: symbol,
            systemImage: systemImage,
            isDone: row.isDone
        )
    }
}
