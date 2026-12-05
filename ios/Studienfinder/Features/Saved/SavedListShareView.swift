//  SavedListShareView.swift
//  Studienfinder
//
//  „Liste teilen oder drucken“ (Bauplan 6.7), ID `savedShare.view`, mit FIKTIV-Leiste (4.5).
//  • Beispielprofil: nur Hinweis und „Eigenes Profil anlegen“ – das fiktive Beispiel verlässt die App nicht (E3).
//  • Leere Merkliste: „Noch nichts gemerkt“ ohne Knöpfe zum Teilen.
//  • Sonst: Hinweis oben (sand), Schalter „Einordnung mit Grund, Entfernungen und meine Notizen einfügen“ (Standard
//    aus, ID `saved.share.personal`), Vorschau des Texts – nicht bearbeitbar und **nicht auswählbar** (eine auswählbare
//    Vorschau umginge das lokale Kopieren) – und unten „Teilen“ (`ShareLink`, ID `saved.share.send`), „Drucken“
//    (`UIPrintInteractionController`) und „Kopieren“ (nur über `PrivatePasteboard.copy`, lokal, Ablauf 10 Minuten).
//    Ab AX-Größen stehen „Drucken“ und „Kopieren“ unter der Vorschau; nur „Teilen“ bleibt in der Leiste.
//  Der Text kommt aus `SavedListComposer` (Ich-Form, Standard ohne direkte Profilwerte).

import SwiftUI
import UIKit
import StudienfinderCore

struct SavedListShareView: View {
    let model: AppModel

    @State private var includePersonal = false
    @State private var confirmation: String?
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        content
            .background(Palette.page)
            .navigationTitle(SavedWording.share)
            .navigationBarTitleDisplayMode(.inline)
            // Container: sonst erbten die Knöpfe der Leiste die ID der Seite.
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("savedShare.view")
            .exampleProfileMarker(model.showsFictionalMarker)
    }

    @ViewBuilder private var content: some View {
        if model.isExampleProfile {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Spacing.l) {
                    notice(SavedWording.shareExampleText)
                    StartOwnProfileButton(model: model, style: .primary)
                }
                .padding(Theme.Spacing.l)
                .readableContentWidth()
            }
        } else if model.savedItems.isEmpty {
            ScrollView {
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
                .accessibilityIdentifier("savedShare.empty")
                .readableContentWidth()
            }
        } else {
            let text = shareText
            ActionBarScrollView {
                VStack(alignment: .leading, spacing: Theme.Spacing.l) {
                    notice(SavedWording.shareWarning)
                        .accessibilityIdentifier("saved.share.warning")
                    Toggle(isOn: $includePersonal) {
                        Text(SavedWording.sharePersonalToggle)
                            .font(Typo.cardTitle)
                            .foregroundStyle(Palette.ink)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .tint(Palette.accent)
                    .frame(minHeight: Theme.MinHeight.tap)
                    .accessibilityIdentifier("saved.share.personal")
                    preview(text)
                    if dynamicTypeSize.isAccessibilitySize {
                        // Ab AX-Größen nähmen drei gestapelte Knöpfe die halbe Höhe ein: nur „Teilen“ bleibt unten.
                        secondaryButtons(text)
                    }
                    if let confirmation {
                        Text(confirmation)
                            .font(Typo.secondary)
                            .foregroundStyle(Palette.inkSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("saved.share.copied")
                    }
                }
                .padding(Theme.Spacing.l)
                .readableContentWidth()
            } bar: {
                ShareLink(item: text) {
                    Text(SavedWording.shareSend)
                }
                .buttonStyle(.primaryBar)
                .accessibilityIdentifier("saved.share.send")
                if !dynamicTypeSize.isAccessibilitySize {
                    secondaryButtons(text)
                }
            }
        }
    }

    /// „Drucken“ und „Kopieren“.
    @ViewBuilder private func secondaryButtons(_ text: String) -> some View {
        Button(SavedWording.sharePrint) { printList(text) }
            .buttonStyle(.secondary)
            .accessibilityIdentifier("saved.share.print")
        Button(SavedWording.shareCopy) { copy(text) }
            .buttonStyle(.secondary)
            .accessibilityIdentifier("saved.share.copy")
    }

    private var shareText: String {
        let items = model.savedItems
        let notes = Dictionary(uniqueKeysWithValues: items.map { ($0.nctId, SavedNotes.notes(model: model, item: $0)) })
        return SavedListComposer.text(
            items: items, dataAsOf: model.dataAsOf, includePersonal: includePersonal
        ) { notes[$0] ?? [] }
    }

    /// Hinweis auf sand, wie das Pflicht-Banner (Hinweiskasten, Bauplan 6.4 Nr. 7).
    private func notice(_ text: String) -> some View {
        HStack(alignment: .top, spacing: Theme.Spacing.s10) {
            Image(systemName: "exclamationmark.bubble")
                .font(Typo.cardTitle)
                .foregroundStyle(Palette.ink)
                .accessibilityHidden(true)
            Text(text)
                .font(Typo.secondary)
                .foregroundStyle(Palette.ink)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(Theme.Spacing.m)
        .background(RoundedRectangle(cornerRadius: Theme.Radius.bar).fill(Palette.sand))
        .accessibilityElement(children: .combine)
    }

    /// Vorschau: nur lesen, nicht auswählbar (kein `.textSelection`).
    private func preview(_ text: String) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.card)
        return VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            Text(SavedWording.sharePreview)
                .font(Typo.bannerTitle)
                .foregroundStyle(Palette.ink)
                .accessibilityAddTraits(.isHeader)
            Text(verbatim: text)
                .font(Typo.footnote)
                .foregroundStyle(Palette.ink)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityIdentifier("saved.share.preview")
        }
        .padding(Theme.Spacing.m)
        .background(shape.fill(Palette.card))
        .overlay(shape.strokeBorder(Palette.border, lineWidth: Theme.Stroke.hairline))
    }

    private func copy(_ text: String) {
        PrivatePasteboard.copy(text)
        confirmation = SavedWording.copied
    }

    /// Systemdruck als einfacher Text (kein PDF, keine Datei auf dem Gerät). Fehler meldet der Druckdialog selbst.
    private func printList(_ text: String) {
        let controller = UIPrintInteractionController.shared
        let info = UIPrintInfo.printInfo()
        info.outputType = .general
        info.jobName = SavedWording.printJobName
        controller.printInfo = info
        let formatter = UISimpleTextPrintFormatter(text: text)
        formatter.perPageContentInsets = UIEdgeInsets(top: 54, left: 54, bottom: 54, right: 54)
        controller.printFormatter = formatter
        controller.present(animated: true, completionHandler: nil)
    }
}
