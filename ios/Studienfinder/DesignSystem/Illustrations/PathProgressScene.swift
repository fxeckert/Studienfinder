//  PathProgressScene.swift
//  Studienfinder
//
//  D3 (Bauplan 3.3): kleine Wegszene rechts in `ProgressCard`, viewBox 358×118; die Karte schneidet links ab.
//  PLATZHALTER (P0c): Sonne, Hügel und Weg; die vollständige Zeichnung (Sprechblasen, Begleiter) folgt in P0d.
//  Signatur eingefroren. Dekorativ, für VoiceOver ausgeblendet.

import SwiftUI

struct PathProgressScene: View {
    init() {}

    var body: some View {
        ViewBoxCanvas(width: 358, height: 118) { context in
            context.circle(246, 26, 12, Palette.sun)
            context.fill(svg: "M170 118C220 82 280 70 358 82V118Z", Palette.Illustration.hillBack)
            context.fill(svg: "M226 118C262 98 312 92 358 100V118Z", Palette.Illustration.hillMid)
            context.stroke(svg: "M206 120C238 104 268 106 296 84", Palette.Illustration.path, width: 7)
        }
        .accessibilityHidden(true)
    }
}
