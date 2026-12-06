//  OrganPictogram.swift
//  Studienfinder
//
//  D6 (Bauplan 3.3): Organ-Piktogramm je `TrialTopic`, viewBox 52 auf Kachel pictoTile (rx 14). Abstrakt, flach,
//  keine roten Töne, kein Blut, keine Anatomie-Details; `blut` ist bewusst eine Form in Palettenfarben.
//  `lunge` wörtlich aus Mockup S4, die anderen nach der Tabelle in 3.3 – außer `brust`: Die Form aus 3.3 (Bogen,
//  Punkt, zwei kleine Bögen) las sich als lächelndes Gesicht und ist durch eine neutrale Brustbild-Silhouette mit
//  Markierung ersetzt (Korrektur K-ds-10). Die Glyphen (ohne Kachel) nutzen auch D5
//  (`lungs`, `breast`) und D7 (auf der Scheibe in paper, dort mit `onLight`).
//  Linien auf paper in strokeOnLight/inkOnLight (Regel 3.2); freie Linien auf der Kachel in `stroke`.
//  Signatur eingefroren. Dekorativ, für VoiceOver ausgeblendet (der Bereich steht im Titel der Studie).

import SwiftUI
import Catalog

struct OrganPictogram: View {
    let topic: TrialTopic
    let showsTile: Bool

    init(_ topic: TrialTopic, showsTile: Bool = true) {
        self.topic = topic
        self.showsTile = showsTile
    }

    var body: some View {
        let topic = topic
        let showsTile = showsTile
        ViewBoxCanvas(width: 52, height: 52) { context in
            if showsTile {
                context.rect(0, 0, 52, 52, rx: 14, Palette.pictoTile)
            }
            OrganPictogram.drawGlyph(topic, in: &context)
        }
        .accessibilityHidden(true)
    }

    /// Glyphe ohne Kachel in viewBox 52. `onLight`: Die Glyphe liegt auf einer hellen Fläche (Scheibe paper in D7);
    /// freie Linien in `stroke`/`strokeInk` werden dann zu strokeOnLight/inkOnLight (Regel 3.2).
    static func drawGlyph(_ topic: TrialTopic, onLight: Bool = false, in context: inout GraphicsContext) {
        let ill = Palette.Illustration.self
        let teal = Palette.teal
        let tealLight = Palette.tealLight
        /// Linie in `stroke`, die frei auf der Kachel liegt.
        let line = onLight ? ill.strokeOnLight : ill.stroke
        switch topic {
        case .lunge:
            context.fill(svg: "M22 17C15 17 10 27 10 35C10 40 13 42 17 41L22.5 39.5C23.5 39 24 38 24 37V20C24 18 23 17 22 17Z",
                         ill.lung)
            context.fill(svg: "M30 17C37 17 42 27 42 35C42 40 39 42 35 41L29.5 39.5C28.5 39 28 38 28 37V20C28 18 29 17 30 17Z",
                         ill.lung)
            // Die Bronchien liegen teils auf den hellen Flügeln (lung ist in beiden Modi hell): immer strokeOnLight.
            context.stroke(svg: "M26 9V23M26 22L19 29M26 22L33 29", ill.strokeOnLight, width: 2.8)
        case .brust:
            // Neutrale Brustbild-Silhouette (Kopf ohne Gesicht, Schultern, Oberkörper) in teal mit einer gestrichelten
            // Markierung auf einer Seite der Brust. Bewusst asymmetrisch und ohne Bögen oder Punkte, die sich als
            // Gesicht lesen ließen; keine Schleife, keine Anatomie-Details, nicht geschlechtsbezogen.
            context.circle(26, 10.5, 6, teal)
            context.fill(svg: "M26 19C31.5 19 36.4 19.6 39.8 21.2C42.6 22.5 44 25 44 28.2V46H8V28.2C8 25 9.4 22.5 12.2 21.2C15.6 19.6 20.5 19 26 19Z",
                         teal)
            // Markierung: gestrichelter Kreis in onTeal (4,16:1 hell, 7,04:1 dunkel auf teal).
            context.ring(32.5, 31.5, 5.5, Palette.onTeal, width: 2, dash: [3, 2.2])
        case .blut:
            context.circle(20, 30, 9, tealLight)
            context.circle(32, 30, 9, teal.opacity(0.85))
            context.circle(26, 20, 9, ill.lung)
        case .kopfNerven:
            let head = "M18 42V35C13 31 12 24 15 19C19 12 29 9 35 14C40 18 41 24 38 29L40 34H35V42"
            context.fill(svg: head, ill.paper)
            context.stroke(svg: head, ill.strokeOnLight, width: 2)
            context.stroke(svg: "M24 22L31 20L28 28Z", teal, width: 1.4)
            context.circle(24, 22, 2.2, teal)
            context.circle(31, 20, 2.2, teal)
            context.circle(28, 28, 2.2, teal)
        case .herz:
            context.fill(svg: "M26 40C26 40 12 31 12 22A7 7 0 0 1 26 19A7 7 0 0 1 40 22C40 31 26 40 26 40Z", teal)
            context.stroke(svg: "M18 22A4 4 0 0 1 22 18", ill.paper, width: 2)
        case .verdauung:
            context.stroke(svg: "M20 12C20 20 14 22 14 30C14 38 22 42 30 40C38 38 40 30 34 26C30 23 30 18 32 12",
                           teal, width: 4)
            context.circle(32, 12, 2.5, tealLight)
        case .haut:
            context.stroke(svg: "M10 20Q18 15 26 20T42 20M10 28Q18 23 26 28T42 28", teal, width: 2.6)
            context.stroke(svg: "M10 36Q18 31 26 36T42 36", tealLight, width: 2.6)
        case .nierenUnterleib:
            let bean = "M18 14C11 14 9 24 12 30C14 35 20 36 22 32C23 29 20 27 20 24C20 21 23 19 22 16C21 14 20 14 18 14Z"
            context.fill(svg: bean, teal)
            var mirrored = context
            mirrored.translateBy(x: 52, y: 0)
            mirrored.scaleBy(x: -1, y: 1)
            mirrored.fill(svg: bean, teal)
            context.stroke(svg: "M22 32L26 40L30 32", line, width: 2)
        case .knochenGelenke:
            // Knochen als Schattenriss: erst der Umriss (stroke 2 außen um jede Form), dann die paper-Flächen, damit
            // Schaft und Gelenkköpfe ohne innere Linien verschmelzen. Kreispaare und Schaft aus 3.3.
            let knobs: [(CGFloat, CGFloat)] = [(15, 15), (19, 11), (37, 37), (33, 41)]
            for (x, y) in knobs {
                context.circle(x, y, 5, ill.strokeOnLight)
            }
            context.stroke(svg: "M18 18L34 34", ill.strokeOnLight, width: 8)
            for (x, y) in knobs {
                context.circle(x, y, 3, ill.paper)
            }
            context.stroke(svg: "M18 18L34 34", ill.paper, width: 4)
        case .augeOhr:
            let eye = "M8 26C14 16 38 16 44 26C38 36 14 36 8 26Z"
            context.fill(svg: eye, ill.paper)
            context.stroke(svg: eye, ill.strokeOnLight, width: 2)
            context.circle(26, 26, 6, teal)
            context.circle(26, 26, 2.5, ill.inkOnLight)
        case .allgemein:
            context.circle(26, 26, 16, ill.paper)
            context.ring(26, 26, 16, ill.strokeOnLight, width: 2)
            context.fill(svg: "M26 12L30 26L26 40L22 26Z", teal)
            context.circle(26, 26, 2.5, Palette.sun)
        }
    }
}
