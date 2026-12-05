//  LockedRowLabel.swift
//  Studienfinder
//
//  Gesperrte Listenzeile (lokale Variante von `ListRowLabel`, Bauplan 13.1 Regel 1; gemeldet für PI): gleiche Form
//  (minHeight 56, Radius 18, Symbol 40), aber Fläche `disabledFill`, Text `disabledLabel` (7,18:1 hell, 6,20:1 dunkel)
//  und ein Schloss statt des Chevrons. Für „Liste teilen oder drucken“ im Beispielmodus (6.7, 6.8): Die Zeile steht
//  da, damit man die Funktion kennt, ist aber deaktiviert; die Unterzeile sagt, warum.
//  VoiceOver: „{Titel}. {Unterzeile}“. Der Aufrufer legt das Label in einen deaktivierten Knopf
//  (`Button {} label: { … }.disabled(true)`), dann meldet das System „abgeblendet“.

import SwiftUI

struct LockedRowLabel: View {
    let title: String
    let subtitle: String
    let systemImage: String

    @ScaledMetric(relativeTo: .callout) private var iconSize: CGFloat = 40

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.button)
        HStack(spacing: Theme.Spacing.s10) {
            ZStack {
                Circle().fill(Palette.card)
                Circle().strokeBorder(Palette.border, lineWidth: Theme.Stroke.hairline)
                Image(systemName: systemImage)
                    .font(.system(size: min(iconSize, 56) * 0.45, weight: .semibold))
                    .foregroundStyle(Palette.disabledLabel)
            }
            .frame(width: min(iconSize, 56), height: min(iconSize, 56))
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                Text(title)
                    .font(Typo.cardTitle)
                    .foregroundStyle(Palette.disabledLabel)
                    .fixedSize(horizontal: false, vertical: true)
                Text(subtitle)
                    .font(Typo.secondary)
                    .foregroundStyle(Palette.disabledLabel)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            Image(systemName: "lock.fill")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Palette.disabledLabel)
                .accessibilityHidden(true)
        }
        .padding(.leading, Theme.Spacing.s)
        .padding(.trailing, Theme.Spacing.s14)
        .padding(.vertical, Theme.Spacing.s6)
        .frame(maxWidth: .infinity, minHeight: Theme.MinHeight.listRow, alignment: .leading)
        .background(shape.fill(Palette.disabledFill))
        .contentShape(shape)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title). \(subtitle)")
    }
}
