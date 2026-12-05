//  ExampleProfileMarker.swift
//  Studienfinder
//
//  FIKTIV-Leiste, solange ein fiktives Beispielprofil oder (DEBUG) die Fixture läuft (Bauplan 2.4, 4.5, 11.2, 11.3).
//  Verschoben aus App/RootView.swift. Bleibt eine gepinnte Leiste unter der Navigationsleiste (`safeAreaBar` ab
//  iOS 26, sonst `safeAreaInset`), nicht in der Navigationsleiste: Sie wächst mit Dynamic Type und verdrängt den
//  Seitentitel nicht. Inhalt: „FIKTIV“ + „Frau A., 61, Lungenkrebs – keine echten Patientendaten“, ab AX-Größen
//  „FIKTIV“ + „Frau A.“. VoiceOver liest immer den vollen Text. ID `banner.exampleProfile`.
//  Aufrufer übergeben `model.showsFictionalMarker`.

import SwiftUI

/// Die Leiste selbst; Person und Art (Beispiel oder Fixture) kommen aus dem `AppModel` der Umgebung.
struct ExampleProfileStrip: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        FictionalBadge(personLine: visibleText)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Theme.Spacing.l)
            .padding(.vertical, Theme.Spacing.s)
            // Deckend: Die Liste scrollt darunter durch und darf den Text nicht durchscheinen lassen.
            .background(Palette.page)
            .overlay(alignment: .bottom) {
                Rectangle()
                    .fill(Palette.border)
                    .frame(height: Theme.Stroke.hairline)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(accessibilityText)
            .accessibilityIdentifier("banner.exampleProfile")
    }

    /// Sichtbarer Text neben „FIKTIV“.
    private var visibleText: String {
        if model.isFixtureProfile && !model.isExampleProfile {
            return Wording.Example.fixtureMarker
        }
        if dynamicTypeSize.isAccessibilitySize, let shortName = model.exampleShortName {
            return shortName
        }
        if let personLine = model.examplePersonLine {
            return Wording.Example.marker(personLine: personLine)
        }
        return Wording.exampleBanner
    }

    /// VoiceOver: immer der volle Text.
    private var accessibilityText: String {
        if model.isFixtureProfile && !model.isExampleProfile {
            return Wording.Example.fixtureMarker
        }
        return Wording.Example.badgeAccessibilityLabel(personLine: model.examplePersonLine)
    }
}

extension View {
    /// Pinnt die FIKTIV-Leiste unter die Navigationsleiste, solange `isActive` – an jedem Screen mit Profil- oder
    /// Studieninhalt, weil eine Leiste an der Wurzel eines Stacks nicht auf gepushte Screens übergeht.
    @ViewBuilder
    func exampleProfileMarker(_ isActive: Bool) -> some View {
        if #available(iOS 26.0, *) {
            safeAreaBar(edge: .top, spacing: 0) {
                if isActive { ExampleProfileStrip() }
            }
        } else {
            safeAreaInset(edge: .top, spacing: 0) {
                if isActive { ExampleProfileStrip() }
            }
        }
    }
}
