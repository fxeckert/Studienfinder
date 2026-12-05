//  CompanionBubble.swift
//  Studienfinder
//
//  Begleitsatz mit der abstrakten Kompass-Figur (Bauplan 2.4, 11.2). Die Figur ist dekorativ und wird ab
//  AX-Größen ausgeblendet; die Blase ist normaler Text.

import SwiftUI

struct CompanionBubble: View {
    let text: String

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        HStack(alignment: .bottom, spacing: Theme.Spacing.s10) {
            if !dynamicTypeSize.isAccessibilitySize {
                CompassCompanion(size: .large)
                    .frame(width: 54, height: 62)
                    .accessibilityHidden(true)
            }
            let shape = UnevenRoundedRectangle(topLeadingRadius: 18, bottomLeadingRadius: 6,
                                               bottomTrailingRadius: 18, topTrailingRadius: 18)
            Text(text)
                .font(Typo.secondary)
                .foregroundStyle(Palette.ink)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.vertical, Theme.Spacing.s10)
                .padding(.horizontal, Theme.Spacing.s14)
                .background(shape.fill(Palette.card))
                .overlay(shape.strokeBorder(Palette.border, lineWidth: Theme.Stroke.hairline))
            Spacer(minLength: 0)
        }
    }
}
