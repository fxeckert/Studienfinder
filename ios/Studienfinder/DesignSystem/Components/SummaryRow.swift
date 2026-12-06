//  SummaryRow.swift
//  Studienfinder
//
//  Nicht tippbare Zeile mit Titel und Angabe (übernommen aus der lokalen Variante `PathSummaryRow`,
//  Features/Path/StationSummaryView.swift): gleiche Form wie `ListRowLabel` (card, 1 pt border, Radius 18,
//  minHeight 56), aber ohne Symbol und ohne Chevron, weil sie nichts öffnet (z. B. Antworten im Steckbrief eines
//  Beispiels oder einer gesperrten Station). Titel `Typo.cardTitle` ink, Angabe `Typo.secondary` inkSecondary.
//  VoiceOver: ein Element „{Titel}, {Angabe}“ ohne Knopf-Trait.

import SwiftUI

struct SummaryRow: View {
    let title: String
    let detail: String

    init(title: String, detail: String) {
        self.title = title
        self.detail = detail
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.button)
        VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
            Text(title)
                .font(Typo.cardTitle)
                .foregroundStyle(Palette.ink)
                .fixedSize(horizontal: false, vertical: true)
            if !detail.isEmpty {
                Text(detail)
                    .font(Typo.secondary)
                    .foregroundStyle(Palette.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .multilineTextAlignment(.leading)
        .padding(.horizontal, Theme.Spacing.m)
        .padding(.vertical, Theme.Spacing.s6)
        .frame(maxWidth: .infinity, minHeight: Theme.MinHeight.listRow, alignment: .leading)
        .background(shape.fill(Palette.card))
        .overlay(shape.strokeBorder(Palette.border, lineWidth: Theme.Stroke.hairline))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(detail.isEmpty ? title : "\(title), \(detail)")
    }
}
