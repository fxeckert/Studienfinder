//  SavedListView.swift
//  Studienfinder
//
//  Tab „Merkliste“ (Bauplan 6.7). Signatur `SavedListView(model:)` eingefroren (13.4); RootView setzt den
//  `NavigationStack` und das Ziel `TrialRoute`.
//
//  Aufbau (ID `saved.list`):
//  1. Titel „Merkliste“, FIKTIV-Leiste bei Beispiel oder DEBUG-Fixture (genau ein `banner.exampleProfile`)
//  2. Pflicht-Banner in voller Form (Regel 6.0), darunter die Katalog-Banner
//  3. leer: „Noch nichts gemerkt“ mit „Studien entdecken“ (ID `saved.empty`)
//  4. Karten in der Reihenfolge von `savedTrialIDs` (zuletzt gemerkt zuerst; nie nach Status oder Zahlen), mit
//     Status-Chip, bei „Wahrscheinlich nicht passend“/„Anderer Krankheitsbereich“ mit Kurzgrund (IDs `saved.card.<NCT>`).
//     Noch nicht ausgewertet: „Wird ausgewertet …“ ohne Status und Ort. Nicht mehr im Datenstand: Karte mit
//     „Entfernen“ (ID `saved.remove.<NCT>`).
//  5. „Fürs Arztgespräch“: „Fragen fürs Arztgespräch“ (ID `saved.questions`) und „Liste teilen oder drucken“
//     (ID `saved.share`; im Beispiel gesperrt mit „Mit eigenem Profil verfügbar“, Entscheidung E3:
//     `ListRowLabel(isLocked: true)` im Stil `.lockedRow`, damit das System die Zeile nicht zusätzlich abblendet).

import SwiftUI
import StudienfinderCore

struct SavedListView: View {
    let model: AppModel

    @ScaledMetric(relativeTo: .callout) private var pictogramSize: CGFloat = 52

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: Theme.Spacing.m) {
                MandatoryNoticeBanner(dataAsOf: model.dataAsOf)
                // Die Katalog-Banner bringen ihren eigenen Seitenrand mit (gedacht für eine angeheftete Leiste).
                CatalogBanners(model: model)
                    .padding(.horizontal, -Theme.Spacing.l)
                let items = model.savedItems
                if items.isEmpty {
                    EmptyStateView(
                        title: SavedWording.emptyTitle,
                        text: SavedWording.emptyText,
                        actionTitle: SavedWording.discover
                    ) {
                        model.selectedTab = .discover
                    } illustration: {
                        EmptyScene(.saved)
                    }
                    .accessibilityElement(children: .contain)
                    .accessibilityIdentifier("saved.empty")
                } else {
                    ForEach(items) { item in
                        card(item)
                    }
                    doctorSection(items)
                }
            }
            .padding(.horizontal, Theme.Spacing.l)
            .padding(.top, Theme.Spacing.s)
            .padding(.bottom, Theme.Spacing.xl)
            .readableContentWidth()
        }
        .background(Palette.page)
        .navigationTitle(SavedWording.title)
        // Über der FIKTIV-Leiste zeichnet iOS 26 keinen großen Titel (4.5), deshalb dann der kleine.
        .navigationBarTitleDisplayMode(model.showsFictionalMarker ? .inline : .large)
        .accessibilityIdentifier("saved.list")
        .exampleProfileMarker(model.showsFictionalMarker)
    }

    // MARK: Cards

    @ViewBuilder private func card(_ item: SavedTrialItem) -> some View {
        if item.trial != nil {
            TrialCardLink(
                model: model,
                card: TrialCardModel(trial: item.trial, match: item.match),
                showsStatusChip: true,
                linkIdentifier: "saved.row",
                containerIdentifier: "saved.card.\(item.nctId)"
            )
        } else {
            goneCard(item.nctId)
        }
    }

    /// Nicht mehr im Datenstand: kein Link, nur Entfernen.
    private func goneCard(_ nctId: String) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.card)
        return VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            HStack(alignment: .top, spacing: Theme.Spacing.s10) {
                OrganPictogram(.allgemein)
                    .frame(width: min(pictogramSize, 72), height: min(pictogramSize, 72))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                    Text(verbatim: nctId)
                        .font(Typo.cardTitle)
                        .foregroundStyle(Palette.ink)
                    Text(SavedWording.gone)
                        .font(Typo.meta)
                        .foregroundStyle(Palette.inkSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .accessibilityElement(children: .combine)
            Button(SavedWording.remove) {
                Task { await model.removeSaved(nctId) }
            }
            .buttonStyle(.secondary)
            .accessibilityLabel(SavedWording.removeAccessibility(nctId))
            .accessibilityIdentifier("saved.remove.\(nctId)")
        }
        .padding(Theme.Spacing.m)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(shape.fill(Palette.card))
        .overlay(shape.strokeBorder(Palette.border, lineWidth: Theme.Stroke.hairline))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("saved.card.\(nctId)")
    }

    // MARK: Fürs Arztgespräch

    @ViewBuilder private func doctorSection(_ items: [SavedTrialItem]) -> some View {
        let questionCount = SavedNotes.questionCount(items)
        Text(SavedWording.doctorSection)
            .font(Typo.cardTitle)
            .foregroundStyle(Palette.ink)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, Theme.Spacing.l)
            .accessibilityAddTraits(.isHeader)

        NavigationLink {
            DoctorQuestionsView(model: model)
        } label: {
            ListRowLabel(
                title: SavedWording.questions,
                count: questionCount,
                countLabel: SavedWording.questionCount(questionCount),
                symbol: .question
            )
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("saved.questions")

        if model.isExampleProfile {
            // Gesperrt (E3): Die Zeile bleibt sichtbar, ist aber ein deaktivierter Knopf ohne Ziel. `.lockedRow` statt
            // `.plain`, sonst blendete das System die Zeile zusätzlich ab (Kontrast nur noch rund 2,1–2,4:1).
            Button {} label: {
                ListRowLabel(
                    title: SavedWording.share,
                    subtitle: SavedWording.shareOwnProfileOnly,
                    systemImage: "square.and.arrow.up",
                    isLocked: true
                )
            }
            .buttonStyle(.lockedRow)
            .disabled(true)
            .accessibilityIdentifier("saved.share")
        } else {
            NavigationLink {
                SavedListShareView(model: model)
            } label: {
                ListRowLabel(title: SavedWording.share, systemImage: "square.and.arrow.up")
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("saved.share")
        }
    }
}
