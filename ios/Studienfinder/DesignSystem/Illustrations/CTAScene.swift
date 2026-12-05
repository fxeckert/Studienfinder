//  CTAScene.swift
//  Studienfinder
//
//  D12 (Bauplan 3.3): kleine Szene der Karte „Eigenes Profil anlegen“ (`StartOwnProfileButton`, Stil ctaCard),
//  viewBox 64×52. P0c zeichnet nach 3.3. Signatur eingefroren. Dekorativ, für VoiceOver ausgeblendet.

import SwiftUI

struct CTAScene: View {
    init() {}

    var body: some View {
        ViewBoxCanvas(width: 64, height: 52, clipRadius: 14) { context in
            context.rect(0, 0, 64, 52, rx: 14, Palette.sky)
            context.circle(50, 13, 6, Palette.sun)
            context.fill(svg: "M0 36C18 28 40 28 64 33V52H0Z", Palette.Illustration.hillMid)
            context.stroke(svg: "M12 52C16 44 34 44 40 32", Palette.Illustration.path, width: 6)
            // Begleiter tiny (D2) bei der Wegspitze.
            context.fill(svg: "M44 14L47 19L44 21L41 19Z", Palette.sun)
            context.circle(44, 29, 8, Palette.teal)
            context.circle(44, 29.5, 5.5, Palette.Illustration.paper)
            context.circle(42, 29, 1.1, Palette.Illustration.inkOnLight)
            context.circle(46, 29, 1.1, Palette.Illustration.inkOnLight)
        }
        .accessibilityHidden(true)
    }
}
