//  NoticeBox.swift
//  Studienfinder
//
//  Hinweiskasten im Inhalt (übernommen aus der lokalen Variante `PathNoticeBox`,
//  Features/Path/Questions/PathInputs.swift): Fläche sand, Radius 16, Innenabstand 12, Symbol (Standard
//  `info.circle`) und Text `Typo.secondary` in ink; darunter optional ein Zubehör (z. B. ein Textlink).
//  Für Löschhinweise, Mischstände und ähnliche sachliche Hinweise – nicht für Pflichthinweise
//  (`MandatoryNoticeBanner`) und nicht für Katalog-Hinweise (`CatalogBanners`).
//  VoiceOver: Container (`.contain`), Text und Zubehör sind eigene Elemente. Die ID setzt der Aufrufer
//  (z. B. `.accessibilityIdentifier("question.notice")`).

import SwiftUI

struct NoticeBox<Accessory: View>: View {
    let text: String
    let systemImage: String
    private let accessory: Accessory

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    init(_ text: String, systemImage: String = "info.circle", @ViewBuilder accessory: () -> Accessory) {
        self.text = text
        self.systemImage = systemImage
        self.accessory = accessory()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            // Ab AX-Größen steht das Symbol über dem Text, damit der Text die volle Breite bekommt.
            let layout = dynamicTypeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: Theme.Spacing.xs))
                : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: Theme.Spacing.s))
            layout {
                Image(systemName: systemImage)
                    .accessibilityHidden(true)
                Text(text)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .font(Typo.secondary)
            .foregroundStyle(Palette.ink)
            accessory
        }
        .padding(Theme.Spacing.m)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Palette.sand, in: RoundedRectangle(cornerRadius: Theme.Radius.bar))
        .accessibilityElement(children: .contain)
    }
}

extension NoticeBox where Accessory == EmptyView {
    init(_ text: String, systemImage: String = "info.circle") {
        self.init(text, systemImage: systemImage) { EmptyView() }
    }
}
