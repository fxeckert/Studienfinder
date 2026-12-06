//  SectionStatusSymbol.swift
//  Studienfinder
//
//  D8 (Bauplan 3.3): neutrale Symbole der drei Abschnitte, viewBox 40 (angezeigt 36) mit Grundkreis card.
//  lens = „Möglicherweise passend“, minus = „Wahrscheinlich nicht passend“, map = „Anderer Krankheitsbereich“.
//  `small` (Status-Chip, 20 pt) ohne Grundkreis und ohne Zeilen. Keine Statusfarben; das Symbol ergänzt immer den
//  Text. P0c zeichnet nach 3.3, weil `StatusBadge` und `SectionHeader` es schon nutzen. Signatur eingefroren.
//  Strichstärken gegenüber 3.3 erhöht (K-ds-13: bei 20 und 36 pt wirkten die Linien besonders im Dunkelmodus zu
//  dünn): normal 2,2 statt 1,8, small 3,2 statt 2,6. Farben unverändert (stroke/strokeInk ≥ 6,8:1 auf card und tile).
//  Dekorativ, für VoiceOver ausgeblendet.

import SwiftUI

struct SectionStatusSymbol: View {
    enum Kind { case lens, minus, map }

    let section: ResultSection
    let small: Bool

    init(_ section: ResultSection, small: Bool = false) {
        self.section = section
        self.small = small
    }

    var body: some View {
        let kind = section.symbolKind
        let small = small
        ViewBoxCanvas(width: 40, height: 40) { context in
            let stroke = Palette.Illustration.stroke
            let ink = Palette.Illustration.strokeInk
            if small {
                switch kind {
                case .lens:
                    context.rect(8, 6, 18, 24, rx: 3, Palette.tile)
                    context.stroke(svg: "M11 6H23A3 3 0 0 1 26 9V27A3 3 0 0 1 23 30H11A3 3 0 0 1 8 27V9A3 3 0 0 1 11 6Z",
                                   stroke, width: 3.2)
                    context.circle(25, 24, 7, Palette.card)
                    context.ring(25, 24, 7, ink, width: 3.4)
                    context.stroke(svg: "M30 29L34 33", ink, width: 4)
                case .minus:
                    context.rect(8, 6, 18, 24, rx: 3, Palette.tile)
                    context.stroke(svg: "M11 6H23A3 3 0 0 1 26 9V27A3 3 0 0 1 23 30H11A3 3 0 0 1 8 27V9A3 3 0 0 1 11 6Z",
                                   stroke, width: 3.2)
                    context.circle(26, 26, 8, Palette.card)
                    context.ring(26, 26, 8, ink, width: 3.4)
                    context.stroke(svg: "M22 26H30", ink, width: 3.4)
                case .map:
                    context.fill(svg: "M6 11L15 8L25 11L34 8V29L25 32L15 29L6 32Z", Palette.tile)
                    context.stroke(svg: "M6 11L15 8L25 11L34 8V29L25 32L15 29L6 32Z", stroke, width: 3.2)
                    context.stroke(svg: "M15 8V29M25 11V32", stroke, width: 3.2)
                    context.circle(29.5, 19, 3.4, ink)
                }
            } else {
                context.circle(20, 20, 19.5, Palette.card)
                context.ring(20, 20, 19.5, Palette.border, width: 1)
                switch kind {
                case .lens, .minus:
                    context.rect(10, 8, 16, 21, rx: 3, Palette.tile)
                    context.stroke(svg: "M13 8H23A3 3 0 0 1 26 11V26A3 3 0 0 1 23 29H13A3 3 0 0 1 10 26V11A3 3 0 0 1 13 8Z",
                                   stroke, width: 2.2)
                    context.stroke(svg: "M14 14H22M14 18.5H19", stroke, width: 2.2)
                    if kind == .lens {
                        context.circle(25, 24, 6, Palette.card)
                        context.ring(25, 24, 6, ink, width: 2.6)
                        context.stroke(svg: "M29.5 28.5L32.5 31.5", ink, width: 3.2)
                    } else {
                        context.circle(26, 26, 7, Palette.card)
                        context.ring(26, 26, 7, ink, width: 2.6)
                        context.stroke(svg: "M22.5 26H29.5", ink, width: 2.6)
                    }
                case .map:
                    context.fill(svg: "M8 12L15 9.5L23 12L31 9.5V27L23 29.5L15 27L8 29.5Z", Palette.tile)
                    context.stroke(svg: "M8 12L15 9.5L23 12L31 9.5V27L23 29.5L15 27L8 29.5Z", stroke, width: 2.2)
                    context.stroke(svg: "M15 9.5V27M23 12V29.5", stroke, width: 2.2)
                    context.circle(27, 18, 2.8, ink)
                }
            }
        }
        .accessibilityHidden(true)
    }
}
