//  AnswerPictogram.swift
//  Studienfinder
//
//  D5 (Bauplan 3.3): Piktogramme der Antwortkarten, viewBox 68 auf Kachel pictoTile (rx 16). Stil: Hauptfläche
//  teal, zweite Fläche tealLight, Akzent sun, Linien auf Papier inkOnLight/strokeOnLight; kein Rot, keine
//  realistische Medizin.
//  PLATZHALTER (P0c): `yes`, `no`, `spread`, `local` und `unknown` sind nach 3.3 gezeichnet, alle anderen Arten
//  zeigen ein neutrales Zeichen; die übrigen Zeichnungen folgen in P0d. Signatur und Fälle sind eingefroren.
//  Dekorativ, für VoiceOver ausgeblendet.

import SwiftUI

struct AnswerPictogram: View {
    enum Kind: String, CaseIterable {
        // aus dem Mock
        case spread, local, unknown
        // neu
        case yes, no, calendar, personA, personB, personNeutral, circleEmpty, circleDot, drop, moon, calendarCheck
        case shield, lungs, breast, neuron, search, cellsA, cellsB, cellsC, stage, brain, ruler, dna, testTube
        case listCheck, listOpen, shoeRun, shoeWalk, house, armchair, bed, numberCard, pill, shieldPlus, housePin, map
    }

    let kind: Kind

    init(_ kind: Kind) {
        self.kind = kind
    }

    var body: some View {
        ViewBoxCanvas(width: 68, height: 68) { context in
            context.rect(0, 0, 68, 68, rx: 16, Palette.pictoTile)
            switch kind {
            case .spread:
                context.stroke(svg: "M34 34L15 18M34 34L54 20M34 34L48 54", Palette.teal, width: 2, dash: [3, 3])
                context.circle(34, 34, 9, Palette.teal)
                context.circle(15, 18, 5.5, Palette.tealLight)
                context.circle(54, 20, 5.5, Palette.tealLight)
                context.circle(48, 54, 5.5, Palette.tealLight)
            case .local:
                context.ring(34, 34, 20, Palette.teal, width: 2, dash: [4, 4])
                context.circle(34, 34, 9, Palette.teal)
                context.circle(47, 27, 3.5, Palette.tealLight)
                context.circle(22, 43, 3.5, Palette.tealLight)
            case .unknown:
                context.rect(18, 12, 28, 38, rx: 4, Palette.Illustration.paper)
                context.stroke(svg: "M22 12H42A4 4 0 0 1 46 16V46A4 4 0 0 1 42 50H22A4 4 0 0 1 18 46V16A4 4 0 0 1 22 12Z",
                               Palette.Illustration.strokeOnLight, width: 2)
                context.stroke(svg: "M24 22H40M24 29H40M24 36H33", Palette.Illustration.docLine, width: 2.4)
                context.circle(46, 47, 11, Palette.sun)
                let mark = context.resolve(
                    Text(verbatim: "?")
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundStyle(Palette.Illustration.inkOnLight)
                )
                context.draw(mark, at: CGPoint(x: 46, y: 52.5), anchor: .bottom)
            case .yes:
                context.circle(34, 34, 12, Palette.teal)
                context.stroke(svg: "M28 34L32.5 38.5L41 29", Palette.onTeal, width: 2.6)
            case .no:
                context.ring(34, 34, 18, Palette.teal, width: 2, dash: [4, 4])
                context.stroke(svg: "M27 34H41", Palette.teal, width: 2.6)
            default:
                context.circle(34, 34, 14, Palette.tealLight)
                context.circle(34, 34, 7, Palette.teal)
            }
        }
        .accessibilityHidden(true)
    }
}
