//  SecondaryButtonStyle.swift
//  Studienfinder
//
//  Sekundärknopf (Bauplan 2.4): minHeight 52, Innenabstand waagerecht 14, Rahmen 2 pt accent, Radius 16,
//  Fläche card, Label accent in `Typo.cardTitle`. Mit `fullWidth` über die volle Breite.
//  Die Rolle `.destructive` färbt Rahmen und Label in `Palette.warning` (Systemwarnung, kein Studienstatus).

import SwiftUI

struct SecondaryButtonStyle: ButtonStyle {
    var fullWidth = false

    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.bar)
        let color = foreground(role: configuration.role)
        configuration.label
            .font(Typo.cardTitle)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .foregroundStyle(color)
            .tint(color)
            .padding(.horizontal, Theme.Spacing.s14)
            // Spec: 0 pt senkrecht. 6 pt halten umbrechenden Text bei großen Schriften vom Rahmen fern; bei einer
            // Zeile bestimmt die Mindesthöhe 52 die Höhe.
            .padding(.vertical, Theme.Spacing.s6)
            .frame(maxWidth: fullWidth ? .infinity : nil, minHeight: Theme.MinHeight.bar)
            .background(shape.fill(configuration.isPressed ? Palette.tile : Palette.card))
            .overlay(shape.strokeBorder(isEnabled ? color : Palette.disabledFill, lineWidth: Theme.Stroke.answer))
            .contentShape(shape)
    }

    private func foreground(role: ButtonRole?) -> Color {
        guard isEnabled else { return Palette.disabledLabel }
        return role == .destructive ? Palette.warning : Palette.accent
    }
}

extension ButtonStyle where Self == SecondaryButtonStyle {
    static var secondary: Self { SecondaryButtonStyle() }
    static var secondaryFullWidth: Self { SecondaryButtonStyle(fullWidth: true) }
}
