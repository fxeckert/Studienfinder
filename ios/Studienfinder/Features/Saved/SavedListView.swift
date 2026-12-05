//  SavedListView.swift
//  Studienfinder
//
//  Tab „Merkliste“ (Bauplan 6.7). Signatur `SavedListView(model:)` eingefroren (13.4); RootView setzt den
//  `NavigationStack` und das Ziel `TrialRoute`. P3 ersetzt den Rumpf durch Karten, „Fragen fürs Arztgespräch“ und
//  „Liste teilen oder drucken“.
//
//  P0-Platzhalter: Pflicht-Banner, darunter die Katalog-Banner (A9), und die NCT-Nummern aus `model.savedItems` in
//  der gespeicherten Reihenfolge (zuletzt gemerkt zuerst); Studien im Datenstand öffnen die Studienseite, nicht mehr
//  vorhandene lassen sich entfernen. FIKTIV-Leiste bei Beispiel oder DEBUG-Fixture (4.5).
//  IDs `saved.list`, `saved.card.<NCT>`, `saved.remove.<NCT>`, `saved.empty`.

import SwiftUI

struct SavedListView: View {
    let model: AppModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.m) {
                MandatoryNoticeBanner(dataAsOf: model.dataAsOf)
                CatalogBanners(model: model)
                let items = model.savedItems
                if items.isEmpty {
                    EmptyStateView(title: Strings.emptyTitle, text: nil, actionTitle: Strings.discover) {
                        model.selectedTab = .discover
                    } illustration: {
                        EmptyScene(.saved)
                    }
                    .accessibilityElement(children: .contain)
                    .accessibilityIdentifier("saved.empty")
                } else {
                    ForEach(items) { item in
                        row(item)
                    }
                }
            }
            .padding(Theme.Spacing.l)
            .readableContentWidth()
        }
        .background(Palette.page)
        .navigationTitle(Wording.Tabs.saved)
        // Über der FIKTIV-Leiste zeichnet iOS 26 keinen großen Titel (4.5), deshalb dann der kleine.
        .navigationBarTitleDisplayMode(model.showsFictionalMarker ? .inline : .automatic)
        .accessibilityIdentifier("saved.list")
        .exampleProfileMarker(model.showsFictionalMarker)
    }

    @ViewBuilder private func row(_ item: SavedTrialItem) -> some View {
        if item.trial != nil {
            NavigationLink(value: TrialRoute(nctId: item.nctId)) {
                ListRowLabel(title: item.nctId)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("saved.card.\(item.nctId)")
        } else {
            // Nicht mehr im Datenstand: kein Link, nur Entfernen.
            VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                Text(item.nctId)
                    .font(Typo.cardTitle)
                    .foregroundStyle(Palette.ink)
                Text(Strings.gone)
                    .font(Typo.secondary)
                    .foregroundStyle(Palette.inkSecondary)
                Button(Strings.remove) {
                    Task { await model.removeSaved(item.nctId) }
                }
                .buttonStyle(.secondary)
                .accessibilityIdentifier("saved.remove.\(item.nctId)")
            }
            .fixedSize(horizontal: false, vertical: true)
            .cardStyle()
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("saved.card.\(item.nctId)")
        }
    }

    /// Texte des Platzhalters (die endgültigen Texte schreibt P3).
    private enum Strings {
        static let emptyTitle = "Noch nichts gemerkt"
        static let discover = "Studien entdecken"
        static let gone = "Nicht mehr im aktuellen Datenstand"
        static let remove = "Entfernen"
    }
}
