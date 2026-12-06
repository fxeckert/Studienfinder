//  ProgressCard.swift
//  Studienfinder
//
//  Fortschrittskarte auf „Mein Weg“ (Bauplan 2.4, 11.2): Fläche sky, Radius 24, links Titel und Text
//  (höchstens 200 breit), rechts die dekorative Szene `PathProgressScene`. Ab AX-Größen nur Text über die volle
//  Breite. Belohnt wird das Erledigen der Eingabe, nie ein Ergebnis.

import SwiftUI

struct ProgressCard: View {
    let title: String
    let text: String
    let showsIllustration: Bool

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    init(title: String, text: String, showsIllustration: Bool = true) {
        self.title = title
        self.text = text
        self.showsIllustration = showsIllustration
    }

    private var showsScene: Bool { showsIllustration && !dynamicTypeSize.isAccessibilitySize }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.progressCard)
        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            Text(title)
                .font(Typo.answerTitle)
                .foregroundStyle(Palette.ink)
                .fixedSize(horizontal: false, vertical: true)
            Text(text)
                .font(Typo.secondary)
                .foregroundStyle(Palette.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(Theme.Spacing.s18)
        .frame(maxWidth: showsScene ? 200 + 2 * Theme.Spacing.s18 : .infinity, alignment: .leading)
        .frame(maxWidth: .infinity, minHeight: 118, alignment: .leading)
        .background(alignment: .bottomTrailing) {
            ZStack(alignment: .bottomTrailing) {
                shape.fill(Palette.sky)
                if showsScene {
                    PathProgressScene()
                        .frame(width: PathProgressScene.size.width, height: PathProgressScene.size.height)
                }
            }
        }
        .clipShape(shape)
        .accessibilityElement(children: .combine)
    }
}
