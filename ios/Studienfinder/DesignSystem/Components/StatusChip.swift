//  StatusChip.swift
//  Studienfinder
//
//  Neutraler Status einer Studie (Bauplan 2.4): Symbol + Statusname, keine Statusfarbe.
//  VoiceOver: ein Element „Status: {Titel}“.

import SwiftUI

struct StatusChip: View {
    let section: ResultSection

    @ScaledMetric(relativeTo: .subheadline) private var symbolSize: CGFloat = 20

    init(section: ResultSection) {
        self.section = section
    }

    var body: some View {
        HStack(spacing: Theme.Spacing.xs) {
            SectionStatusSymbol(section, small: true)
                .frame(width: symbolSize, height: symbolSize)
            Text(section.title)
                .font(Typo.meta)
                .foregroundStyle(Palette.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.top, Theme.Spacing.xs)
        .padding(.bottom, Theme.Spacing.xs)
        .padding(.leading, Theme.Spacing.s6)
        .padding(.trailing, Theme.Spacing.s10)
        .background(Capsule().fill(Palette.card))
        .overlay(Capsule().strokeBorder(Palette.border, lineWidth: Theme.Stroke.hairline))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Wording.Components.status(section.title))
    }
}
