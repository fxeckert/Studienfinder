//  RowSymbol.swift
//  Studienfinder
//
//  D10 (Bauplan 3.3): Symbole der Listenzeilen, viewBox 40 mit Grundkreis wie D8. question (Sprechblase mit „?“),
//  clipboard (Klemmbrett), info/sites/more als SF Symbol auf dem Grundkreis. `station(_:)`: die Glyphe einer Station
//  von „Mein Weg“ (D4, Färbung open) auf dem Grundkreis – für „Alle Angaben“ und „Wohnort angeben“, damit dieselben
//  Bereiche dieselben Symbole tragen wie auf „Mein Weg“ (Korrektur gestaltung-alle-angaben).
//  P0c zeichnet nach 3.3. Signatur eingefroren. Dekorativ, für VoiceOver ausgeblendet.

import SwiftUI

struct RowSymbol: View {
    enum Kind: Hashable { case question, clipboard, info, sites, more, station(StationIcon.Glyph) }

    let kind: Kind

    init(_ kind: Kind) {
        self.kind = kind
    }

    var body: some View {
        ZStack {
            ViewBoxCanvas(width: 40, height: 40) { [kind] context in
                let stroke = Palette.Illustration.stroke
                let ink = Palette.Illustration.strokeInk
                context.circle(20, 20, 19.5, Palette.card)
                context.ring(20, 20, 19.5, Palette.border, width: 1)
                switch kind {
                case .question:
                    let bubble = "M15 10H25A7 7 0 0 1 32 17V20A7 7 0 0 1 25 27H15A7 7 0 0 1 8 20V17A7 7 0 0 1 15 10Z"
                    context.fill(svg: bubble, Palette.tile)
                    context.stroke(svg: bubble, stroke, width: 1.8)
                    context.fill(svg: "M14 26L12 32L20 27Z", Palette.tile)
                    context.stroke(svg: "M14 26L12 32L20 27", stroke, width: 1.8)
                    context.stroke(svg: "M17.6 16.2C17.6 14.8 18.7 14 20 14C21.3 14 22.4 14.8 22.4 16C22.4 17.6 20 17.8 20 19.6",
                                   ink, width: 2)
                    context.circle(20, 22.6, 1.2, ink)
                case .clipboard:
                    let board = "M14 9H26A3 3 0 0 1 29 12V29A3 3 0 0 1 26 32H14A3 3 0 0 1 11 29V12A3 3 0 0 1 14 9Z"
                    context.fill(svg: board, Palette.tile)
                    context.stroke(svg: board, stroke, width: 1.8)
                    context.rect(15.5, 6.5, 9, 5, rx: 2, Palette.card)
                    context.stroke(svg: "M17.5 6.5H22.5A2 2 0 0 1 24.5 8.5V9.5A2 2 0 0 1 22.5 11.5H17.5A2 2 0 0 1 15.5 9.5V8.5A2 2 0 0 1 17.5 6.5Z",
                                   ink, width: 1.8)
                    context.stroke(svg: "M15 17H25M15 21.5H25M15 26H21", stroke, width: 1.8)
                case .station(let glyph):
                    // viewBox 56 → 40, wie das Stationssymbol ohne dessen Grundkreis und gestrichelten Ring.
                    var station = context
                    station.scaleBy(x: 40.0 / 56.0, y: 40.0 / 56.0)
                    StationIcon.drawGlyph(glyph, state: .open, in: &station)
                case .info, .sites, .more:
                    break
                }
            }
            if let systemImage {
                GeometryReader { proxy in
                    Image(systemName: systemImage)
                        .font(.system(size: min(proxy.size.width, proxy.size.height) * 0.42, weight: .semibold))
                        .foregroundStyle(Palette.Illustration.stroke)
                        .frame(width: proxy.size.width, height: proxy.size.height)
                }
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }

    private var systemImage: String? {
        switch kind {
        case .info: "info"
        case .sites: "building.2"
        case .more: "ellipsis"
        case .question, .clipboard, .station: nil
        }
    }
}
