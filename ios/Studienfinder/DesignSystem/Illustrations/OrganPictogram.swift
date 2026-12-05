//  OrganPictogram.swift
//  Studienfinder
//
//  D6 (Bauplan 3.3): Organ-Piktogramm je `TrialTopic`, viewBox 52 auf Kachel pictoTile (rx 14). Abstrakt, flach,
//  keine roten Töne, kein Blut, keine Anatomie-Details. Die Glyphen (ohne Kachel) nutzt auch D7.
//  PLATZHALTER (P0c): `lunge` ist nach 3.3 gezeichnet, die anderen Bereiche zeigen ein neutrales Zeichen; die
//  übrigen Glyphen folgen in P0d. Signatur eingefroren. Dekorativ, für VoiceOver ausgeblendet (der Bereich steht
//  im Titel der Studie).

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
        ViewBoxCanvas(width: 52, height: 52) { context in
            if showsTile {
                context.rect(0, 0, 52, 52, rx: 14, Palette.pictoTile)
            }
            OrganPictogram.drawGlyph(topic, in: &context)
        }
        .accessibilityHidden(true)
    }

    /// Glyphe ohne Kachel in viewBox 52 (auch für `TrialHeaderScene`).
    static func drawGlyph(_ topic: TrialTopic, in context: inout GraphicsContext) {
        switch topic {
        case .lunge:
            context.fill(svg: "M22 17C15 17 10 27 10 35C10 40 13 42 17 41L22.5 39.5C23.5 39 24 38 24 37V20C24 18 23 17 22 17Z",
                         Palette.Illustration.lung)
            context.fill(svg: "M30 17C37 17 42 27 42 35C42 40 39 42 35 41L29.5 39.5C28.5 39 28 38 28 37V20C28 18 29 17 30 17Z",
                         Palette.Illustration.lung)
            context.stroke(svg: "M26 9V23M26 22L19 29M26 22L33 29", Palette.Illustration.stroke, width: 2.8)
        default:
            context.circle(26, 26, 13, Palette.tealLight)
            context.circle(26, 26, 6, Palette.teal)
        }
    }
}
