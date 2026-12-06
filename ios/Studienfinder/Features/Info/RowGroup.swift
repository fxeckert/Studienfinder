//  RowGroup.swift
//  Studienfinder
//
//  Gruppe von Listenzeilen (Befund vollstaendigkeit-5): optional eine Überschrift (`Typo.cardTitle`, Trait
//  Überschrift), die Zeilen mit Abstand 8 (Bauplan 2.3) und optional ein Hinweis darunter (`Typo.footnote`,
//  inkSecondary), der zu dieser Gruppe gehört. Führt `InfoRowGroup` (Info-Tab) und `SettingsGroup` (Einstellungen)
//  zusammen. Hängt von nichts aus den Features ab und ist für `DesignSystem/Components/` gedacht.

import SwiftUI

struct RowGroup<Content: View>: View {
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
            content
            if let footer, !footer.isEmpty {
                Text(footer)
                    .font(Typo.footnote)
                    .foregroundStyle(Palette.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
