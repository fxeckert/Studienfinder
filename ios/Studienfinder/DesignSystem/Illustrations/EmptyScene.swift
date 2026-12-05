//  EmptyScene.swift
//  Studienfinder
//
//  D15 (Bauplan 3.3): Szene der Leerzustände, viewBox 160×110 (Entdecken, Merkliste, Weg).
//  PLATZHALTER (P0c): Himmel, Hügel und Scheibe; Motive und Begleiter folgen in P0d. Signatur eingefroren.
//  Dekorativ, für VoiceOver ausgeblendet.

import SwiftUI

struct EmptyScene: View {
    enum Kind { case discover, saved, path }

    let kind: Kind

    init(_ kind: Kind) {
        self.kind = kind
    }

    var body: some View {
        let kind = kind
        ViewBoxCanvas(width: 160, height: 110, clipRadius: 18) { context in
            context.rect(0, 0, 160, 110, rx: 18, Palette.sky)
            context.fill(svg: "M0 82C31 65 58 69 80 76S130 72 160 66V110H0Z", Palette.Illustration.hillBack)
            context.fill(svg: "M0 96C40 85 112 87 160 92V110H0Z", Palette.Illustration.hillMid)
            context.circle(80, 44, 26, Palette.Illustration.paper)
            switch kind {
            case .discover:
                context.ring(76, 40, 9, Palette.Illustration.inkOnLight, width: 2.4)
            case .saved:
                context.stroke(svg: "M72 30H88V60L80 54L72 60Z", Palette.Illustration.strokeOnLight, width: 2)
            case .path:
                context.stroke(svg: "M68 60C72 52 86 52 92 40", Palette.Illustration.path, width: 6)
            }
        }
        .accessibilityHidden(true)
    }
}
