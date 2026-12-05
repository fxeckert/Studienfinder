//  TriStateRow.swift
//  Studienfinder
//
//  Zeile mit drei gleich gewichteten Antworten „Ja“, „Nein“, „Weiß nicht“ (Bauplan 2.4, 11.2, 11.3) für
//  Matrixfragen und Notizen. Ausgewählt: Fläche accent, Label onAccent und Haken (nie nur Farbe), für VoiceOver
//  `.isSelected`. Ab AX-Größen oder wenn der Platz fehlt stehen die Knöpfe untereinander. Erneutes Tippen auf die
//  gewählte Antwort meldet sie noch einmal über `onSelect`; was daraus folgt (z. B. Notiz entfernen), entscheidet
//  der Aufrufer und beschreibt es in `deselectHint`.

import SwiftUI

/// Antwort einer `TriStateRow`.
enum TriState: String, Hashable, Sendable, CaseIterable {
    case yes, no, unknown

    var title: String {
        switch self {
        case .yes: Wording.Components.yes
        case .no: Wording.Components.no
        case .unknown: Wording.Components.unknown
        }
    }
}

struct TriStateRow: View {
    /// Erlaubt auch die Schreibweise `TriStateRow.TriState`.
    typealias TriState = Studienfinder.TriState

    let title: String
    let subtitle: String?
    let value: TriState?
    let deselectHint: String?
    let idPrefix: String
    let onSelect: (TriState) -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    init(title: String, subtitle: String? = nil, value: TriState?, deselectHint: String? = nil, idPrefix: String,
         onSelect: @escaping (TriState) -> Void) {
        self.title = title
        self.subtitle = subtitle
        self.value = value
        self.deselectHint = deselectHint
        self.idPrefix = idPrefix
        self.onSelect = onSelect
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                Text(title)
                    .font(Typo.cardTitle)
                    .foregroundStyle(Palette.ink)
                    .fixedSize(horizontal: false, vertical: true)
                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(Typo.secondary)
                        .foregroundStyle(Palette.inkSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .accessibilityHidden(true)

            if dynamicTypeSize.isAccessibilitySize {
                VStack(spacing: Theme.Spacing.s) { buttons }
            } else {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: Theme.Spacing.s) { buttons }
                    VStack(spacing: Theme.Spacing.s) { buttons }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(subtitle.map { "\(title). \($0)" } ?? title)
    }

    @ViewBuilder private var buttons: some View {
        ForEach(TriState.allCases, id: \.self) { option in
            TriStateButton(option: option, isSelected: value == option, deselectHint: deselectHint) {
                onSelect(option)
            }
            .accessibilityIdentifier("\(idPrefix).\(option.rawValue)")
        }
    }
}

private struct TriStateButton: View {
    let option: TriState
    let isSelected: Bool
    let deselectHint: String?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: Theme.Spacing.xs) {
                if isSelected {
                    Image(systemName: "checkmark")
                        .font(Typo.meta)
                        .accessibilityHidden(true)
                }
                Text(option.title)
                    .font(Typo.meta)
                    .fixedSize()
            }
            .foregroundStyle(isSelected ? Palette.onAccent : Palette.ink)
            .padding(.horizontal, Theme.Spacing.m)
            .frame(maxWidth: .infinity, minHeight: Theme.MinHeight.tap)
            .background(Capsule().fill(isSelected ? Palette.accent : Palette.card))
            .overlay(Capsule().strokeBorder(isSelected ? Palette.accent : Palette.border, lineWidth: Theme.Stroke.hairline))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(option.title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityHint(isSelected ? (deselectHint ?? "") : "")
    }
}
