//  BrandHeader.swift
//  Studienfinder
//
//  Markenkopf (Bauplan 2.4): App-Logo 30 + „Studienfinder“. Das Logo ist dekorativ.

import SwiftUI

struct BrandHeader: View {
    @ScaledMetric(relativeTo: .headline) private var logoSize: CGFloat = 30

    init() {}

    var body: some View {
        HStack(spacing: Theme.Spacing.s10) {
            AppLogo()
                .frame(width: min(logoSize, 44), height: min(logoSize, 44))
            Text(Wording.appName)
                .font(Typo.button)
                .foregroundStyle(Palette.ink)
        }
        .frame(minHeight: 32)
        .accessibilityElement(children: .combine)
    }
}
