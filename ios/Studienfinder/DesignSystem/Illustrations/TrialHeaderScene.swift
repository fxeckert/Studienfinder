//  TrialHeaderScene.swift
//  Studienfinder
//
//  D7 (Bauplan 3.3): Kopfszene der Studie, viewBox 358×104, Zuschnitt r 22, mit der Organ-Glyphe aus D6 auf einer
//  Scheibe. Ab AX-Größen höchstens 72 hoch (im Querformat begrenzt der Aufrufer auf 25 % der Höhe).
//  PLATZHALTER (P0c): Himmel, Sonne, Hügel und Scheibe mit Glyphe; Wolken und Bäume folgen in P0d.
//  Signatur eingefroren. Dekorativ, für VoiceOver ausgeblendet.

import SwiftUI
import Catalog

struct TrialHeaderScene: View {
    let topic: TrialTopic

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    init(topic: TrialTopic) {
        self.topic = topic
    }

    var body: some View {
        ViewBoxCanvas(width: 358, height: 104, clipRadius: 22) { context in
            context.rect(0, 0, 358, 104, Palette.sky)
            context.circle(300, 26, 13, Palette.sun)
            context.fill(svg: "M0 78C70 60 130 64 179 72S290 68 358 62V104H0Z", Palette.Illustration.hillBack)
            context.fill(svg: "M0 92C90 80 250 82 358 88V104H0Z", Palette.Illustration.hillMid)
            context.circle(179, 48, 36, Palette.Illustration.paper)
            var glyph = context
            glyph.translateBy(x: 179 - 26 * 1.35, y: 48 - 26 * 1.35)
            glyph.scaleBy(x: 1.35, y: 1.35)
            OrganPictogram.drawGlyph(topic, in: &glyph)
        }
        .frame(maxHeight: dynamicTypeSize.isAccessibilitySize ? 72 : nil)
        .accessibilityHidden(true)
    }
}
