//  CriteriaTileSymbol.swift
//  Studienfinder
//
//  D9 (Bauplan 3.3): Dokument mit Zeichen für die Kriterien-Kacheln und `CriterionBadge`, viewBox 24.
//  open = Fragezeichen, met = Haken, notMet = Minus; alle gleich gewichtet. Dokument in inkSecondary, das Zeichen
//  im Kreis in ink (K-ds-13: bei 24 pt wirkten 1,6-pt-Linien besonders im Dunkelmodus zu schwach; jetzt 1,9 bzw. 2).
//  P0c zeichnet nach 3.3, weil `CriterionBadge` es schon nutzt. Signatur eingefroren. Dekorativ, für VoiceOver
//  ausgeblendet (der Text steht daneben).

import SwiftUI

struct CriteriaTileSymbol: View {
    let kind: CriterionTileKind

    init(_ kind: CriterionTileKind) {
        self.kind = kind
    }

    var body: some View {
        let kind = kind
        ViewBoxCanvas(width: 24, height: 24) { context in
            let line = Palette.inkSecondary
            let mark = Palette.ink
            context.rect(3, 2, 13, 17, rx: 2, Palette.card)
            context.stroke(svg: "M5 2H14A2 2 0 0 1 16 4V17A2 2 0 0 1 14 19H5A2 2 0 0 1 3 17V4A2 2 0 0 1 5 2Z",
                           line, width: 1.9)
            context.stroke(svg: "M6 7H13M6 10.5H10.5", line, width: 1.9)
            context.circle(17, 17, 5.5, Palette.card)
            context.ring(17, 17, 5.5, mark, width: 1.9)
            switch kind {
            case .open:
                context.stroke(svg: "M15.3 15.4C15.3 14.4 16.1 13.8 17 13.8C17.9 13.8 18.7 14.4 18.7 15.3C18.7 16.4 17 16.6 17 17.9",
                               mark, width: 1.8)
                context.circle(17, 19.9, 1.05, mark)
            case .met:
                context.stroke(svg: "M14.6 17.2L16.3 18.9L19.4 15.3", mark, width: 2)
            case .notMet:
                context.stroke(svg: "M14.5 17H19.5", mark, width: 2)
            }
        }
        .accessibilityHidden(true)
    }
}
