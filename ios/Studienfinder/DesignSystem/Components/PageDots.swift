//  PageDots.swift
//  Studienfinder
//
//  Seitenpunkte des Onboardings (Bauplan 2.4): aktiv 22×8 accent, inaktiv 8×8 ring, Abstand 6.
//  `current` ist 0-basiert. VoiceOver: ein Element „Seite {n} von {count}“. Dessen Rahmen ist 44 pt hoch (danach
//  wieder abgezogen; das Layout bleibt 8 pt hoch): Ein 8 pt hoher Rahmen ist beim Erkunden mit VoiceOver schwer zu
//  treffen.

import SwiftUI

struct PageDots: View {
    let count: Int
    let current: Int

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(count: Int, current: Int) {
        self.count = count
        self.current = current
    }

    private static let dotHeight: CGFloat = 8
    /// Abzug oben und unten, damit der 44 pt hohe Rahmen das Layout nicht vergrößert
    private static let accessibilityInset = (Theme.MinHeight.tap - dotHeight) / 2

    var body: some View {
        HStack(spacing: Theme.Spacing.s6) {
            ForEach(0..<max(count, 0), id: \.self) { index in
                Capsule()
                    .fill(index == current ? Palette.accent : Palette.ring)
                    .frame(width: index == current ? 22 : Self.dotHeight, height: Self.dotHeight)
            }
        }
        .animation(Motion.standard(reduceMotion), value: current)
        .frame(height: Theme.MinHeight.tap)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Wording.Components.page(min(max(current, 0), max(count - 1, 0)) + 1, of: count))
        .padding(.vertical, -Self.accessibilityInset)
    }
}
