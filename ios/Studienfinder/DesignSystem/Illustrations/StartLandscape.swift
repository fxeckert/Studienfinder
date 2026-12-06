//  StartLandscape.swift
//  Studienfinder
//
//  D1 (Bauplan 3.3): Landschaft mit Weg, Wegweiser, Wanderer und Begleiter; Hero der Onboarding-Seite 1,
//  viewBox 358×318, Zuschnitt r 28 (der Weg ragt bis y 330 und wird abgeschnitten). Variante `ConversationScene`
//  (viewBox 188×170): Gespräch auf der Bank für Onboarding-Seite 2 und „Bereit fürs Arztgespräch“.
//  Pfaddaten wörtlich aus Mockup S1. Farben nur aus `Palette`; Linien auf hellen Flächen (Sprechblase sun, Gesicht des
//  Begleiters) in inkOnLight (Regel 3.2). Wolken im Dunkelmodus mit `cloudOpacity`.
//  Signaturen eingefroren. Dekorativ, für VoiceOver ausgeblendet.

import SwiftUI

struct StartLandscape: View {
    init() {}

    var body: some View {
        ViewBoxCanvas(width: 358, height: 318, clipRadius: 28) { context in
            Self.drawBackdrop(in: &context, includesCloud1: true)
            Self.drawConversation(in: &context)
            Self.drawForeground(in: &context)
        }
        .accessibilityHidden(true)
    }

    /// Himmel, Sonne, Wolken und hinterer Hügel (S1-Koordinaten). `sun`: Mittelpunkt und Radien von Halo und Sonne.
    fileprivate static func drawBackdrop(
        in context: inout GraphicsContext, includesCloud1: Bool,
        sun: (x: CGFloat, y: CGFloat, halo: CGFloat, core: CGFloat) = (304, 48, 34, 22)
    ) {
        let cloud = Palette.Illustration.cloud
        context.rect(0, 0, 358, 318, Palette.sky)
        context.circle(sun.x, sun.y, sun.halo, Palette.sunHalo)
        context.circle(sun.x, sun.y, sun.core, Palette.sun)
        if includesCloud1 {
            context.group(opacity: context.cloudOpacity) { layer in
                layer.circle(70, 86, 13, cloud)
                layer.circle(88, 79, 17, cloud)
                layer.circle(106, 88, 11, cloud)
                layer.rect(57, 86, 60, 13, rx: 6.5, cloud)
            }
        }
        context.group(opacity: 0.8 * context.cloudOpacity) { layer in
            layer.circle(190, 48, 9, cloud)
            layer.circle(203, 43, 12, cloud)
            layer.rect(181, 47, 34, 10, rx: 5, cloud)
        }
        context.fill(svg: "M0 192C60 158 120 158 180 182S300 168 358 158V318H0Z", Palette.Illustration.hillBack)
    }

    /// Bank, zwei Personen im Gespräch, Sprechblasen und mittlerer Hügel (S1-Koordinaten).
    fileprivate static func drawConversation(in context: inout GraphicsContext) {
        let brown = Palette.Illustration.brown
        // Bank
        context.rect(236, 170, 38, 5, rx: 2.5, brown)
        context.rect(240, 175, 3, 9, brown)
        context.rect(267, 175, 3, 9, brown)
        // Personen
        context.rect(238, 154, 12, 17, rx: 6, Palette.sun)
        context.circle(244, 147, 6, Palette.Illustration.skin)
        context.rect(260, 154, 12, 17, rx: 6, Palette.Illustration.clothesBlue)
        context.circle(266, 147, 6, brown)
        // Sprechblase 1 (paper) mit drei Punkten
        context.rect(214, 116, 34, 22, rx: 10, Palette.Illustration.paper)
        context.fill(svg: "M224 137L222 145L232 137Z", Palette.Illustration.paper)
        context.circle(223, 127, 2.4, Palette.teal)
        context.circle(231, 127, 2.4, Palette.teal)
        context.circle(239, 127, 2.4, Palette.teal)
        // Sprechblase 2 (sun) mit Zeilen – Linien auf heller Fläche
        context.rect(258, 106, 38, 24, rx: 11, Palette.sun)
        context.fill(svg: "M282 129L286 137L276 129Z", Palette.sun)
        context.stroke(svg: "M266 115H288M266 121H281", Palette.Illustration.inkOnLight, width: 2.2)
        // mittlerer Hügel
        context.fill(svg: "M0 232C80 198 160 204 220 222S320 220 358 208V318H0Z", Palette.Illustration.hillMid)
    }

    /// Vorderer Hügel, Weg, Bäume, Wegweiser, Wanderer und Begleiter (S1-Koordinaten).
    private static func drawForeground(in context: inout GraphicsContext) {
        let ill = Palette.Illustration.self
        context.fill(svg: "M0 272C100 248 220 256 358 264V318H0Z", ill.hillFront)
        // Weg in drei Teilen, rundes Linienende; Strichelung über die ganze Länge
        context.stroke(svg: "M168 330C172 300 246 296 238 268", ill.path, width: 28)
        context.stroke(svg: "M238 268C232 248 198 238 214 218", ill.path, width: 16)
        context.stroke(svg: "M214 218C226 202 254 198 254 184", ill.path, width: 9)
        context.stroke(svg: "M168 330C172 300 246 296 238 268C232 248 198 238 214 218C226 202 254 198 254 186",
                       ill.pathDash, width: 2, dash: [5, 7], cap: .butt)
        // Bäume
        context.rect(58, 214, 4, 16, ill.brown)
        context.circle(60, 208, 12, ill.treeA)
        context.rect(94, 206, 4, 14, ill.brown)
        context.circle(96, 201, 9, ill.treeB)
        context.rect(318, 222, 4, 16, ill.brown)
        context.circle(320, 216, 12, ill.treeA)
        // Wegweiser
        context.rect(104, 238, 5, 44, rx: 2, ill.clothesBlue)
        context.fill(svg: "M109 242H142L150 249L142 256H109Z", Palette.sun)
        context.fill(svg: "M104 262H76L68 268L76 274H104Z", ill.paper)
        // Wanderer (ältere Person)
        context.stroke(svg: "M197 296L191 314", ill.strokeInk, width: 5)
        context.stroke(svg: "M205 296L212 313", ill.strokeInk, width: 5)
        context.rect(181, 266, 11, 22, rx: 4, Palette.sun)
        context.rect(188, 262, 22, 38, rx: 10, ill.clothesBlue)
        context.stroke(svg: "M207 272L215 288", ill.skin, width: 4)
        context.circle(200, 251, 10, ill.skin)
        context.fill(svg: "M190 250A10 10 0 0 1 210 249Q200 244 190 250Z", ill.hairGrey)
        // Begleiter klein mit Lächeln
        context.fill(svg: "M152 262L157 270L152 274L147 270Z", Palette.sun)
        context.circle(152, 290, 16, Palette.teal)
        context.circle(152, 291, 11, ill.paper)
        context.circle(148, 289, 1.8, ill.inkOnLight)
        context.circle(156, 289, 1.8, ill.inkOnLight)
        context.stroke(svg: "M148 294Q152 297 156 294", ill.inkOnLight, width: 1.6)
    }
}

/// Variante von D1: nur Himmel, Sonne, Wolke 2, hinterer Hügel, Bank, Personen, Sprechblasen und mittlerer Hügel,
/// um (−170, −30) verschoben, viewBox 188×170. Zuschnitt r 22 (der Plan nennt keinen; gleiche Form wie D7).
struct ConversationScene: View {
    init() {}

    var body: some View {
        ViewBoxCanvas(width: 188, height: 170, clipRadius: 22) { context in
            context.translateBy(x: -170, y: -30)
            // Sonne samt Halo ganz in der Szene (Korrektur K31): Bei S1 (304, 48, Halo 34) ragte der Halo im Ausschnitt
            // oben 16 über den Rand. Mitte im Ausschnitt (150, 44), Halo 30, Abstand zur Sprechblase rechts unten ≥ 10.
            StartLandscape.drawBackdrop(in: &context, includesCloud1: false, sun: (320, 74, 30, 20))
            StartLandscape.drawConversation(in: &context)
        }
        .accessibilityHidden(true)
    }
}
