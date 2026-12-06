//  StationIcon.swift
//  Studienfinder
//
//  D4 (Bauplan 3.3): Stationssymbole auf „Mein Weg“ (viewBox 56) in den Zuständen done (teal, Glyphe onTeal),
//  current (sun, Glyphe inkOnLight/paper) und open (heller Kreis mit gestricheltem Ring `ring`, Glyphe teal).
//  Glyphen wörtlich aus Mockup S3 (person/clipboard done, findings current, therapies/home open), goal neu aus den
//  Sprechblasen von D1. Die anderen Zustände entstehen durch Umfärben (`GlyphStyle`):
//  • done: Flächen onTeal, Zeilen auf Blättern in der Basisfarbe teal (ausgespart), Lupe als Ring.
//  • current: Blätter paper mit Umriss inkOnLight, Linien inkOnLight; sun-Akzente mit Umriss (sonst sun auf sun).
//  • open: Umrisszeichnung in teal auf `card`. Der Plan nennt paper; im Dunkelmodus stünde teal auf paper nur bei
//    rund 2:1, und der offene Kreis wäre heller als die erledigten. `card` ist hell weiß wie im Mockup und dunkel
//    #152833 (teal 6,1:1) – wie die offenen Knoten in `QuestionProgressBar` und D16.
//  Dunkelmodus (Korrektur K-ds-13): Im Zustand open liegen die sun-Akzente (Pin, Ziel-Blase, Klammer) auf card; ihr
//  Umriss ist dort `strokeInk` (hell #102A3A wie bisher, dunkel #EAF2F5), denn inkOnLight verschwände auf der dunklen
//  card (1,02:1). Auf sun und teal bleibt der Umriss inkOnLight.
//  In derselben Datei: `StationStatusIcon` (14×14, Haken bzw. gestrichelter Kreis), `PathColumnSegment`
//  (Pfadstück je Zeile der 88-pt-Pfadspalte) und `PathStation.glyph`.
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
        let glyph = glyph
        let state = state
        ViewBoxCanvas(width: 56, height: 56) { context in
            let style = GlyphStyle(state)
            switch state {
            case .done, .current:
                context.circle(28, 28, 28, style.base)
            case .open:
                context.circle(28, 28, 26.5, style.base)
                context.ring(28, 28, 26.5, Palette.ring, width: 2, dash: [4, 4])
            }
            Self.drawGlyph(glyph, state: state, in: &context)
        }
        .accessibilityHidden(true)
    }

    /// Nur die Glyphe (ohne Basiskreis) in viewBox 56; `AnswerPictogram.housePin` nutzt `home` in open-Färbung.
    static func drawGlyph(_ glyph: Glyph, state: State, in context: inout GraphicsContext) {
        draw(glyph, style: GlyphStyle(state), in: &context)
    }

    private static func draw(_ glyph: Glyph, style: GlyphStyle, in context: inout GraphicsContext) {
        let ink = Palette.Illustration.inkOnLight
        switch glyph {
        case .person:
            context.circle(28, 22, 7, style.solid)
            context.fill(svg: "M15 41C17 31 39 31 41 41Z", style.solid)
        case .clipboard:
            context.rect(17, 15, 22, 28, rx: 3, style.sheet)
            if let outline = style.sheetOutline {
                context.strokeRect(17, 15, 22, 28, rx: 3, outline, width: style.outlineWidth)
            }
            context.rect(23, 12, 10, 6, rx: 2, Palette.sun)
            if let accentOutline = style.accentOutline {
                context.strokeRect(23, 12, 10, 6, rx: 2, accentOutline, width: 1.6)
            }
            context.stroke(svg: "M21 25H35M21 31H35M21 37H29", style.inner, width: 2.2)
        case .findings:
            context.rect(16, 13, 20, 27, rx: 3, style.sheet)
            if let outline = style.sheetOutline {
                context.strokeRect(16, 13, 20, 27, rx: 3, outline, width: style.outlineWidth)
            }
            context.stroke(svg: "M20 21H32M20 27H28", style.inner, width: 2)
            context.circle(34, 35, 7, style.lensFill)
            context.ring(34, 35, 7, style.solid, width: 2.4)
            context.stroke(svg: "M39 40L43 44", style.solid, width: 3)
        case .therapies:
            context.strokeRect(16, 17, 24, 22, rx: 4, style.solid, width: 2.2)
            context.stroke(svg: "M16 24H40M22 14V20M34 14V20", style.solid, width: 2.2)
            context.circle(23, 31, 2, style.solid)
            context.circle(30, 31, 2, style.solid)
        case .home:
            context.stroke(svg: "M15 29L26 20L37 29V40H15Z", style.solid, width: 2.2)
            let pin = "M38 12A6 6 0 0 1 44 18C44 23 38 28 38 28C38 28 32 23 32 18A6 6 0 0 1 38 12Z"
            context.fill(svg: pin, Palette.sun)
            context.stroke(svg: pin, style.pinOutline, width: 1.6)
            context.circle(38, 18, 2, ink)
        case .goal:
            // Zwei Sprechblasen aus D1, auf 56 skaliert (Rechtecke aus 3.3, Spitzen mit Faktor ≈ 0,55 aus D1).
            // Die Sonnen-Blase liegt hinten, die Blase mit den Punkten vorn; die Zeilen beginnen rechts der
            // Überdeckung.
            context.rect(26, 12, 20, 14, rx: 6.5, Palette.sun)
            context.fill(svg: "M38.6 24.1L40.7 28.3L35.5 24.1Z", Palette.sun)
            if let accentOutline = style.accentOutline {
                context.strokeRect(26, 12, 20, 14, rx: 6.5, accentOutline, width: 1.4)
            }
            context.stroke(svg: "M34 16.5H42M34 20.5H39", ink, width: 1.6)
            // Blase mit Punkten: Umriss zuerst, dann die Spitze darüber (deckt den Umriss an ihrer Basis ab) und deren
            // Seiten im Umriss – sonst verschwände die Spitze im Zustand open (card auf card).
            context.rect(12, 18, 20, 13, rx: 6, style.sheet)
            if let outline = style.sheetOutline {
                context.strokeRect(12, 18, 20, 13, rx: 6, outline, width: 1.4)
            }
            context.fill(svg: "M17.9 30.4L16.7 35.1L22.6 30.4Z", style.sheet)
            if let outline = style.sheetOutline {
                context.stroke(svg: "M17.9 30.4L16.7 35.1L22.6 30.4", outline, width: 1.4)
            }
            context.circle(17.3, 24.5, 1.5, Palette.teal)
            context.circle(22, 24.5, 1.5, Palette.teal)
            context.circle(26.7, 24.5, 1.5, Palette.teal)
        }
    }
}

/// Farben einer Glyphe je Zustand (siehe Dateikopf).
private struct GlyphStyle {
    let base: Color
    /// Volle Flächen und freie Linien (Kopf, Körper, Kalender, Haus, Lupenring und -griff).
    let solid: Color
    /// Blätter (Klemmbrett, Dokument, Sprechblase mit Punkten).
    let sheet: Color
    let sheetOutline: Color?
    let outlineWidth: CGFloat
    /// Zeilen auf einem Blatt.
    let inner: Color
    let lensFill: Color
    /// Umriss für sun-Flächen, wo sie sonst auf hellem Grund verschwinden.
    let accentOutline: Color?
    /// Umriss des Pins (home): auf sun und teal inkOnLight, auf card `strokeInk`.
    let pinOutline: Color

    init(_ state: StationIcon.State) {
        let ink = Palette.Illustration.inkOnLight
        switch state {
        case .done:
            base = Palette.teal
            solid = Palette.onTeal
            sheet = Palette.onTeal
            sheetOutline = nil
            outlineWidth = 0
            inner = Palette.teal
            lensFill = Palette.teal
            accentOutline = nil
            pinOutline = ink
        case .current:
            base = Palette.sun
            solid = ink
            sheet = Palette.Illustration.paper
            sheetOutline = ink
            outlineWidth = 2
            inner = ink
            lensFill = Palette.Illustration.paper
            accentOutline = ink
            pinOutline = ink
        case .open:
            base = Palette.card
            solid = Palette.teal
            sheet = Palette.card
            sheetOutline = Palette.teal
            outlineWidth = 2.2
            inner = Palette.teal
            lensFill = Palette.card
            accentOutline = Palette.Illustration.strokeInk
            pinOutline = Palette.Illustration.strokeInk
        }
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
/// Dunkel ist pathOpen #86A9B5 (6,97:1 auf page, 6,04:1 auf card), damit die kurzen Striche sichtbar bleiben.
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
