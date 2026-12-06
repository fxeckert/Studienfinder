//  AnswerLinkCard.swift
//  Studienfinder
//
//  Antwortkarte als Navigations-Label (Bauplan 6.6 „AnswerCard, kompakt“): links ein Symbol, daneben Titel und
//  optionale Unterzeile, rechts ein Chevron statt der Auswahlmarke. Gleiche Form wie `AnswerCard` (card, 2 pt border,
//  Radius 20, Innenabstand 12), aber minHeight 64. Übernommen aus der lokalen Variante `ContactTargetCard`
//  (Features/Trial/ContactSitePickerView.swift).
//
//  Einbau als Label: `NavigationLink { … } label: { AnswerLinkCard(…) }.buttonStyle(.plain)` bzw. in einem `Button`.
//  VoiceOver: ein Element „{Titel}. {Unterzeile}“; Trait und Aktion kommen vom umgebenden Link/Knopf.
//  Symbol links (`Leading`):
//  • `.centerBadge` – Zentrums-Symbol (sun-Kreis mit Gebäude, `CenterBadge`), z. B. für Studienzentren
//  • `.systemImage(name)` – SF Symbol in onAccent auf einem accent-Kreis 28, z. B. `envelope.fill`
//  • `.pictogram(kind)` – Antwort-Piktogramm (68 pt, rel. `.title3`, Deckel 96)
//  • `nil` – nur Text
//  Ab AX-Größen steht das Symbol mit dem Chevron in einer eigenen Zeile über dem Text.

import SwiftUI

struct AnswerLinkCard: View {
    enum Leading: Equatable {
        case centerBadge
        case systemImage(String)
        case pictogram(AnswerPictogram.Kind)
    }

    let title: String
    let subtitle: String?
    let leading: Leading?

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .title3) private var pictogramSize: CGFloat = 68

    init(title: String, subtitle: String? = nil, leading: AnswerLinkCard.Leading? = nil) {
        self.title = title
        self.subtitle = subtitle
        self.leading = leading
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.card)
        content
            .padding(Theme.Spacing.m)
            .frame(maxWidth: .infinity, minHeight: Theme.MinHeight.cta, alignment: .leading)
            .background(shape.fill(Palette.card))
            .overlay(shape.strokeBorder(Palette.border, lineWidth: Theme.Stroke.answer))
            .contentShape(shape)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(accessibilityText)
    }

    @ViewBuilder private var content: some View {
        if dynamicTypeSize.isAccessibilitySize, leading != nil {
            VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                HStack(spacing: Theme.Spacing.s14) {
                    leadingView
                    Spacer(minLength: 0)
                    chevron
                }
                texts
            }
        } else {
            HStack(spacing: Theme.Spacing.s14) {
                leadingView
                texts
                chevron
            }
        }
    }

    @ViewBuilder private var leadingView: some View {
        switch leading {
        case .centerBadge:
            CenterBadge()
                .frame(width: 28, height: 28)
        case .systemImage(let name):
            Image(systemName: name)
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(Palette.onAccent)
                .frame(width: 28, height: 28)
                .background(Circle().fill(Palette.accent))
                .accessibilityHidden(true)
        case .pictogram(let kind):
            AnswerPictogram(kind)
                .frame(width: min(pictogramSize, 96), height: min(pictogramSize, 96))
        case nil:
            EmptyView()
        }
    }

    private var texts: some View {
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
        .multilineTextAlignment(.leading)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var chevron: some View {
        Image(systemName: "chevron.right")
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(Palette.inkSecondary)
            .accessibilityHidden(true)
    }

    private var accessibilityText: String {
        guard let subtitle, !subtitle.isEmpty else { return title }
        return "\(title). \(subtitle)"
    }
}
