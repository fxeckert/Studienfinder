//  PlacePin.swift
//  Studienfinder
//
//  Ortsmarke in Textgröße (Bauplan 2.4, Korrektur gestaltung-ortssymbol): die Tropfenform des Pins aus dem
//  Piktogramm `housePin` (D4 `home`, viewBox 12×16), gefüllt in accent mit ausgestanztem Punkt – erkennbar als Ort, auch
//  wo `mappin` nur wie ein Strich wirkt. Nicht `location.fill`, das GPS suggeriert.
//  • `place`: gefüllte Marke (PlaceLine, Zentrenliste mit Entfernungen).
//  • `noPlace`: Umriss der Marke mit Schrägstrich (statt `mappin.slash`), wenn kein Wohnort angegeben ist.
//  Wächst mit Dynamic Type (`@ScaledMetric`, relativ zu `.subheadline` wie `Typo.meta`/`Typo.secondary`). Neben Text
//  in einem `HStack(alignment: .firstTextBaseline)` steht die Spitze knapp unter der Grundlinie, der Kopf auf Höhe der
//  Großbuchstaben. Dekorativ, für VoiceOver ausgeblendet; die Information trägt der Text daneben.

import SwiftUI

struct PlacePin: View {
    enum Kind { case place, noPlace }

    let kind: Kind

    /// Höhe bei Standardgröße: etwas über der Versalhöhe von `.subheadline` (Mockup B-4/B-5).
    @ScaledMetric(relativeTo: .subheadline) private var height: CGFloat = 14

    init(_ kind: Kind = .place) {
        self.kind = kind
    }

    /// Tropfen aus D4 `home` (dort bei 32…44 × 12…28), auf den Ursprung verschoben.
    static let dropPath = "M6 0A6 6 0 0 1 12 6C12 11 6 16 6 16C6 16 0 11 0 6A6 6 0 0 1 6 0Z"

    var body: some View {
        let kind = kind
        ViewBoxCanvas(width: 12, height: 16) { context in
            switch kind {
            case .place:
                var drop = Path(svg: Self.dropPath)
                drop.addEllipse(in: CGRect(x: 4, y: 4, width: 4, height: 4))
                context.fill(drop, with: .color(Palette.accent), style: FillStyle(eoFill: true))
            case .noPlace:
                // Umriss etwas nach innen, damit die Linie nicht am Rand der Viewbox abgeschnitten wird.
                var outline = context
                outline.translateBy(x: 0.9, y: 0.9)
                outline.scaleBy(x: 10.2 / 12, y: 14.2 / 16)
                outline.stroke(svg: Self.dropPath, Palette.accent, width: 1.6 * 12 / 10.2)
                context.stroke(svg: "M1.2 1.6L10.8 14.4", Palette.accent, width: 1.6)
            }
        }
        .frame(width: height * 12 / 16, height: height)
        // Spitze knapp unter der Grundlinie: Der Kopf der Marke sitzt dann auf Höhe der Großbuchstaben.
        .alignmentGuide(.firstTextBaseline) { dimensions in dimensions.height * 0.88 }
        .accessibilityHidden(true)
    }
}
