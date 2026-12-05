//  TextLinkButtonStyle.swift
//  Studienfinder
//
//  Textlink (Bauplan 2.4): accent, `Typo.link` (small: `Typo.badge`), Tippfläche mindestens 44 hoch.
//  Mit der Bedienungshilfe „Tastenformen“ zusätzlich unterstrichen (Bauplan 11.1).

import SwiftUI

struct TextLinkButtonStyle: ButtonStyle {
    var small = false

    @Environment(\.accessibilityShowButtonShapes) private var showsButtonShapes
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(small ? Typo.badge : Typo.link)
            .foregroundStyle(isEnabled ? Palette.accent : Palette.disabledLabel)
            .underline(showsButtonShapes)
            .fixedSize(horizontal: false, vertical: true)
            .opacity(configuration.isPressed ? 0.7 : 1)
            .frame(minHeight: Theme.MinHeight.tap)
            .contentShape(Rectangle())
    }
}

extension ButtonStyle where Self == TextLinkButtonStyle {
    static var textLink: Self { TextLinkButtonStyle() }
    static var textLinkSmall: Self { TextLinkButtonStyle(small: true) }
}
