//  PrimaryButtonStyle.swift
//  Studienfinder
//
//  Primärknopf (Bauplan 2.4). regular: volle Breite, minHeight 56, Radius 18, `Typo.button`.
//  bar (untere Leiste): minHeight 52, Radius 16, `Typo.cardTitle`. Fläche accent, Label onAccent; gedrückt
//  accentPressed; deaktiviert disabledFill/disabledLabel. Keine festen Höhen, Text bricht um.

import SwiftUI

struct PrimaryButtonStyle: ButtonStyle {
    enum Size { case regular, bar }

    var size: Size = .regular

    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        Self.body(configuration: configuration, size: size, isEnabled: isEnabled)
    }

    /// Gemeinsamer Aufbau, auch für `PrimaryActionButtonStyle` (Theme.swift). Ein Stil, der nur weiterleitet, liest
    /// `isEnabled` selbst und reicht es hierher: Eine nicht installierte `PrimaryButtonStyle()`-Instanz läse immer den
    /// Standardwert, und ein deaktivierter Knopf sähe aktiv aus.
    static func body(configuration: Configuration, size: Size, isEnabled: Bool) -> some View {
        let radius = size == .regular ? Theme.Radius.button : Theme.Radius.bar
        let shape = RoundedRectangle(cornerRadius: radius)
        return configuration.label
            .font(size == .regular ? Typo.button : Typo.cardTitle)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .foregroundStyle(isEnabled ? Palette.onAccent : Palette.disabledLabel)
            .tint(isEnabled ? Palette.onAccent : Palette.disabledLabel)
            .padding(.horizontal, Theme.Spacing.l)
            .padding(.vertical, Theme.Spacing.s)
            .frame(maxWidth: .infinity, minHeight: size == .regular ? Theme.MinHeight.primary : Theme.MinHeight.bar)
            .background(shape.fill(fill(isPressed: configuration.isPressed, isEnabled: isEnabled)))
            .contentShape(shape)
    }

    private static func fill(isPressed: Bool, isEnabled: Bool) -> Color {
        guard isEnabled else { return Palette.disabledFill }
        return isPressed ? Palette.accentPressed : Palette.accent
    }
}

extension ButtonStyle where Self == PrimaryButtonStyle {
    static var primary: Self { PrimaryButtonStyle() }
    static var primaryBar: Self { PrimaryButtonStyle(size: .bar) }
}
