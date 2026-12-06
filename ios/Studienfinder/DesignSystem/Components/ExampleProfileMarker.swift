//  ExampleProfileMarker.swift
//  Studienfinder
//
//  FIKTIV-Leiste, solange ein fiktives Beispielprofil oder (DEBUG) die Fixture läuft (Bauplan 2.4, 4.5, 11.2, 11.3).
//  Verschoben aus App/RootView.swift. Bleibt eine gepinnte Leiste unter der Navigationsleiste (`safeAreaBar` ab
//  iOS 26, sonst `safeAreaInset`), nicht in der Navigationsleiste: Sie wächst mit Dynamic Type und verdrängt den
//  Seitentitel nicht. Inhalt: „FIKTIV“ + „Frau A., 61, Lungenkrebs – keine echten Patientendaten“, ab AX-Größen
//  die Kurzform „FIKTIV“ + „Frau A.“ (Fixture: „FIKTIV“ + „Testdaten“) in höchstens zwei Zeilen und mit knapperem
//  Rand, damit die angeheftete Leiste bei AX5 nicht einen großen Teil des Screens belegt. VoiceOver liest immer den
//  vollen Text. ID `banner.exampleProfile`.
//  Aufrufer übergeben `model.showsFictionalMarker`; ohne `AppModel`-Parameter liest `exampleProfileMarker()` das
//  Modell aus der Umgebung (für Unterseiten und Sheets, z. B. im Frage-Sheet).

import SwiftUI

/// Die Leiste selbst; Person und Art (Beispiel oder Fixture) kommen aus dem `AppModel` der Umgebung.
struct ExampleProfileStrip: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var isAX: Bool { dynamicTypeSize.isAccessibilitySize }

    var body: some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Theme.Spacing.l)
            .padding(.vertical, isAX ? Theme.Spacing.xs : Theme.Spacing.s)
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

    @ViewBuilder private var content: some View {
        if isAX {
            // Kurzform: höchstens zwei Zeilen; reicht der Platz nicht, wird die Schrift kleiner statt höher.
            HStack(spacing: Theme.Spacing.s) {
                FictionalBadge()
                if let shortText {
                    Text(shortText)
                        .font(Typo.secondary)
                        .foregroundStyle(Palette.inkSecondary)
                        .lineLimit(2)
                        .minimumScaleFactor(0.5)
                }
            }
        } else {
            FictionalBadge(personLine: visibleText)
        }
    }

    private var isFixtureOnly: Bool { model.isFixtureProfile && !model.isExampleProfile }

    /// Sichtbarer Text neben „FIKTIV“.
    private var visibleText: String {
        if isFixtureOnly {
            return Wording.Example.fixtureMarker
        }
        if let personLine = model.examplePersonLine {
            return Wording.Example.marker(personLine: personLine)
        }
        return Wording.exampleBanner
    }

    /// Kurzform ab AX-Größen neben „FIKTIV“: „Testdaten“ bzw. „Frau A.“; ohne Kurznamen nur „FIKTIV“.
    private var shortText: String? {
        if isFixtureOnly {
            return Wording.Example.fixtureMarkerShort
        }
        return model.exampleShortName
    }

    /// VoiceOver: immer der volle Text.
    private var accessibilityText: String {
        if isFixtureOnly {
            return Wording.Example.fixtureMarker
        }
        return Wording.Example.badgeAccessibilityLabel(personLine: model.examplePersonLine)
    }
}

/// `exampleProfileMarker(model.showsFictionalMarker)` mit dem Modell aus der Umgebung.
private struct EnvironmentExampleProfileMarker: ViewModifier {
    @Environment(AppModel.self) private var model

    func body(content: Content) -> some View {
        content.exampleProfileMarker(model.showsFictionalMarker)
    }
}

extension View {
    /// FIKTIV-Leiste für Screens ohne eigenen `AppModel`-Parameter (Unterseiten, Sheets): liest das Modell aus der
    /// Umgebung und zeigt die Leiste, solange `model.showsFictionalMarker` gilt. Ersetzt lokale Varianten wie
    /// `pathFictionalMarker()`.
    func exampleProfileMarker() -> some View {
        modifier(EnvironmentExampleProfileMarker())
    }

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
