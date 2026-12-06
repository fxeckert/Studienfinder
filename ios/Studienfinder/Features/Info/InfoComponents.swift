//  InfoComponents.swift
//  Studienfinder
//
//  Bausteine der Info-Unterseiten und der Einstellungen in der Optik der Richtung „Weg“: Absatz, Aufzählungszeile,
//  Bezeichnung mit Wert. Karte mit Überschrift: `SectionCard`, Zeilengruppe: `RowGroup`. Nur `Palette`, `Typo` und
//  `Theme` aus dem Design-System.

import SwiftUI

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

/// Aufzählungszeile im einheitlichen Punktstil (Befund vollstaendigkeit-5): „•“ in teal als Text, damit der Punkt mit
/// der Schrift wächst und auf der ersten Zeile mittig sitzt; für VoiceOver ausgeblendet. Löst den teal-farbenen
/// `circle.fill` ab und ist als gemeinsame Zeile für `ResultsBulletText` (heute „•“ in Textfarbe) gedacht.
struct BulletRow: View {
    let text: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.s) {
            Text(verbatim: "•")
                .font(Typo.secondary.bold())
                .foregroundStyle(Palette.teal)
                .accessibilityHidden(true)
            InfoParagraph(text)
        }
    }
}

/// Bezeichnung und Wert; ab AX-Größen untereinander, damit nichts abgeschnitten wird (11.2). Auch in den
/// Einstellungen genutzt. Bewusst getrennt von `ResultsFactRow` (immer untereinander, Wert in `Typo.body` mit
/// Sprachkennung Englisch): Zusammenlegen erst mit einer Komponente, die Anordnung (nebeneinander/untereinander) und
/// `isEnglish` als Parameter mitbringt (Befund vollstaendigkeit-5).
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
