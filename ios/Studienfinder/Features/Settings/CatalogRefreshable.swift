//  CatalogRefreshable.swift
//  Studienfinder
//
//  Pull-to-Refresh für den Studienkatalog (Befund vollstaendigkeit-5): nur, wenn ein Katalogserver eingerichtet ist,
//  sonst gäbe es nichts zu laden. Ein gemeinsamer Modifier für Einstellungen und „Entdecken“ statt zweier gleicher
//  Kopien (`CatalogRefreshable` hier, `DiscoverRefreshable` in DiscoverView.swift). Hängt nur vom `AppModel` ab und
//  ist für `DesignSystem/Components/` gedacht.

import SwiftUI

extension View {
    /// `.refreshable { await model.refreshCatalog() }`, solange `model.canRefreshCatalog` gilt.
    func catalogRefreshable(_ model: AppModel) -> some View {
        modifier(CatalogRefreshModifier(model: model))
    }
}

private struct CatalogRefreshModifier: ViewModifier {
    let model: AppModel

    func body(content: Content) -> some View {
        if model.canRefreshCatalog {
            content.refreshable { await model.refreshCatalog() }
        } else {
            content
        }
    }
}
