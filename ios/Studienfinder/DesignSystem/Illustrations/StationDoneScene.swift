//  StationDoneScene.swift
//  Studienfinder
//
//  D16 (Bauplan 3.3): Szene „Station erledigt“ (`StationDoneView`, P2), viewBox 200×120: erledigter Knoten,
//  nächster Knoten, Begleiter. Kein Konfetti, keine Sterne.
//  PLATZHALTER (P0c): Hügel und die beiden Knoten; Weg und Begleiter folgen in P0d. Signatur eingefroren.
//  Dekorativ, für VoiceOver ausgeblendet.

import SwiftUI

struct StationDoneScene: View {
    init() {}

    var body: some View {
        ViewBoxCanvas(width: 200, height: 120) { context in
            context.fill(svg: "M95 120C123 86 156 75 200 86V120Z", Palette.Illustration.hillBack)
            context.fill(svg: "M126 120C146 101 174 96 200 103V120Z", Palette.Illustration.hillMid)
            context.circle(60, 70, 16, Palette.teal)
            context.stroke(svg: "M53 70L58 75L67 64", Palette.onTeal, width: 2.6)
            context.circle(140, 46, 14, Palette.card)
            context.ring(140, 46, 14, Palette.ring, width: 2, dash: [4, 4])
        }
        .accessibilityHidden(true)
    }
}
