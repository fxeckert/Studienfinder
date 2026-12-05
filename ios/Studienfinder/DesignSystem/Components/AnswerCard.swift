//  AnswerCard.swift
//  Studienfinder
//
//  Große Antwortkarte einer Frage (Bauplan 2.4, A10, 11.2, 11.3). Normal ein HStack: Piktogramm 68 · Text ·
//  Auswahlmarke 24. Ab AX-Größen ein VStack mit dem Piktogramm oben links (Deckel 96) und der Marke oben rechts.
//  Ausgewählt: Kartenrahmen 2 pt accent und gefüllte Marke; der Zustand steht für VoiceOver in `.isSelected`.
//  Die Bestätigungs-Haptik setzt der Aufrufer (`gentleFeedback(.selection, …)`, 2.5), damit beim Wechsel zwischen
//  zwei Karten nur einmal Haptik kommt.

import SwiftUI

struct AnswerCard: View {
    enum Selection { case single, multiple }

    let title: String
    let subtitle: String?
    let pictogram: AnswerPictogram.Kind?
    let selection: Selection
    let isSelected: Bool
    let isEnabled: Bool
    let action: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .title3) private var pictogramSize: CGFloat = 68

    init(title: String, subtitle: String? = nil, pictogram: AnswerPictogram.Kind? = nil,
         selection: AnswerCard.Selection = .single, isSelected: Bool, isEnabled: Bool = true,
         action: @escaping () -> Void) {
        self.title = title
        self.subtitle = subtitle
        self.pictogram = pictogram
        self.selection = selection
        self.isSelected = isSelected
        self.isEnabled = isEnabled
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            content
        }
        .buttonStyle(AnswerCardButtonStyle(isSelected: isSelected, isEnabled: isEnabled))
        .disabled(!isEnabled)
        .animation(Motion.standard(reduceMotion), value: isSelected)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
        .accessibilityHint(selection == .multiple ? Wording.Components.multipleChoiceHint : "")
    }

    private var accessibilityText: String {
        guard let subtitle, !subtitle.isEmpty else { return title }
        return "\(title). \(subtitle)"
    }

    @ViewBuilder private var content: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: Theme.Spacing.m) {
                if let pictogram {
                    AnswerPictogram(pictogram)
                        .frame(width: min(pictogramSize, 96), height: min(pictogramSize, 96))
                }
                texts
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay(alignment: .topTrailing) { mark }
        } else {
            HStack(spacing: Theme.Spacing.s14) {
                if let pictogram {
                    AnswerPictogram(pictogram)
                        .frame(width: min(pictogramSize, 96), height: min(pictogramSize, 96))
                }
                texts
                    .frame(maxWidth: .infinity, alignment: .leading)
                mark
            }
        }
    }

    private var texts: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
            Text(title)
                .font(Typo.answerTitle)
                .foregroundStyle(isEnabled ? Palette.ink : Palette.disabledLabel)
                .fixedSize(horizontal: false, vertical: true)
            if let subtitle, !subtitle.isEmpty {
                Text(subtitle)
                    .font(Typo.secondary)
                    .foregroundStyle(isEnabled ? Palette.inkSecondary : Palette.disabledLabel)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .multilineTextAlignment(.leading)
    }

    /// Auswahlmarke 24: Kreis (Einzelauswahl) oder Rundquadrat r 6 (Mehrfachauswahl).
    @ViewBuilder private var mark: some View {
        switch selection {
        case .single:
            ZStack {
                if isSelected {
                    Circle().fill(Palette.accent)
                    Circle().fill(Palette.card).frame(width: 10, height: 10)
                } else {
                    Circle().strokeBorder(Palette.ring, lineWidth: Theme.Stroke.answer)
                }
            }
            .frame(width: 24, height: 24)
        case .multiple:
            ZStack {
                if isSelected {
                    RoundedRectangle(cornerRadius: 6).fill(Palette.accent)
                    Image(systemName: "checkmark")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(Palette.onAccent)
                } else {
                    RoundedRectangle(cornerRadius: 6).strokeBorder(Palette.ring, lineWidth: Theme.Stroke.answer)
                }
            }
            .frame(width: 24, height: 24)
        }
    }
}

/// Fläche, Rahmen und Druckzustand der Antwortkarte.
private struct AnswerCardButtonStyle: ButtonStyle {
    let isSelected: Bool
    let isEnabled: Bool

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.card)
        configuration.label
            .padding(Theme.Spacing.m)
            .frame(maxWidth: .infinity, minHeight: Theme.MinHeight.answer, alignment: .leading)
            .background(shape.fill(isEnabled ? Palette.card : Palette.disabledFill))
            .overlay(shape.strokeBorder(isSelected ? Palette.accent : Palette.border, lineWidth: Theme.Stroke.answer))
            .contentShape(shape)
            .pressScale(configuration.isPressed)
    }
}
