//  DiscoverView.swift
//  Studienfinder
//
//  Tab „Entdecken“ (Bauplan 6.2). Signatur `DiscoverView(model:)` eingefroren (13.4); RootView setzt den
//  `NavigationStack`, das Ziel `TrialRoute` und `pendingTrialRoute`. P3 ersetzt den Inhalt komplett.
//
//  P0-Platzhalter: die bisherige Ergebnisliste (`ResultsView`, IDs `results.*`) mit den aus RootView verschobenen
//  Katalog-Bannern (`ResultsTopBanners`) und der FIKTIV-Leiste bei Beispiel oder DEBUG-Fixture (4.5). Die Leiste kommt
//  jetzt aus dem Design-System (`exampleProfileMarker`) und steht über den Katalog-Bannern.

import SwiftUI

struct DiscoverView: View {
    let model: AppModel

    var body: some View {
        ResultsView(model: model)
            .resultsTopBanners(model: model)
            .exampleProfileMarker(model.showsFictionalMarker)
    }
}

/// Katalog-Banner über den Ergebnissen (abgelaufener Datenstand, unvollständiger Katalog, eingeschränkter Betrieb,
/// Hinweise aus dem Manifest).
private struct ResultsTopBanners: View {
    let model: AppModel

    var body: some View {
        CatalogBanners(model: model)
    }
}

private extension View {
    /// Pinnt die Banner unter die Navigationsleiste. Ab iOS 26 als safe-area bar, damit der Scroll-Kanteneffekt sie
    /// lesbar hält, während die Liste darunter scrollt; ältere Systeme nutzen einen einfachen Einschub.
    /// iOS 26 zeichnet über einer oberen Leiste keinen großen Titel, deshalb dort der kleine Titel.
    @ViewBuilder
    func resultsTopBanners(model: AppModel) -> some View {
        if #available(iOS 26.0, *) {
            safeAreaBar(edge: .top, spacing: 0) {
                ResultsTopBanners(model: model)
            }
            .navigationBarTitleDisplayMode(.inline)
        } else {
            safeAreaInset(edge: .top, spacing: 0) {
                ResultsTopBanners(model: model)
            }
        }
    }
}
