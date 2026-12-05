//  InfoComponents.swift
//  Studienfinder
//
//  Bausteine der Info-Unterseiten in der Optik der Richtung „Weg“: Karte mit Überschrift und optionalem Hinweis,
//  Absatz, Aufzählungszeile, Bezeichnung mit Wert. Nur `Palette`, `Typo` und `sfCard` aus dem Design-System.

import SwiftUI

/// Überschrift (`Typo.cardTitle`, Trait Überschrift) über einer Karte; optional ein Hinweis unter der Karte.
struct InfoCard<Content: View>: View {
    let title: String?
    let footer: String?
    private let content: Content

    init(title: String?, footer: String? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.footer = footer
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            if let title {
                Text(title)
                    .font(Typo.cardTitle)
                    .foregroundStyle(Palette.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
            }
            VStack(alignment: .leading, spacing: Theme.Spacing.m) {
                content
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .sfCard(radius: Theme.Radius.button, padding: Theme.Spacing.l)
            if let footer {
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

/// Fließtext in einer Info-Karte (`Typo.secondary`, ink).
struct InfoParagraph: View {
    let text: String

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        Text(text)
            .font(Typo.secondary)
            .foregroundStyle(Palette.ink)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Text row with a leading bullet symbol.
struct BulletRow: View {
    let text: String

    @ScaledMetric(relativeTo: .subheadline) private var dotSize: CGFloat = 6

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.s) {
            Image(systemName: "circle.fill")
                .font(.system(size: dotSize))
                .foregroundStyle(Palette.teal)
                .accessibilityHidden(true)
            InfoParagraph(text)
        }
    }
}

/// Bezeichnung und Wert; ab AX-Größen untereinander, damit nichts abgeschnitten wird (11.2). Auch in den
/// Einstellungen genutzt.
struct InfoValueRow: View {
    let label: String
    let value: String

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Theme.Spacing.xxs))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: Theme.Spacing.m))
        layout {
            Text(label)
                .font(Typo.secondary)
                .foregroundStyle(Palette.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
            if !dynamicTypeSize.isAccessibilitySize {
                Spacer(minLength: Theme.Spacing.s)
            }
            Text(value)
                .font(Typo.meta)
                .foregroundStyle(Palette.ink)
                .multilineTextAlignment(dynamicTypeSize.isAccessibilitySize ? .leading : .trailing)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}
