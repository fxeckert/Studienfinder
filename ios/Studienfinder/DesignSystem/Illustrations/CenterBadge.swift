//  CenterBadge.swift
//  Studienfinder
//
//  D11 (Bauplan 3.3, A3): Symbol des Studienzentrums im Pflicht-Banner – `building.2.fill` in onSun auf einem
//  Sonnenkreis, 28×28. Das Haus steht nur noch für „Wohnort“. Signatur eingefroren. Dekorativ, für VoiceOver
//  ausgeblendet.

import SwiftUI

struct CenterBadge: View {
    init() {}

    var body: some View {
        ZStack {
            Circle().fill(Palette.sun)
            Image(systemName: "building.2.fill")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(Palette.onSun)
        }
        .frame(width: 28, height: 28)
        .accessibilityHidden(true)
    }
}
