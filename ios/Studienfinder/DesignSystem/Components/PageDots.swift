//  PageDots.swift
//  Studienfinder
//
//  Seitenpunkte des Onboardings (Bauplan 2.4): aktiv 22×8 accent, inaktiv 8×8 ring, Abstand 6.
//  `current` ist 0-basiert. VoiceOver: ein Element „Seite {n} von {count}“.

import SwiftUI

struct PageDots: View {
    let count: Int
    let current: Int

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(count: Int, current: Int) {
        self.count = count
        self.current = current
    }

    var body: some View {
        HStack(spacing: Theme.Spacing.s6) {
            ForEach(0..<max(count, 0), id: \.self) { index in
                Capsule()
                    .fill(index == current ? Palette.accent : Palette.ring)
                    .frame(width: index == current ? 22 : 8, height: 8)
            }
        }
        .animation(Motion.standard(reduceMotion), value: current)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Wording.Components.page(min(max(current, 0), max(count - 1, 0)) + 1, of: count))
    }
}
