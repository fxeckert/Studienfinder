//  TrialHeaderScene.swift
//  Studienfinder
//
//  D7 (Bauplan 3.3): Kopfszene der Studie, viewBox 358×104, Zuschnitt r 22: Himmel, Sonne, zwei Wolken, zwei Hügel,
//  zwei Bäume und eine Scheibe in paper mit der Organ-Glyphe aus D6 (Faktor 1,35, zentriert auf 179/48).
//  Pfaddaten wörtlich aus Mockup S5. Die Glyphe liegt auf der hellen Scheibe und zeichnet ihre Linien deshalb in
//  strokeOnLight/inkOnLight (Regel 3.2). Ab AX-Größen höchstens 72 hoch (im Querformat begrenzt der Aufrufer auf
//  25 % der Höhe). Signatur eingefroren. Dekorativ, für VoiceOver ausgeblendet.

import SwiftUI
import Catalog

struct TrialHeaderScene: View {
    let topic: TrialTopic

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    init(topic: TrialTopic) {
        self.topic = topic
    }

    var body: some View {
        let topic = topic
        ViewBoxCanvas(width: 358, height: 104, clipRadius: 22) { context in
            let ill = Palette.Illustration.self
            context.rect(0, 0, 358, 104, Palette.sky)
            context.circle(300, 26, 13, Palette.sun)
            context.group(opacity: context.cloudOpacity) { layer in
                layer.circle(58, 28, 9, ill.cloud)
                layer.circle(70, 23, 12, ill.cloud)
                layer.rect(49, 28, 34, 9, rx: 4.5, ill.cloud)
                layer.circle(248, 40, 7, ill.cloud)
                layer.circle(258, 36, 9, ill.cloud)
                layer.rect(241, 40, 26, 7, rx: 3.5, ill.cloud)
            }
            context.fill(svg: "M0 78C70 60 130 64 179 72S290 68 358 62V104H0Z", ill.hillBack)
            context.fill(svg: "M0 92C90 80 250 82 358 88V104H0Z", ill.hillMid)
            context.rect(54, 74, 3, 12, ill.brown)
            context.circle(55.5, 70, 9, ill.treeA)
            context.rect(306, 66, 3, 12, ill.brown)
            context.circle(307.5, 62, 9, ill.treeB)
            context.circle(179, 48, 36, ill.paper)
            var glyph = context
            glyph.translateBy(x: 179 - 26 * 1.35, y: 48 - 26 * 1.35)
            glyph.scaleBy(x: 1.35, y: 1.35)
            OrganPictogram.drawGlyph(topic, onLight: true, in: &glyph)
        }
        .frame(maxHeight: dynamicTypeSize.isAccessibilitySize ? 72 : nil)
        .accessibilityHidden(true)
    }
}
