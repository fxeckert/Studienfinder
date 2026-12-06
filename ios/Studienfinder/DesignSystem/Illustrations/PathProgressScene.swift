//  PathProgressScene.swift
//  Studienfinder
//
//  D3 (Bauplan 3.3): kleine Wegszene rechts in `ProgressCard`. Pfaddaten wörtlich aus Mockup S3: Sonne, zwei Hügel,
//  Weg mit Strichelung, zwei Sprechblasen, Begleiter small. Zeilen auf der Sonnen-Blase in inkOnLight (Regel 3.2).
//  Ohne eigenen Hintergrund: die Karte (sky) liegt darunter.
//
//  Zuschnitt (Korrektur K-ds-12): Die Mock-viewBox 358×118 war links zu zwei Dritteln leer, weil die Karte dort den
//  Text trägt. Die Szene zeichnet nur noch den Ausschnitt x 180–358 (`viewBox` 178×118, Mock-Koordinaten um −180
//  verschoben) und ergänzt oben links eine kleine Wolke, damit sie für sich ausgewogen ist. `ProgressCard` setzt sie
//  mit `PathProgressScene.size` unten rechts ein; dort sieht sie aus wie bisher.
//  Signatur eingefroren. Dekorativ, für VoiceOver ausgeblendet.

import SwiftUI

struct PathProgressScene: View {
    /// Größe der Szene in Punkten (= viewBox), Seitenverhältnis 178:118.
    static let size = CGSize(width: 178, height: 118)

    init() {}

    var body: some View {
        ViewBoxCanvas(width: Self.size.width, height: Self.size.height) { context in
            let ill = Palette.Illustration.self
            // Wolke oben links (cloud, dunkel mit Deckkraft 0,18 wie in D1/D7), in Szenenkoordinaten.
            context.group(opacity: context.cloudOpacity) { cloud in
                cloud.circle(20, 30, 7, ill.cloud)
                cloud.circle(30, 25, 9.5, ill.cloud)
                cloud.circle(40, 30, 6, ill.cloud)
                cloud.rect(13, 30, 33, 7, rx: 3.5, ill.cloud)
            }
            // Ab hier Mock-Koordinaten der viewBox 358×118.
            context.translateBy(x: -180, y: 0)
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
