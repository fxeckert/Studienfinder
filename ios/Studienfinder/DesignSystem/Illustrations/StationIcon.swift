//  StationIcon.swift
//  Studienfinder
//
//  D4 (Bauplan 3.3): Stationssymbole auf „Mein Weg“ (viewBox 56) in den Zuständen done (teal, Glyphe onTeal),
//  current (sun, Glyphe inkOnLight/paper) und open (paper mit gestricheltem Ring, Glyphe teal).
//  In derselben Datei: `StationStatusIcon` (14×14, Haken bzw. gestrichelter Kreis), `PathColumnSegment`
//  (Pfadstück je Zeile der 88-pt-Pfadspalte) und `PathStation.glyph`.
//  PLATZHALTER (P0c) für die Glyphen von `StationIcon`: Basis je Zustand und ein einfaches Zeichen; die Glyphen
//  nach 3.3 folgen in P0d. `StationStatusIcon` und `PathColumnSegment` sind nach 3.3 gezeichnet.
//  Signaturen eingefroren. Dekorativ, für VoiceOver ausgeblendet.

import SwiftUI

struct StationIcon: View {
    enum Glyph { case person, clipboard, findings, therapies, home, goal }
    enum State { case done, current, open }

    let glyph: Glyph
    let state: State

    init(_ glyph: Glyph, state: State) {
        self.glyph = glyph
        self.state = state
    }

    var body: some View {
        ViewBoxCanvas(width: 56, height: 56) { context in
            let ink: Color
            switch state {
            case .done:
                context.circle(28, 28, 28, Palette.teal)
                ink = Palette.onTeal
            case .current:
                context.circle(28, 28, 28, Palette.sun)
                ink = Palette.Illustration.inkOnLight
            case .open:
                context.circle(28, 28, 26.5, Palette.Illustration.paper)
                context.ring(28, 28, 26.5, Palette.ring, width: 2, dash: [4, 4])
                ink = Palette.teal
            }
            switch glyph {
            case .person:
                context.circle(28, 22, 7, ink)
                context.fill(svg: "M15 41C17 31 39 31 41 41Z", ink)
            case .clipboard:
                context.rect(17, 15, 22, 28, rx: 3, ink)
            case .findings:
                context.ring(26, 26, 8, ink, width: 2.4)
                context.stroke(svg: "M32 32L40 40", ink, width: 3)
            case .therapies:
                context.stroke(svg: "M16 24H40M16 17H40V39H16Z", ink, width: 2.2)
            case .home:
                context.stroke(svg: "M15 29L26 20L37 29V40H15Z", ink, width: 2.2)
            case .goal:
                context.rect(12, 18, 20, 13, rx: 6, ink)
                context.rect(26, 26, 20, 14, rx: 6.5, ink)
            }
        }
        .accessibilityHidden(true)
    }
}

/// Kleiner Status (14×14): Haken in doneText (erledigt) bzw. gestrichelter Kreis in inkSecondary (offen).
struct StationStatusIcon: View {
    enum State { case done, open }

    let state: State

    init(_ state: State) {
        self.state = state
    }

    var body: some View {
        ViewBoxCanvas(width: 14, height: 14) { context in
            switch state {
            case .done:
                context.stroke(svg: "M2.5 7.5L5.5 10.5L11.5 3.5", Palette.doneText, width: 2.2)
            case .open:
                context.ring(7, 7, 5.2, Palette.inkSecondary, width: 1.8, dash: [2.4, 2])
            }
        }
        .accessibilityHidden(true)
    }
}

/// Pfadstück einer Zeile der Pfadspalte (88 breit, eine Zeile 84 hoch): erledigt teal 4 pt, offen pathOpen 3 pt
/// gestrichelt `[2,7]`. Erste Zeile beginnt, letzte endet in der Zeilenmitte (beim Stationssymbol). Wird je Zeile
/// gezeichnet, weil Zeilen mit großer Schrift verschieden hoch werden; die Form streckt sich auf die Zeilenhöhe.
struct PathColumnSegment: View {
    let position: StationRow.Position
    let isDone: Bool

    init(position: StationRow.Position, isDone: Bool) {
        self.position = position
        self.isDone = isDone
    }

    var body: some View {
        PathColumnSegmentShape()
            .trim(from: position == .first ? 0.5 : 0, to: position == .last ? 0.5 : 1)
            .stroke(isDone ? Palette.teal : Palette.pathOpen,
                    style: StrokeStyle(lineWidth: isDone ? 4 : 3, lineCap: .round, dash: isDone ? [] : [2, 7]))
            .frame(width: 88)
            .accessibilityHidden(true)
    }
}

/// `M44 0C22 28 66 56 44 84`, waagerecht mittig in 88, senkrecht auf die volle Höhe gestreckt.
private struct PathColumnSegmentShape: Shape {
    func path(in rect: CGRect) -> Path {
        let sy = rect.height / 84
        let x = rect.midX
        var path = Path()
        path.move(to: CGPoint(x: x, y: rect.minY))
        path.addCurve(to: CGPoint(x: x, y: rect.minY + 84 * sy),
                      control1: CGPoint(x: x - 22, y: rect.minY + 28 * sy),
                      control2: CGPoint(x: x + 22, y: rect.minY + 56 * sy))
        return path
    }
}

/// Stationssymbol je Station des Wegs (Bauplan 4.7). Gehört zu `PathStation` (App/SharedTypes.swift) und steht
/// hier, weil der Symboltyp hier liegt.
extension PathStation {
    var glyph: StationIcon.Glyph {
        switch self {
        case .aboutYou: .person
        case .disease: .clipboard
        case .findings: .findings
        case .therapies: .therapies
        case .home: .home
        }
    }
}
