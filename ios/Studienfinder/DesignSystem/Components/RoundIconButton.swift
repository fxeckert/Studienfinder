//  RoundIconButton.swift
//  Studienfinder
//
//  Runder Symbolknopf 44×44 (Bauplan 2.4): Kreis card, 1 pt border, Symbol accent 20 pt. Mit `isSelected` meldet er
//  den Zustand über `.isSelected` und zeigt die gefüllte Variante des Symbols (`….fill`). Large Content Viewer für
//  Werkzeugleisten, die nicht mit Dynamic Type wachsen. Haptik beim Umschalten nach 2.5 (`gentleFeedback`).

import SwiftUI

struct RoundIconButton: View {
    let systemImage: String
    let accessibilityLabel: String
    let isSelected: Bool?
    let action: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(systemImage: String, accessibilityLabel: String, isSelected: Bool? = nil, action: @escaping () -> Void) {
        self.systemImage = systemImage
        self.accessibilityLabel = accessibilityLabel
        self.isSelected = isSelected
        self.action = action
    }

    private var symbolName: String {
        isSelected == true ? "\(systemImage).fill" : systemImage
    }

    var body: some View {
        Button(action: action) {
            Image(systemName: symbolName)
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(Palette.accent)
                .contentTransition(reduceMotion ? .identity : .symbolEffect(.replace))
                .frame(width: Theme.MinHeight.tap, height: Theme.MinHeight.tap)
                .background(Circle().fill(Palette.card))
                .overlay(Circle().strokeBorder(Palette.border, lineWidth: Theme.Stroke.hairline))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityLabel)
        .accessibilityAddTraits(isSelected == true ? .isSelected : [])
        .accessibilityShowsLargeContentViewer {
            Image(systemName: symbolName)
            Text(accessibilityLabel)
        }
        .gentleFeedback(.impact(weight: .light), trigger: isSelected)
    }
}
