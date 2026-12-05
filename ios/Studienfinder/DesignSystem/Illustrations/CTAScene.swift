//  CTAScene.swift
//  Studienfinder
//
//  D12 (Bauplan 3.3): kleine Szene der Karte „Eigenes Profil anlegen“ (`StartOwnProfileButton`, Stil ctaCard),
//  viewBox 64×52, Zuschnitt r 14: Himmel, Sonne, Hügel, Weg und Begleiter tiny. Pfaddaten wörtlich aus Mockup S4;
//  der Begleiter steht dort links am Weg (Ringmitte 22/33, die Koordinaten von D2 tiny).
//  Signatur eingefroren. Dekorativ, für VoiceOver ausgeblendet.

import SwiftUI

struct CTAScene: View {
    init() {}

    var body: some View {
        ViewBoxCanvas(width: 64, height: 52, clipRadius: 14) { context in
            context.rect(0, 0, 64, 52, rx: 14, Palette.sky)
            context.circle(50, 13, 6, Palette.sun)
            context.fill(svg: "M0 36C18 28 40 28 64 33V52H0Z", Palette.Illustration.hillMid)
            context.stroke(svg: "M12 52C16 44 34 44 40 32", Palette.Illustration.path, width: 6)
            CompassCompanion.drawTiny(ringCenter: CGPoint(x: 22, y: 33), in: &context)
        }
        .accessibilityHidden(true)
    }
}
