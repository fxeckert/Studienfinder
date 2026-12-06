//  StatusChip.swift
//  Studienfinder
//
//  Neutraler Status einer Studie (Bauplan 2.4): Symbol + Statusname, keine Statusfarbe.
//  Ab AX-Größen steht das Symbol über dem Statusnamen (Rundrechteck statt Kapsel), damit der Name die volle Breite
//  bekommt und nicht mitten im Wort umbricht („Wahrschein lich“).
//  `compact`: kleinere Schrift (`Typo.metaCompact`) und kleineres Symbol für den Kopf der Studie, damit Status und Ort
//  dort in eine Zeile passen (Korrektur K17). Ab AX-Größen wie normal.
//  VoiceOver: ein Element „Status: {Titel}“.

import SwiftUI

struct StatusChip: View {
    let section: ResultSection
    let compact: Bool

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .subheadline) private var symbolSize: CGFloat = 20
    @ScaledMetric(relativeTo: .footnote) private var compactSymbolSize: CGFloat = 16

    init(section: ResultSection, compact: Bool = false) {
        self.section = section
        self.compact = compact
    }

    private var isCompact: Bool { compact && !dynamicTypeSize.isAccessibilitySize }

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
        let size = isCompact ? compactSymbolSize : min(symbolSize, 36)
        return SectionStatusSymbol(section, small: true)
            .frame(width: size, height: size)
    }

    private var title: some View {
        Text(section.title)
            .font(isCompact ? Typo.metaCompact : Typo.meta)
            .foregroundStyle(Palette.ink)
            .fixedSize(horizontal: false, vertical: true)
    }
}
