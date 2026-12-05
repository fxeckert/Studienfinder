//  CompassCompanion.swift
//  Studienfinder
//
//  D2 (Bauplan 3.3): abstrakte Begleitfigur aus Kompassrose – keine Ärztin, kein Arzt, keine Kleidung, kein
//  Stethoskop. large (viewBox 54×62, mit Lächeln), small (ohne Lächeln, aus S3) und tiny (aus S4).
//  Gesicht in paper, Augen und Lächeln in inkOnLight (Regel „Linien auf hellen Flächen“, 3.2).
//  P0c zeichnet die Figur nach den Koordinaten aus 3.3; die Viewboxen von small und tiny sind auf die Figur
//  zugeschnitten. Signatur eingefroren. Dekorativ, für VoiceOver ausgeblendet.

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
                // Aus S3 um (−240, −82) verschoben; Viewbox 24×34 umfasst Raute und Ring (r 11).
                ViewBoxCanvas(width: 24, height: 34) { context in
                    context.translateBy(x: -240, y: -82)
                    context.fill(svg: "M252 84L256 90L252 93L248 90Z", Palette.sun)
                    context.circle(252, 104, 11, Palette.teal)
                    context.circle(252, 105, 7.5, Palette.Illustration.paper)
                    context.circle(249.5, 104, 1.3, Palette.Illustration.inkOnLight)
                    context.circle(254.5, 104, 1.3, Palette.Illustration.inkOnLight)
                }
            case .tiny:
                // Aus S4 um (−14, −17) verschoben; Viewbox 16×25 umfasst Raute und Ring (r 8).
                ViewBoxCanvas(width: 16, height: 25) { context in
                    context.translateBy(x: -14, y: -17)
                    context.fill(svg: "M22 18L25 23L22 25L19 23Z", Palette.sun)
                    context.circle(22, 33, 8, Palette.teal)
                    context.circle(22, 33.5, 5.5, Palette.Illustration.paper)
                    context.circle(20, 33, 1.1, Palette.Illustration.inkOnLight)
                    context.circle(24, 33, 1.1, Palette.Illustration.inkOnLight)
                }
            }
        }
        .accessibilityHidden(true)
    }
}
