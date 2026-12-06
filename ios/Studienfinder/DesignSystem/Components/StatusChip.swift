//  StatusChip.swift
//  Studienfinder
//
//  Neutraler Status einer Studie (Bauplan 2.4): Symbol + Statusname, keine Statusfarbe.
//  Ab AX-Größen steht das Symbol über dem Statusnamen (Rundrechteck statt Kapsel), damit der Name die volle Breite
//  bekommt und nicht mitten im Wort umbricht („Wahrschein lich“).
//  VoiceOver: ein Element „Status: {Titel}“.

import SwiftUI

struct StatusChip: View {
    let section: ResultSection

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .subheadline) private var symbolSize: CGFloat = 20

    init(section: ResultSection) {
        self.section = section
    }

    var body: some View {
        if dynamicTypeSize.isAccessibilitySize {
            let shape = RoundedRectangle(cornerRadius: Theme.Radius.tile)
            VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                symbol
                title
            }
            .padding(.vertical, Theme.Spacing.s6)
            .padding(.horizontal, Theme.Spacing.s10)
            .background(shape.fill(Palette.card))
            .overlay(shape.strokeBorder(Palette.border, lineWidth: Theme.Stroke.hairline))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Wording.Components.status(section.title))
        } else {
            HStack(spacing: Theme.Spacing.xs) {
                symbol
                title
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

    private var symbol: some View {
        SectionStatusSymbol(section, small: true)
            .frame(width: min(symbolSize, 36), height: min(symbolSize, 36))
    }

    private var title: some View {
        Text(section.title)
            .font(Typo.meta)
            .foregroundStyle(Palette.ink)
            .fixedSize(horizontal: false, vertical: true)
    }
}
