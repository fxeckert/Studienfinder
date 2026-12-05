//  StartLandscape.swift
//  Studienfinder
//
//  D1 (Bauplan 3.3): Landschaft mit Weg, Wegweiser, Wanderer und Begleiter; Hero der Onboarding-Seite 1,
//  viewBox 358×318, Zuschnitt r 28. Variante `ConversationScene` (viewBox 188×170): Gespräch auf der Bank für
//  Onboarding-Seite 2 und „Bereit fürs Arztgespräch“.
//  PLATZHALTER (P0c): Himmel, Sonne, Hügel und Weg; die vollständige Zeichnung nach 3.3 folgt in P0d.
//  Signaturen sind eingefroren. Dekorativ, für VoiceOver ausgeblendet.

import SwiftUI

struct StartLandscape: View {
    init() {}

    var body: some View {
        ViewBoxCanvas(width: 358, height: 318, clipRadius: 28) { context in
            context.rect(0, 0, 358, 318, Palette.sky)
            context.circle(304, 48, 34, Palette.sunHalo)
            context.circle(304, 48, 22, Palette.sun)
            context.fill(svg: "M0 192C60 158 120 158 180 182S300 168 358 158V318H0Z", Palette.Illustration.hillBack)
            context.fill(svg: "M0 232C80 198 160 204 220 222S320 220 358 208V318H0Z", Palette.Illustration.hillMid)
            context.fill(svg: "M0 272C100 248 220 256 358 264V318H0Z", Palette.Illustration.hillFront)
            context.stroke(svg: "M168 330C172 300 246 296 238 268", Palette.Illustration.path, width: 28)
        }
        .accessibilityHidden(true)
    }
}

struct ConversationScene: View {
    init() {}

    var body: some View {
        ViewBoxCanvas(width: 188, height: 170) { context in
            context.rect(0, 0, 188, 170, Palette.sky)
            context.circle(134, 18, 22, Palette.sun)
            context.fill(svg: "M0 132C60 110 130 116 188 124V170H0Z", Palette.Illustration.hillMid)
            context.rect(68, 124, 12, 17, rx: 6, Palette.sun)
            context.rect(90, 124, 12, 17, rx: 6, Palette.Illustration.clothesBlue)
        }
        .accessibilityHidden(true)
    }
}
