//  SavedListShareView.swift
//  Studienfinder
//
//  „Liste teilen oder drucken“ (Bauplan 6.7), ID `savedShare.view`, mit FIKTIV-Leiste (4.5).
//  • Beispielprofil: nur Hinweis und „Eigenes Profil anlegen“ – das fiktive Beispiel verlässt die App nicht (E3).
//  • Leere Merkliste: „Noch nichts gemerkt“ ohne Knöpfe zum Teilen.
//  • Sonst: Hinweis oben (`NoticeBox`, sand), Schalter „Einordnung mit Grund, Entfernungen und meine Notizen einfügen“
//    (Standard aus, ID `saved.share.personal`), Vorschau des Texts – nicht bearbeitbar und **nicht auswählbar** (eine
//    auswählbare Vorschau umginge das lokale Kopieren) – und unten „Teilen“ (ID `saved.share.send`), „Drucken“
//    (`UIPrintInteractionController`) und „Kopieren“ (nur über `PrivatePasteboard.copy`, lokal, Ablauf 10 Minuten).
//    „Teilen“ zeigt das Teilen-Menü des Systems **ohne** die Aktion „Kopieren“ (`ShareSheet.makeController`,
//    `excludedActivityTypes = [.copyToPasteboard]`). Ein `ShareLink` böte sie immer an; sie schriebe in die allgemeine
//    Zwischenablage ohne `.localOnly` und ohne Ablauf, der Text ginge also über die universelle Zwischenablage auf
//    andere Geräte und bliebe unbegrenzt dort (Spec Z. 170, Bauplan 6.7). Kopieren geht nur über „Kopieren“ unten.
//    Ab AX-Größen stehen „Drucken“ und „Kopieren“ unter der Vorschau; nur „Teilen“ bleibt in der Leiste.
//  Der Text kommt aus `SavedListComposer` (Ich-Form, Standard ohne direkte Profilwerte).

import SwiftUI
import UIKit
import StudienfinderCore

struct SavedListShareView: View {
    let model: AppModel

    @State private var includePersonal = false
    @State private var confirmation: String?
    /// Text, den das Teilen-Menü gerade zeigen soll (`nil`: kein Menü offen).
    @State private var shareRequest: String?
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
                    NoticeBox(SavedWording.shareExampleText, systemImage: "exclamationmark.bubble")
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
                    NoticeBox(SavedWording.shareWarning, systemImage: "exclamationmark.bubble")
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
                Button(SavedWording.shareSend) {
                    shareRequest = text
                }
                .buttonStyle(.primaryBar)
                .accessibilityIdentifier("saved.share.send")
                if !dynamicTypeSize.isAccessibilitySize {
                    secondaryButtons(text)
                }
            }
            .background {
                ShareSheetPresenter(request: $shareRequest)
                    .accessibilityHidden(true)
            }
        }
    }

    /// „Drucken“ und „Kopieren“. Ab AX-Größen stehen sie ohnehin unter der Vorschau; die Markierung als Zweitaktion
    /// hält zusätzlich die Regel der Leiste ein (hochkant ab AX5 nur der Hauptknopf in der Leiste, BottomActionBar).
    @ViewBuilder private func secondaryButtons(_ text: String) -> some View {
        Button(SavedWording.sharePrint) { printList(text) }
            .buttonStyle(.secondary)
            .accessibilityIdentifier("saved.share.print")
            .actionBarSecondary()
        Button(SavedWording.shareCopy) { copy(text) }
            .buttonStyle(.secondary)
            .accessibilityIdentifier("saved.share.copy")
            .actionBarSecondary()
    }

    private var shareText: String {
        let items = model.savedItems
        let notes = Dictionary(uniqueKeysWithValues: items.map { ($0.nctId, SavedNotes.notes(model: model, item: $0)) })
        return SavedListComposer.text(
            items: items, dataAsOf: model.dataAsOf, includePersonal: includePersonal
        ) { notes[$0] ?? [] }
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

// MARK: - Teilen-Menü ohne „Kopieren“

/// Teilen-Menü des Systems für den Text der Merkliste. „Kopieren“ (`.copyToPasteboard`) ist ausgeschlossen: Die Aktion
/// schriebe in `UIPasteboard.general` ohne `.localOnly` und ohne `.expirationDate`. Kopieren geht nur über
/// `PrivatePasteboard.copy` (lokal, Ablauf 10 Minuten). Statische Fabrik, damit ein Modultest den Ausschluss prüfen kann.
@MainActor
enum ShareSheet {
    static func makeController(text: String) -> UIActivityViewController {
        let controller = UIActivityViewController(activityItems: [text], applicationActivities: nil)
        controller.excludedActivityTypes = [.copyToPasteboard]
        return controller
    }
}

/// Unsichtbarer Anker im Hintergrund der Teilen-Seite: Sobald `request` einen Text trägt, zeigt er das Teilen-Menü
/// (`ShareSheet.makeController`) von seinem eigenen View-Controller aus; schließt die Person es, wird `request` wieder
/// `nil`. Auf dem iPad hängt das Popover am Anker (die App läuft nur auf dem iPhone, der Wert schadet dort nicht).
private struct ShareSheetPresenter: UIViewControllerRepresentable {
    @Binding var request: String?

    @MainActor final class Coordinator {
        /// Ein Menü ist offen oder wird gerade geöffnet; verhindert ein zweites bei erneuter Aktualisierung.
        var isPresenting = false
    }

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeUIViewController(context: Context) -> UIViewController {
        let controller = UIViewController()
        controller.view.backgroundColor = .clear
        controller.view.isUserInteractionEnabled = false
        return controller
    }

    func updateUIViewController(_ controller: UIViewController, context: Context) {
        let coordinator = context.coordinator
        guard let text = request, !coordinator.isPresenting else { return }
        coordinator.isPresenting = true
        let request = $request
        let sheet = ShareSheet.makeController(text: text)
        sheet.completionWithItemsHandler = { _, _, _, _ in
            coordinator.isPresenting = false
            request.wrappedValue = nil
        }
        if let popover = sheet.popoverPresentationController {
            popover.sourceView = controller.view
            popover.sourceRect = CGRect(x: controller.view.bounds.midX, y: controller.view.bounds.maxY, width: 0, height: 0)
        }
        // Nicht mitten in der Aktualisierung der Ansicht präsentieren.
        Task { @MainActor in
            guard controller.view.window != nil else {
                coordinator.isPresenting = false
                request.wrappedValue = nil
                return
            }
            controller.present(sheet, animated: true)
        }
    }
}
