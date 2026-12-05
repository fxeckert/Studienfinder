//  PathProgressScene.swift
//  Studienfinder
//
//  D3 (Bauplan 3.3): kleine Wegszene rechts in `ProgressCard`, viewBox 358×118; die Karte schneidet links ab.
//  Pfaddaten wörtlich aus Mockup S3: Sonne, zwei Hügel, Weg mit Strichelung, zwei Sprechblasen, Begleiter small.
//  Zeilen auf der Sonnen-Blase in inkOnLight (Regel 3.2). Ohne eigenen Hintergrund: die Karte (sky) liegt darunter.
//  Signatur eingefroren. Dekorativ, für VoiceOver ausgeblendet.

import SwiftUI

struct PathProgressScene: View {
    init() {}

    var body: some View {
        ViewBoxCanvas(width: 358, height: 118) { context in
            let ill = Palette.Illustration.self
            context.circle(246, 26, 12, Palette.sun)
            context.fill(svg: "M170 118C220 82 280 70 358 82V118Z", ill.hillBack)
            context.fill(svg: "M226 118C262 98 312 92 358 100V118Z", ill.hillMid)
            context.stroke(svg: "M206 120C238 104 268 106 296 84", ill.path, width: 7)
            context.stroke(svg: "M206 120C238 104 268 106 296 84", ill.pathDash, width: 1.6, dash: [4, 5], cap: .butt)
            // Blase paper mit drei Punkten
            context.rect(276, 56, 26, 17, rx: 8, ill.paper)
            context.fill(svg: "M283 72L281 78L289 72Z", ill.paper)
            context.circle(283, 64.5, 1.8, Palette.teal)
            context.circle(289, 64.5, 1.8, Palette.teal)
            context.circle(295, 64.5, 1.8, Palette.teal)
            // Blase sun mit Zeilen
            context.rect(298, 44, 28, 18, rx: 8.5, Palette.sun)
            context.fill(svg: "M317 61L320 67L312 61Z", Palette.sun)
            context.stroke(svg: "M304 51H320M304 56H315", ill.inkOnLight, width: 1.8)
            // Begleiter small bei (252,104)
            CompassCompanion.drawSmall(ringCenter: CGPoint(x: 252, y: 104), in: &context)
        }
        .accessibilityHidden(true)
    }
}
