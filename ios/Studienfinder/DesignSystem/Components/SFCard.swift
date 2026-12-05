//  SFCard.swift
//  Studienfinder
//
//  Karte der Richtung „Weg“ (Bauplan 2.4): Innenabstand, Fläche card, 1 pt border. Bei „Kontrast erhöhen“ wird der
//  Rahmen über `Palette.border` automatisch dunkel (11.1).

import SwiftUI

extension View {
    func sfCard(radius: CGFloat = Theme.Radius.card, padding: CGFloat = Theme.Spacing.m) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius)
        return self
            .padding(padding)
            .background(shape.fill(Palette.card))
            .overlay(shape.strokeBorder(Palette.border, lineWidth: Theme.Stroke.hairline))
    }
}
