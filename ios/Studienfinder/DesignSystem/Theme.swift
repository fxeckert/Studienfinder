//  Theme.swift
//  Studienfinder
//
//  Spacing, radii, strokes, minimum heights and small layout helpers. Colours come from `Palette` (Bauplan 2.1);
//  `Theme.Colors` stays as a compatibility layer with the old names. Colours are never the only carrier of meaning
//  (always symbol + text).

import SwiftUI
import UIKit

enum Theme {
    enum Spacing {
        static let xxs: CGFloat = 2
        static let xs: CGFloat = 4
        static let s: CGFloat = 8
        static let m: CGFloat = 12
        static let l: CGFloat = 16
        static let xl: CGFloat = 24
        static let xxl: CGFloat = 32
        // Ergänzt für Richtung „Weg“ (Bauplan 2.3).
        static let s6: CGFloat = 6
        static let s10: CGFloat = 10
        static let s14: CGFloat = 14
        static let s18: CGFloat = 18
    }

    /// Eckenradien (Bauplan 2.3).
    enum Radius {
        static let hero: CGFloat = 28
        static let progressCard: CGFloat = 24
        static let station: CGFloat = 22
        static let card: CGFloat = 20
        static let button: CGFloat = 18
        static let bar: CGFloat = 16
        static let tile: CGFloat = 14
        static let fictional: CGFloat = 8
        static let aiTag: CGFloat = 5
    }

    /// Linienstärken der Rahmen (Bauplan 2.3).
    enum Stroke {
        static let hairline: CGFloat = 1
        static let answer: CGFloat = 2
        static let fictional: CGFloat = 1.5
    }

    /// Mindesthöhen; alle Höhen sind Mindesthöhen, damit Dynamic Type nichts abschneidet (Bauplan 2.3).
    enum MinHeight {
        static let tap: CGFloat = 44
        static let primary: CGFloat = 56
        static let bar: CGFloat = 52
        static let listRow: CGFloat = 56
        static let cta: CGFloat = 64
        static let tile: CGFloat = 72
        static let station: CGFloat = 84
        static let answer: CGFloat = 92
    }

    static let cornerRadius: CGFloat = 12
    /// Minimum tap target (Apple HIG, spec section 7).
    static let minTapTarget: CGFloat = 44
    /// Maximum width of running text, so lines stay readable on wide screens (landscape, iPhone Duo inner display).
    static let readableWidth: CGFloat = 680

    /// Kompatibilitätsschicht (Bauplan 2.1, Regel 3): alte Namen, neue Werte aus `Palette`. Status ist neutral –
    /// die drei Statusnamen haben keine eigene Farbe mehr. PI entfernt die Statusnamen, wenn niemand sie mehr nutzt.
    enum Colors {
        /// "Möglicherweise passend" / "Kriterium erfüllt".
        static let possible = Palette.ink
        /// "Wahrscheinlich nicht passend" / "Kriterium nicht erfüllt".
        static let unlikely = Palette.ink
        /// "Anderer Krankheitsbereich".
        static let otherArea = Palette.ink
        /// "Kriterium offen".
        static let open = Palette.inkSecondary
        /// Warnings (no passcode, expired data).
        static let warning = Palette.warning
        /// Information banners.
        static let info = Palette.accent

        /// Subdued text (notes, footers, mandatory disclaimers) with at least 4.5:1 contrast on page, card, tile and
        /// sand in both modes.
        static let secondaryText = Palette.inkSecondary

        static let groupedBackground = Palette.page
        static let cardBackground = Palette.card
        /// Label colour on the accent colour.
        static let onAccent = Palette.onAccent
        /// Neutral surface of the privacy shield and lock screen.
        static let shieldBackground = Palette.page
    }
}

extension Color {
    /// Dynamic colour from two sRGB hex values (`0xRRGGBB`) for light and dark mode.
    init(light: UInt32, dark: UInt32) {
        self.init(uiColor: UIColor { traits in
            UIColor(hex: traits.userInterfaceStyle == .dark ? dark : light)
        })
    }
}

extension UIColor {
    convenience init(hex: UInt32) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: 1
        )
    }
}

// MARK: - Layout helpers

extension View {
    /// Limits running text to a readable width and centres it (adaptive, no fixed screen sizes).
    func readableContentWidth() -> some View {
        frame(maxWidth: Theme.readableWidth, alignment: .leading)
            .frame(maxWidth: .infinity)
    }

    /// Rounded card on the page: surface card, 1 pt border, radius `Theme.Radius.card` (Bauplan 2.3).
    func cardStyle() -> some View {
        padding(Theme.Spacing.l)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Palette.card, in: RoundedRectangle(cornerRadius: Theme.Radius.card))
            .overlay {
                RoundedRectangle(cornerRadius: Theme.Radius.card)
                    .strokeBorder(Palette.border, lineWidth: Theme.Stroke.hairline)
            }
    }

    /// Ensures the minimum tap target height of 44 pt.
    func minimumTapTarget() -> some View {
        frame(minHeight: Theme.minTapTarget)
            .contentShape(Rectangle())
    }
}

/// Bisheriger Primärknopf; leitet auf `PrimaryButtonStyle` (`.primary`) weiter (Bauplan 2.4).
struct PrimaryActionButtonStyle: ButtonStyle {
    /// Eigenes `isEnabled`: Dieser Stil ist installiert, eine hier erzeugte `PrimaryButtonStyle()`-Instanz nicht.
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        PrimaryButtonStyle.body(configuration: configuration, size: .regular, isEnabled: isEnabled)
    }
}

/// Bisheriger Sekundärknopf; leitet auf `SecondaryButtonStyle` (`.secondaryFullWidth`) weiter und reicht die Rolle
/// durch (Bauplan 2.4).
struct SecondaryActionButtonStyle: PrimitiveButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button(role: configuration.role, action: configuration.trigger) {
            configuration.label
        }
        .buttonStyle(.secondaryFullWidth)
    }
}

extension ButtonStyle where Self == PrimaryActionButtonStyle {
    static var primaryAction: PrimaryActionButtonStyle { PrimaryActionButtonStyle() }
}

extension PrimitiveButtonStyle where Self == SecondaryActionButtonStyle {
    static var secondaryAction: SecondaryActionButtonStyle { SecondaryActionButtonStyle() }
}
