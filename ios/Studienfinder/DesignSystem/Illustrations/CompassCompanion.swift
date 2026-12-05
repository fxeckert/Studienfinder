//  CompassCompanion.swift
//  Studienfinder
//
//  D2 (Bauplan 3.3): abstrakte Begleitfigur aus Kompassrose – keine Ärztin, kein Arzt, keine Kleidung, kein
//  Stethoskop. large (viewBox 54×62, mit Lächeln), small (ohne Lächeln, aus S3) und tiny (aus S4).
//  Gesicht in paper, Augen und Lächeln in inkOnLight (Regel „Linien auf hellen Flächen“, 3.2).
//  Die Viewboxen von small (24×34) und tiny (16×25) umfassen die ganze Figur; „12×22“ in 3.3 ist die Ringmitte nach
//  der Verschiebung um (−240, −82). Die Szenen D3, D12, D15 und D16 zeichnen die Figur über `drawSmall`/`drawTiny`
//  mit denselben Pfaddaten. Signatur eingefroren. Dekorativ, für VoiceOver ausgeblendet.

import SwiftUI

struct CompassCompanion: View {
    enum Size { case large, small, tiny }

    let size: Size

    init(size: Size = .large) {
        self.size = size
    }

    var body: some View {
        Group {
            switch size {
            case .large:
                ViewBoxCanvas(width: 54, height: 62) { context in
                    context.fill(svg: "M27 2L33 12L27 17L21 12Z", Palette.sun)
                    context.circle(27, 38, 22, Palette.teal)
                    context.circle(27, 39, 15, Palette.Illustration.paper)
                    context.circle(22, 37, 2.2, Palette.Illustration.inkOnLight)
                    context.circle(32, 37, 2.2, Palette.Illustration.inkOnLight)
                    context.stroke(svg: "M22 43Q27 47 32 43", Palette.Illustration.inkOnLight, width: 2)
                }
            case .small:
                ViewBoxCanvas(width: 24, height: 34) { context in
                    CompassCompanion.drawSmall(ringCenter: CGPoint(x: 12, y: 22), in: &context)
                }
            case .tiny:
                ViewBoxCanvas(width: 16, height: 25) { context in
                    CompassCompanion.drawTiny(ringCenter: CGPoint(x: 8, y: 16), in: &context)
                }
            }
        }
        .accessibilityHidden(true)
    }

    /// Figur small (S3, ohne Lächeln) mit der Ringmitte `ringCenter` in Koordinaten des umgebenden Canvas.
    /// Pfaddaten wörtlich aus S3 (Ringmitte dort 252/104).
    static func drawSmall(ringCenter: CGPoint, in context: inout GraphicsContext) {
        var figure = context
        figure.translateBy(x: ringCenter.x - 252, y: ringCenter.y - 104)
        figure.fill(svg: "M252 84L256 90L252 93L248 90Z", Palette.sun)
        figure.circle(252, 104, 11, Palette.teal)
        figure.circle(252, 105, 7.5, Palette.Illustration.paper)
        figure.circle(249.5, 104, 1.3, Palette.Illustration.inkOnLight)
        figure.circle(254.5, 104, 1.3, Palette.Illustration.inkOnLight)
    }

    /// Figur tiny (S4) mit der Ringmitte `ringCenter` in Koordinaten des umgebenden Canvas.
    /// Pfaddaten wörtlich aus S4 (Ringmitte dort 22/33).
    static func drawTiny(ringCenter: CGPoint, in context: inout GraphicsContext) {
        var figure = context
        figure.translateBy(x: ringCenter.x - 22, y: ringCenter.y - 33)
        figure.fill(svg: "M22 18L25 23L22 25L19 23Z", Palette.sun)
        figure.circle(22, 33, 8, Palette.teal)
        figure.circle(22, 33.5, 5.5, Palette.Illustration.paper)
        figure.circle(20, 33, 1.1, Palette.Illustration.inkOnLight)
        figure.circle(24, 33, 1.1, Palette.Illustration.inkOnLight)
    }
}
