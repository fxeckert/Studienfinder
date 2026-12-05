//  Theme.swift
//  Studienfinder
//
//  Colours, spacing and small layout helpers. Colours are chosen for WCAG AA contrast (≥ 4.5:1 against the
//  system backgrounds in light and dark mode) and are never the only carrier of meaning (always symbol + text).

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
    }

    static let cornerRadius: CGFloat = 12
    /// Minimum tap target (Apple HIG, spec section 7).
    static let minTapTarget: CGFloat = 44
    /// Maximum width of running text, so lines stay readable on wide screens (landscape, iPhone Duo inner display).
    static let readableWidth: CGFloat = 680

    enum Colors {
        /// "Möglicherweise passend" / "Kriterium erfüllt".
        static let possible = Color(light: 0x0B6B63, dark: 0x5FD3C6)
        /// "Wahrscheinlich nicht passend" / "Kriterium nicht erfüllt".
        static let unlikely = Color(light: 0xA14A00, dark: 0xFFB36B)
        /// "Anderer Krankheitsbereich".
        static let otherArea = Color(light: 0x56606B, dark: 0xA9B3BE)
        /// "Kriterium offen".
        static let open = Color(light: 0x7A5C00, dark: 0xF2C14E)
        /// Warnings (no passcode, expired data).
        static let warning = Color(light: 0x9A4D00, dark: 0xFFB36B)
        /// Information banners.
        static let info = Color(light: 0x1A5F8A, dark: 0x7CC4F0)

        /// Subdued text (notes, footers, mandatory disclaimers) with at least 4.5:1 contrast on the grouped and card
        /// backgrounds in both modes (7.5:1 on white). The system grey `.secondary` reaches only about 3.4:1 in light
        /// mode and fails AA for small text – use this instead.
        static let secondaryText = Color(light: 0x545458, dark: 0xB8B8BD)

        static let groupedBackground = Color(uiColor: .systemGroupedBackground)
        static let cardBackground = Color(uiColor: .secondarySystemGroupedBackground)
        /// Label colour on the accent colour (white on the dark light-mode accent, near-black on the bright
        /// dark-mode accent).
        static let onAccent = Color(light: 0xFFFFFF, dark: 0x0B1F26)
        /// Neutral surface of the privacy shield and lock screen.
        static let shieldBackground = Color(uiColor: .systemBackground)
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

    /// Rounded card on the grouped background.
    func cardStyle() -> some View {
        padding(Theme.Spacing.l)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.Colors.cardBackground, in: RoundedRectangle(cornerRadius: Theme.cornerRadius))
    }

    /// Ensures the minimum tap target height of 44 pt.
    func minimumTapTarget() -> some View {
        frame(minHeight: Theme.minTapTarget)
            .contentShape(Rectangle())
    }
}

/// Large, full-width primary action. Own style instead of `.borderedProminent`, so the label colour can be
/// dark on the bright dark-mode accent (contrast ≥ 4.5:1 in both modes). Respects Dynamic Type, no fixed heights.
struct PrimaryActionButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .multilineTextAlignment(.center)
            .foregroundStyle(isEnabled ? Theme.Colors.onAccent : Color.secondary)
            .tint(Theme.Colors.onAccent)
            .padding(.horizontal, Theme.Spacing.l)
            .padding(.vertical, Theme.Spacing.m)
            .frame(maxWidth: .infinity, minHeight: 50)
            .background(
                RoundedRectangle(cornerRadius: Theme.cornerRadius)
                    .fill(isEnabled ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(Color(uiColor: .tertiarySystemFill)))
            )
            .opacity(configuration.isPressed ? 0.75 : 1)
            .contentShape(RoundedRectangle(cornerRadius: Theme.cornerRadius))
    }
}

/// Secondary full-width action (accent text on a tinted surface).
struct SecondaryActionButtonStyle: PrimitiveButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button(role: configuration.role, action: configuration.trigger) {
            configuration.label
                .font(.headline)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, minHeight: Theme.minTapTarget)
        }
        .buttonStyle(.bordered)
        .controlSize(.large)
    }
}

extension ButtonStyle where Self == PrimaryActionButtonStyle {
    static var primaryAction: PrimaryActionButtonStyle { PrimaryActionButtonStyle() }
}

extension PrimitiveButtonStyle where Self == SecondaryActionButtonStyle {
    static var secondaryAction: SecondaryActionButtonStyle { SecondaryActionButtonStyle() }
}
