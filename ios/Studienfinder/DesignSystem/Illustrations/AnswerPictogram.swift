//  AnswerPictogram.swift
//  Studienfinder
//
//  D5 (Bauplan 3.3): Piktogramme der Antwortkarten, viewBox 68 auf Kachel pictoTile (rx 16). Stil: Hauptfläche
//  teal, zweite Fläche tealLight, Akzent sun, Strichstärke 2–2,4 mit runden Enden; kein Rot, keine realistische
//  Medizin. `spread`, `local` und `unknown` wörtlich aus Mockup S2, alle anderen nach der Tabelle in 3.3.
//  Linien auf Papier (paper) und auf sun in strokeOnLight bzw. inkOnLight (Regel 3.2); Linien direkt auf der Kachel
//  in `stroke`/`strokeInk`, die im Dunkelmodus hell werden.
//  Signatur und Fälle eingefroren. Dekorativ, für VoiceOver ausgeblendet.

import SwiftUI
import Catalog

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
        let kind = kind
        ViewBoxCanvas(width: 68, height: 68) { context in
            context.rect(0, 0, 68, 68, rx: 16, Palette.pictoTile)
            Self.draw(kind, in: &context)
        }
        .accessibilityHidden(true)
    }

    // MARK: - Zeichnung

    private typealias Ill = Palette.Illustration

    private static let shieldPath = "M34 14L50 20V34C50 44 42 51 34 54C26 51 18 44 18 34V20Z"
    /// Sneaker in Seitenansicht (Spitze rechts): Obermaterial teal mit Ferse, Knöchelausschnitt und Zunge.
    private static let sneakerUpper = "M12 45V31C12 28.6 13.9 27.1 16.2 27.6L20.6 28.6C22 28.9 23.3 28.3 24 27.1L25.6 24.4C26.5 22.9 28.7 22.8 29.7 24.3L35.2 32.4C36.6 34.4 38.8 35.6 41.2 35.9L49.6 37C54 37.6 57 40.6 57 44.2V45Z"
    /// Sohle tealLight, etwas länger als das Obermaterial, unten gerundet.
    private static let sneakerSole = "M10 45H59V47.5C59 49.4 57.4 51 55.5 51H13.5C11.6 51 10 49.4 10 47.5Z"

    private static func draw(_ kind: Kind, in context: inout GraphicsContext) {
        let teal = Palette.teal
        let tealLight = Palette.tealLight
        switch kind {
        case .spread:
            context.stroke(svg: "M34 34L15 18M34 34L54 20M34 34L48 54", teal, width: 2, dash: [3, 3], cap: .butt)
            context.circle(34, 34, 9, teal)
            context.circle(15, 18, 5.5, tealLight)
            context.circle(54, 20, 5.5, tealLight)
            context.circle(48, 54, 5.5, tealLight)
        case .local:
            context.ring(34, 34, 20, teal, width: 2, dash: [4, 4])
            context.circle(34, 34, 9, teal)
            context.circle(47, 27, 3.5, tealLight)
            context.circle(22, 43, 3.5, tealLight)
        case .unknown:
            document(in: &context)
            context.circle(46, 47, 11, Palette.sun)
            // „?“ zentriert bei x 46 mit der Grundlinie auf y 52,5 (wie SVG `text` mit `text-anchor="middle"`).
            let mark = context.resolve(
                Text(verbatim: "?")
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundStyle(Ill.inkOnLight)
            )
            let size = mark.measure(in: CGSize(width: 68, height: 68))
            let baseline = mark.firstBaseline(in: size)
            context.draw(mark, in: CGRect(x: 46 - size.width / 2, y: 52.5 - baseline,
                                          width: size.width, height: size.height))
        case .yes:
            context.circle(34, 34, 12, teal)
            context.stroke(svg: "M28 34L32.5 38.5L41 29", Palette.onTeal, width: 2.6)
        case .no:
            context.ring(34, 34, 18, teal, width: 2, dash: [4, 4])
            context.stroke(svg: "M27 34H41", teal, width: 2.6)
        case .calendar:
            calendarFrame(in: &context)
            context.circle(27, 38, 2.4, teal)
            context.circle(35, 38, 2.4, teal)
        case .personA:
            figure(teal, in: &context)
            context.ring(52, 22, 5, Ill.stroke, width: 2)
            context.stroke(svg: "M52 27V35M48 31H56", Ill.stroke, width: 2)
        case .personB:
            figure(teal, in: &context)
            context.ring(50, 26, 5, Ill.stroke, width: 2)
            context.stroke(svg: "M54 22L59 17M55 17H59V21", Ill.stroke, width: 2)
        case .personNeutral:
            figure(Ill.docLine, in: &context)
        case .circleEmpty:
            context.ring(34, 34, 18, teal, width: 2.4, dash: [4, 4])
        case .circleDot:
            context.ring(34, 34, 18, teal, width: 2.4)
            context.circle(34, 38, 7, tealLight)
        case .drop:
            context.fill(svg: "M34 14C34 14 20 31 20 40A14 14 0 0 0 48 40C48 31 34 14 34 14Z", tealLight)
        case .moon:
            context.fill(svg: "M40 14A20 20 0 1 0 54 46A15 15 0 1 1 40 14Z", Palette.sun)
        case .calendarCheck:
            calendarFrame(in: &context)
            context.stroke(svg: "M27 39L32 44L41 34", teal, width: 2.6)
        case .shield:
            context.fill(svg: shieldPath, Ill.paper)
            context.stroke(svg: shieldPath, Ill.strokeOnLight, width: 2)
        case .lungs:
            organ(.lunge, in: &context)
        case .breast:
            organ(.brust, in: &context)
        case .neuron:
            context.stroke(svg: "M34 27V16M40 31L50 24M40 38L50 46M28 38L18 46M28 31L18 24", teal, width: 2.2)
            context.circle(34, 34, 7, teal)
            for (x, y) in [(34.0, 16.0), (50, 24), (50, 46), (18, 46), (18, 24)] {
                context.circle(x, y, 3, tealLight)
            }
        case .search:
            context.stroke(svg: "M39 39L49 49", Ill.strokeInk, width: 3.2)
            context.circle(30, 30, 12, Ill.paper)
            context.ring(30, 30, 12, Ill.inkOnLight, width: 2.4)
        case .cellsA:
            for (x, y) in [(22.0, 24.0), (48, 30), (26, 40), (42, 44)] {
                context.circle(x, y, 6, tealLight)
            }
            context.circle(36, 22, 6, teal)
        case .cellsB:
            for row in 0..<3 {
                for column in 0..<3 {
                    context.circle(22 + CGFloat(column) * 12, 22 + CGFloat(row) * 12, 3.2, teal)
                }
            }
        case .cellsC:
            context.fill(svg: "M14 34C14 24 30 22 34 30C38 22 54 24 54 34C54 44 38 46 34 38C30 46 14 44 14 34Z", tealLight)
            context.circle(34, 34, 4, teal)
        case .stage:
            context.stroke(svg: "M14 52H24V44H34V36H44V28H54", teal, width: 2.6)
            context.circle(54, 28, 3.5, Palette.sun)
        case .brain:
            let head = "M24 52V44C18 40 16 32 20 25C24 17 36 13 44 19C50 23 52 31 48 37L51 43H45V52"
            context.fill(svg: head, Ill.paper)
            context.stroke(svg: head, Ill.strokeOnLight, width: 2)
            context.circle(38, 29, 4, teal)
        case .ruler:
            context.rect(12, 27, 44, 14, rx: 3, Ill.paper)
            context.strokeRect(12, 27, 44, 14, rx: 3, Ill.strokeOnLight, width: 2)
            context.stroke(svg: "M20 27V33M28 27V35M36 27V33M44 27V35", Ill.strokeOnLight, width: 1.8)
        case .dna:
            context.stroke(svg: "M27 22H41M27 46H41M30 34H38", Ill.docLine, width: 2)
            context.stroke(svg: "M22 14C46 26 22 42 46 54", teal, width: 2.4)
            context.stroke(svg: "M46 14C22 26 46 42 22 54", Ill.stroke, width: 2.4)
        case .testTube:
            context.rect(28, 12, 12, 42, rx: 6, Ill.paper)
            context.rect(30, 34, 8, 18, rx: 4, tealLight)
            context.strokeRect(28, 12, 12, 42, rx: 6, Ill.strokeOnLight, width: 2)
        case .listCheck:
            document(in: &context)
            context.circle(46, 47, 11, teal)
            context.stroke(svg: "M41 47L44.5 50.5L51 43.5", Palette.onTeal, width: 2.4)
        case .listOpen:
            document(in: &context)
            context.circle(46, 47, 11, Ill.paper)
            context.ring(46, 47, 11, Palette.ring, width: 2, dash: [3, 3])
            context.stroke(svg: "M46 42V52M41 47H51", Ill.strokeOnLight, width: 2.2)
        case .shoeRun:
            // Laufschuh leicht nach vorn gekippt, dahinter drei Tempostriche.
            context.stroke(svg: "M4 27H11M2 34H9M5 41H10", tealLight, width: 2.4)
            var tilted = context
            tilted.translateBy(x: 36, y: 38)
            tilted.rotate(by: .degrees(-10))
            tilted.translateBy(x: -34, y: -38)
            shoe(in: &tilted)
        case .shoeWalk:
            // Derselbe Schuh flach und ruhig, ohne Tempostriche.
            shoe(in: &context)
        case .house:
            let house = "M16 34L34 18L52 34V52H16Z"
            context.fill(svg: house, Ill.paper)
            context.stroke(svg: house, teal, width: 2.4)
            context.rect(30, 40, 8, 12, rx: 2, Palette.sun)
        case .armchair:
            context.stroke(svg: "M18 48V54M50 48V54", Ill.stroke, width: 2.4)
            context.rect(18, 18, 32, 22, rx: 6, tealLight)
            context.rect(14, 36, 40, 12, rx: 5, teal)
        case .bed:
            context.rect(10, 36, 48, 8, rx: 3, tealLight)
            context.rect(14, 28, 14, 8, rx: 3, Ill.paper)
            context.strokeRect(14, 28, 14, 8, rx: 3, Ill.strokeOnLight, width: 1.6)
            context.stroke(svg: "M10 30V52M58 40V52M10 44H58", Ill.stroke, width: 2.6)
        case .numberCard:
            context.rect(14, 18, 40, 32, rx: 6, Ill.paper)
            context.strokeRect(14, 18, 40, 32, rx: 6, Ill.strokeOnLight, width: 2)
            context.stroke(svg: "M22 28H46M22 35H40M22 42H34", Ill.docLine, width: 2.4)
        case .pill:
            var capsule = context
            capsule.translateBy(x: 34, y: 34)
            capsule.rotate(by: .degrees(-30))
            capsule.translateBy(x: -34, y: -34)
            capsule.fill(svg: "M34 27H23A7 7 0 0 0 23 41H34Z", teal)
            capsule.fill(svg: "M34 27H45A7 7 0 0 1 45 41H34Z", Ill.paper)
            capsule.stroke(svg: "M34 27H45A7 7 0 0 1 45 41H34Z", Ill.strokeOnLight, width: 2)
        case .shieldPlus:
            context.fill(svg: shieldPath, Ill.paper)
            context.stroke(svg: shieldPath, Ill.strokeOnLight, width: 2)
            context.stroke(svg: "M34 26V42M26 34H42", teal, width: 3)
        case .housePin:
            // Glyphe `home` aus D4 in open-Färbung, viewBox 56 → 68.
            var glyph = context
            glyph.scaleBy(x: 68.0 / 56.0, y: 68.0 / 56.0)
            StationIcon.drawGlyph(.home, state: .open, in: &glyph)
        case .map:
            // Faltkarte aus D8, viewBox 40 → 68 (Faktor 1,7); Strichstärke auf 2,2 ausgeglichen (Stilregel D5).
            var map = context
            map.scaleBy(x: 1.7, y: 1.7)
            let width: CGFloat = 2.2 / 1.7
            let fold = "M8 12L15 9.5L23 12L31 9.5V27L23 29.5L15 27L8 29.5Z"
            map.fill(svg: fold, Palette.tile)
            map.stroke(svg: fold, Ill.stroke, width: width)
            map.stroke(svg: "M15 9.5V27M23 12V29.5", Ill.stroke, width: width)
            map.circle(27, 18, 2.6, Ill.strokeInk)
        }
    }

    /// Dokument aus S2 (`unknown`): Blatt paper mit Umriss strokeOnLight, drei Zeilen docLine.
    private static func document(in context: inout GraphicsContext) {
        context.rect(18, 12, 28, 38, rx: 4, Ill.paper)
        context.strokeRect(18, 12, 28, 38, rx: 4, Ill.strokeOnLight, width: 2)
        context.stroke(svg: "M24 22H40M24 29H40M24 36H33", Ill.docLine, width: 2.4)
    }

    /// Kalender: Rahmen paper mit Umriss teal, Kopfzeile und Ringe.
    private static func calendarFrame(in context: inout GraphicsContext) {
        context.rect(18, 20, 32, 28, rx: 5, Ill.paper)
        context.strokeRect(18, 20, 32, 28, rx: 5, Palette.teal, width: 2.2)
        context.stroke(svg: "M18 29H50M26 15V23M42 15V23", Palette.teal, width: 2.2)
    }

    /// Figur für personA/B/neutral: Kopf und Körper in einer Farbe.
    private static func figure(_ color: Color, in context: inout GraphicsContext) {
        context.circle(30, 24, 8, color)
        context.fill(svg: "M16 52C18 38 42 38 44 52Z", color)
    }

    /// Sneaker (shoeRun/shoeWalk): Sohle tealLight, Obermaterial teal, Schnürung in onTeal, Fersenlasche.
    /// Neu gezeichnet (Korrektur K-ds-11): Die Form aus 3.3 las sich als Bügeleisen bzw. Stiefel.
    private static func shoe(in context: inout GraphicsContext) {
        context.fill(svg: sneakerSole, Palette.tealLight)
        context.fill(svg: sneakerUpper, Palette.teal)
        // Schnürung quer über den Rist und eine Naht über der Sohle.
        context.stroke(svg: "M27.2 28.4L30 26.6M29.6 32.2L32.4 30.4", Palette.onTeal, width: 2)
        context.stroke(svg: "M15 41.5H53", Palette.onTeal, width: 1.6)
    }

    /// Organ-Glyphe aus D6 (viewBox 52) auf 68: Faktor 1,3, zentriert.
    private static func organ(_ topic: TrialTopic, in context: inout GraphicsContext) {
        var glyph = context
        glyph.translateBy(x: 34 - 26 * 1.3, y: 34 - 26 * 1.3)
        glyph.scaleBy(x: 1.3, y: 1.3)
        OrganPictogram.drawGlyph(topic, in: &glyph)
    }
}
