//  EmptyScene.swift
//  Studienfinder
//
//  D15 (Bauplan 3.3): Szene der Leerzustände (Entdecken, Merkliste, Weg), viewBox 160×110, Zuschnitt r 18.
//  Himmel sky, die beiden Hügel aus D7 (Pfaddaten wörtlich, waagerecht auf 160 Breite gestaucht und unten bündig),
//  Begleiter small links unten und eine Scheibe (80,44) r 26 in paper mit dem Motiv der Art:
//  • discover: Linse aus D5 `search` (dieselben Koordinaten, auf die Scheibe verschoben),
//  • saved: Lesezeichen in paper mit Umriss,
//  • path: Hügel und Weg aus D12, auf die Scheibe zugeschnitten. Ein Weg allein (path #F7E7B8) wäre auf der weißen
//    Scheibe im Hellmodus kaum zu sehen; der Hügel aus D12 trägt ihn wie dort.
//  Linien auf der Scheibe in inkOnLight bzw. strokeOnLight (Regel „Linien auf hellen Flächen“, 3.2).
//  Signatur eingefroren. Dekorativ, für VoiceOver ausgeblendet.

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
            let ill = Palette.Illustration.self
            context.rect(0, 0, 160, 110, rx: 18, Palette.sky)
            // Hügel aus D7 (viewBox 358×104): x auf 160 gestaucht, um 6 nach unten, damit sie unten abschließen.
            var hills = context
            hills.translateBy(x: 0, y: 6)
            hills.scaleBy(x: 160 / 358, y: 1)
            hills.fill(svg: "M0 78C70 60 130 64 179 72S290 68 358 62V104H0Z", ill.hillBack)
            hills.fill(svg: "M0 92C90 80 250 82 358 88V104H0Z", ill.hillMid)
            // Begleiter small links unten, vor dem vorderen Hügel.
            CompassCompanion.drawSmall(ringCenter: CGPoint(x: 30, y: 90), in: &context)
            // Scheibe mit Motiv
            context.circle(80, 44, 26, ill.paper)
            switch kind {
            case .discover:
                // D5 `search` (viewBox 68, Mitte 34/34) auf die Scheibenmitte 80/44 verschoben.
                var lens = context
                lens.translateBy(x: 46, y: 10)
                lens.circle(30, 30, 12, ill.paper)
                lens.ring(30, 30, 12, ill.inkOnLight, width: 2.4)
                lens.stroke(svg: "M39 39L49 49", ill.inkOnLight, width: 3.2)
            case .saved:
                let bookmark = "M72 30H88V60L80 54L72 60Z"
                context.fill(svg: bookmark, ill.paper)
                context.stroke(svg: bookmark, ill.strokeOnLight, width: 2)
            case .path:
                // D12 (viewBox 64×52) auf die Scheibe: Unterkante des Hügels auf der Unterkante der Scheibe.
                var scene = context
                scene.clip(to: Path(ellipseIn: CGRect(x: 54, y: 18, width: 52, height: 52)))
                scene.translateBy(x: 48, y: 18)
                scene.fill(svg: "M0 36C18 28 40 28 64 33V52H0Z", ill.hillMid)
                scene.stroke(svg: "M12 52C16 44 34 44 40 32", ill.path, width: 6)
            }
        }
        .accessibilityHidden(true)
    }
}
