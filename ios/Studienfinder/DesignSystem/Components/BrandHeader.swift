//  BrandHeader.swift
//  Studienfinder
//
//  Markenkopf (Bauplan 2.4): App-Logo 30 + „Studienfinder“. Das Logo ist dekorativ.
//  Ab AX-Größen steht das Logo über dem Namen. Der Markenname bleibt ein Wort in einer Zeile: Reicht die Breite nicht,
//  wird nur er kleiner (`minimumScaleFactor`), statt mitten im Wort umzubrechen („Studienfind-er“).

import SwiftUI

struct BrandHeader: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .headline) private var logoSize: CGFloat = 30

    init() {}

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Theme.Spacing.s6))
            : AnyLayout(HStackLayout(spacing: Theme.Spacing.s10))
        layout {
            AppLogo()
                .frame(width: min(logoSize, 44), height: min(logoSize, 44))
            Text(Wording.appName)
                .font(Typo.button)
                .foregroundStyle(Palette.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .allowsTightening(true)
        }
        .frame(minHeight: 32)
        .accessibilityElement(children: .combine)
    }
}
