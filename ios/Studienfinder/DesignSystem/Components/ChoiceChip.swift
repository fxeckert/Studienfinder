//  ChoiceChip.swift
//  Studienfinder
//
//  Auswählbarer Chip (Kapsel) für kurze Unterstufen und Mehrfachwahl in einer Zeile, z. B. „IIIA“, „IIIB“
//  (übernommen aus der lokalen Variante `PathChipButton`, Features/Path/Questions/PathChoiceAnswers.swift).
//  Mindestens 44×44, Innenabstand 0/16, Titel `Typo.cardTitle`. Unausgewählt: card mit 1 pt border, Text ink.
//  Ausgewählt: Fläche accent, Text onAccent und Haken davor – der Zustand steht nie nur in der Farbe; für VoiceOver
//  zusätzlich `.isSelected`. Mehrere Chips umbrechen in einem `FlowLayout` (InfoChip.swift).
//  Haptik setzt der Aufrufer (`gentleFeedback(.selection, …)`, Bauplan 2.5).

import SwiftUI

struct ChoiceChip: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    init(title: String, isSelected: Bool, action: @escaping () -> Void) {
        self.title = title
        self.isSelected = isSelected
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: Theme.Spacing.xs) {
                if isSelected {
                    Image(systemName: "checkmark")
                        .font(Typo.meta.weight(.bold))
                        .accessibilityHidden(true)
                }
                Text(title)
                    .font(Typo.cardTitle)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(isSelected ? Palette.onAccent : Palette.ink)
            .padding(.horizontal, Theme.Spacing.l)
            .padding(.vertical, Theme.Spacing.xs)
            .frame(minWidth: Theme.MinHeight.tap, minHeight: Theme.MinHeight.tap)
            .background(Capsule().fill(isSelected ? Palette.accent : Palette.card))
            .overlay(Capsule().strokeBorder(isSelected ? Palette.accent : Palette.border,
                                            lineWidth: Theme.Stroke.hairline))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }
}
