//  AnswerCard.swift
//  Studienfinder
//
//  Große Antwortkarte einer Frage (Bauplan 2.4, A10, 11.2, 11.3). Normal ein HStack: Piktogramm 68 · Text ·
//  Auswahlmarke 24. Ab AX-Größen ein VStack mit dem Piktogramm oben links (Deckel 96) und der Marke oben rechts.
//  Ausgewählt: Kartenrahmen 2 pt accent und gefüllte Marke; der Zustand steht für VoiceOver in `.isSelected`.
//  Die Bestätigungs-Haptik setzt der Aufrufer (`gentleFeedback(.selection, …)`, 2.5), damit beim Wechsel zwischen
//  zwei Karten nur einmal Haptik kommt.
//
//  Variante mit Marke (`marker:`): eine kleine Marke sitzt auf der oberen Kante der Karte, links eingerückt
//  (`.fictional` = „FIKTIV“ gestrichelt wie `FictionalBadge`, `.text` = eigene Marke mit durchgezogenem Rahmen). Die
//  Karte hält selbst den Platz über sich frei; Aufrufer brauchen kein eigenes Overlay und keinen Abstand. Die Marke
//  ist für VoiceOver ausgeblendet und fängt keine Tipps ab: Titel oder Unterzeile müssen die Information tragen
//  (z. B. „Erfundene Person – keine echten Patientendaten“).
//  Variante mit linkem Symbol und Chevron (Navigation statt Auswahl): `AnswerLinkCard`.

import SwiftUI

struct AnswerCard: View {
    enum Selection { case single, multiple }

    /// Marke auf der oberen Kante der Karte.
    enum Marker: Equatable {
        /// „FIKTIV“ mit gestricheltem Rahmen (Beispielprofile).
        case fictional
        /// Eigene kurze Marke (ein Wort), durchgezogener Rahmen.
        case text(String)
    }

    let title: String
    let subtitle: String?
    let pictogram: AnswerPictogram.Kind?
    let selection: Selection
    let isSelected: Bool
    let isEnabled: Bool
    let marker: Marker?
    let action: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .title3) private var pictogramSize: CGFloat = 68
    /// Schätzwert der halben Markenhöhe bis zur ersten Messung (wächst mit der Schrift der Marke).
    @ScaledMetric(relativeTo: .caption) private var markerClearance: CGFloat = 10
    /// Gemessene Höhe der Marke.
    @State private var markerHeight: CGFloat?

    init(title: String, subtitle: String? = nil, pictogram: AnswerPictogram.Kind? = nil,
         selection: AnswerCard.Selection = .single, isSelected: Bool, isEnabled: Bool = true,
         marker: AnswerCard.Marker? = nil, action: @escaping () -> Void) {
        self.title = title
        self.subtitle = subtitle
        self.pictogram = pictogram
        self.selection = selection
        self.isSelected = isSelected
        self.isEnabled = isEnabled
        self.marker = marker
        self.action = action
    }

    /// Halbe Höhe der Marke: so weit liegt die Karte unter der Oberkante, und so weit beginnt ihr Inhalt tiefer.
    private var markerInset: CGFloat {
        guard marker != nil else { return 0 }
        return markerHeight.map { $0 / 2 } ?? markerClearance
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            Button(action: action) {
                content
                    // Mit Marke beginnt der Inhalt unter ihrer unteren Hälfte, damit sie das Piktogramm nicht verdeckt.
                    .padding(.top, markerInset)
            }
            .buttonStyle(AnswerCardButtonStyle(isSelected: isSelected, isEnabled: isEnabled))
            .disabled(!isEnabled)
            .animation(Motion.standard(reduceMotion), value: isSelected)
            .padding(.top, markerInset)
            if let marker {
                // Die Marke sitzt mittig auf der oberen Kante der Karte.
                AnswerCardMarker(marker: marker)
                    .onGeometryChange(for: CGFloat.self) { proxy in
                        proxy.size.height
                    } action: { height in
                        markerHeight = height
                    }
            }
        }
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

/// Marke auf der oberen Kante: mittig auf der Rahmenlinie, links um 16 eingerückt, Fläche card darunter, damit die
/// Rahmenlinie nicht durch die Marke läuft.
private struct AnswerCardMarker: View {
    let marker: AnswerCard.Marker

    var body: some View {
        Group {
            switch marker {
            case .fictional:
                FictionalBadge()
            case .text(let text):
                Text(text)
                    .font(Typo.fictional)
                    .tracking(Typo.fictionalTracking)
                    .foregroundStyle(Palette.ink)
                    .padding(.vertical, Theme.Spacing.xxs)
                    .padding(.horizontal, Theme.Spacing.s)
                    .overlay {
                        RoundedRectangle(cornerRadius: Theme.Radius.fictional)
                            .strokeBorder(Palette.ink, lineWidth: Theme.Stroke.hairline)
                    }
                    .fixedSize()
            }
        }
        .background(RoundedRectangle(cornerRadius: Theme.Radius.fictional).fill(Palette.card))
        .padding(.leading, Theme.Spacing.l)
        .accessibilityHidden(true)
        .allowsHitTesting(false)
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
