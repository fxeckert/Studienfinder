//  StationDoneScene.swift
//  Studienfinder
//
//  D16 (Bauplan 3.3): Szene „Station erledigt“ (`StationDoneView`, P2), viewBox 200×120, Zuschnitt r 18.
//  Sonne und Hügel aus D3 (Pfaddaten wörtlich; der gezeichnete Teil x 170…358 auf 200 Breite skaliert, unten bündig),
//  ein Weg mit zwei Knoten – erledigter Knoten (60,70) r 16 teal mit Haken onTeal, nächster Knoten (140,46) r 14 card
//  mit gestricheltem Ring `ring` – und der Begleiter small bei (100,80). Weg wie in D3: path 7 mit Strichelung.
//  Der Plan nennt keinen Hintergrund; ohne Himmel stünde der Weg (path #F7E7B8) im Hellmodus fast unsichtbar auf
//  page. Deshalb Himmel sky mit r 18 wie D15. Kein Konfetti, keine Sterne, keine Belohnung.
//  Signatur eingefroren. Dekorativ, für VoiceOver ausgeblendet.

import SwiftUI

struct StationDoneScene: View {
    init() {}

    var body: some View {
        ViewBoxCanvas(width: 200, height: 120, clipRadius: 18) { context in
            let ill = Palette.Illustration.self
            context.rect(0, 0, 200, 120, rx: 18, Palette.sky)
            // D3 (viewBox 358×118), Ausschnitt ab x 170, auf 200 Breite skaliert; Unterkante 118 → 120.
            var backdrop = context
            let scale: CGFloat = 200 / 188
            backdrop.translateBy(x: 0, y: 120)
            backdrop.scaleBy(x: scale, y: scale)
            backdrop.translateBy(x: -170, y: -118)
            backdrop.circle(246, 26, 12, Palette.sun)
            backdrop.fill(svg: "M170 118C220 82 280 70 358 82V118Z", ill.hillBack)
            backdrop.fill(svg: "M226 118C262 98 312 92 358 100V118Z", ill.hillMid)
            // Weg durch beide Knoten
            let way = "M-6 116C16 102 40 84 60 70C80 56 112 52 140 46C162 41 184 34 206 30"
            context.stroke(svg: way, ill.path, width: 7)
            context.stroke(svg: way, ill.pathDash, width: 1.6, dash: [4, 5], cap: .butt)
            // Erledigter Knoten mit Haken (Form wie D5 `yes`, auf r 16 vergrößert)
            context.circle(60, 70, 16, Palette.teal)
            context.stroke(svg: "M52 70L58 76L69.3 63.3", Palette.onTeal, width: 3.2)
            // Nächster Knoten
            context.circle(140, 46, 14, Palette.card)
            context.ring(140, 46, 14, Palette.ring, width: 2, dash: [4, 4])
            // Begleiter small
            CompassCompanion.drawSmall(ringCenter: CGPoint(x: 100, y: 80), in: &context)
        }
        .accessibilityHidden(true)
    }
}
