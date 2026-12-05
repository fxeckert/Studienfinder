//  AppLogo.swift
//  Studienfinder
//
//  D13 (Bauplan 3.3): App-Logo, viewBox 30 – Kreis accent, gestrichelter Weg in paper, Sonnenpunkt. Im Markenkopf
//  und im Privacy-Shield (statt der Lupe). P0c zeichnet nach 3.3. Signatur eingefroren. Dekorativ, für VoiceOver
//  ausgeblendet.

import SwiftUI

struct AppLogo: View {
    init() {}

    var body: some View {
        ViewBoxCanvas(width: 30, height: 30) { context in
            context.circle(15, 15, 15, Palette.accent)
            context.stroke(svg: "M8 23C10 16 20 18 21 11", Palette.Illustration.paper, width: 2.4, dash: [3, 3.5])
            context.circle(21, 9, 3.4, Palette.sun)
        }
        .accessibilityHidden(true)
    }
}
