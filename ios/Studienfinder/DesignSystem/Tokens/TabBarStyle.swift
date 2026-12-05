//  TabBarStyle.swift
//  Studienfinder
//
//  Farben der nativen Tab-Leiste (Bauplan 4.3, A14). Kein Nachbau: Die Leiste bleibt die des Systems, nur
//  Hintergrund, obere Linie und Symbolfarben werden gesetzt. Aufruf einmal beim Start in
//  `AppDelegate.application(_:didFinishLaunchingWithOptions:)`, also vor dem Aufbau der Leiste.
//  Ab iOS 26 kann das System Teile davon übersteuern (Glas); das ist akzeptiert, solange der Kontrast ≥ 3:1 bleibt.

import SwiftUI
import UIKit

enum TabBarStyle {
    @MainActor static func apply() {
        let appearance = makeAppearance()
        let tabBar = UITabBar.appearance()
        tabBar.standardAppearance = appearance
        tabBar.scrollEdgeAppearance = appearance
    }

    /// Hintergrund card, obere Linie border, inaktiv inkSecondary (statt Systemgrau mit nur 3,26:1), aktiv accent.
    /// Alle Farben sind dynamische `UIColor`, schalten also mit Hell/Dunkel und „Kontrast erhöhen“ um.
    @MainActor static func makeAppearance() -> UITabBarAppearance {
        let appearance = UITabBarAppearance()
        appearance.configureWithOpaqueBackground()
        appearance.backgroundColor = UIColor(Palette.card)
        appearance.shadowColor = UIColor(Palette.border)

        let normal = UIColor(Palette.inkSecondary)
        let selected = UIColor(Palette.accent)
        for item in [appearance.stackedLayoutAppearance, appearance.inlineLayoutAppearance,
                     appearance.compactInlineLayoutAppearance] {
            item.normal.iconColor = normal
            item.normal.titleTextAttributes = [.foregroundColor: normal]
            item.selected.iconColor = selected
            item.selected.titleTextAttributes = [.foregroundColor: selected]
        }
        return appearance
    }
}
