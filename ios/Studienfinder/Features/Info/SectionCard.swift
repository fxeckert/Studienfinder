//  SectionCard.swift
//  Studienfinder
//
//  Karte mit Abschnittstitel (Befund vollstaendigkeit-5): Titel `Typo.cardTitle` mit Trait Überschrift, optional eine
//  Unterzeile (`Typo.secondary`, inkSecondary), darunter die Karte (`sfCard()`: Fläche card, 1 pt border,
//  `Theme.Radius.card`, Innenabstand 12 nach Bauplan 2.3), optional ein Hinweis unter der Karte (`Typo.footnote`).
//  Ersetzt `InfoCard` (Radius 18 wie ein Knopf, Innenabstand 16). Hängt von nichts aus den Features ab und ist für
//  `DesignSystem/Components/` gedacht; dort soll sie auch `ResultsCard` mit `ResultsSectionHeader` ablösen
//  (Abschnittstitel dort heute `Typo.answerTitle`).

import SwiftUI

struct SectionCard<Content: View>: View {
    let title: String?
    let subtitle: String?
    let footer: String?
    private let content: Content

    init(title: String?, subtitle: String? = nil, footer: String? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.subtitle = subtitle
        self.footer = footer
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            if title != nil || subtitle != nil {
                VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                    if let title {
                        Text(title)
                            .font(Typo.cardTitle)
                            .foregroundStyle(Palette.ink)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityAddTraits(.isHeader)
                    }
                    if let subtitle, !subtitle.isEmpty {
                        Text(subtitle)
                            .font(Typo.secondary)
                            .foregroundStyle(Palette.inkSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            VStack(alignment: .leading, spacing: Theme.Spacing.m) {
                content
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .sfCard()
            if let footer, !footer.isEmpty {
                Text(footer)
                    .font(Typo.footnote)
                    .foregroundStyle(Palette.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
    }
}
