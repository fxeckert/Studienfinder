//  IllustrationDrawing.swift
//  Studienfinder
//
//  Zeichenhilfen für `GraphicsContext` in Viewbox-Koordinaten und `ViewBoxCanvas` (Bauplan 3.2).
//  `Canvas` löst `Color` gegen die Umgebung der View auf; die dynamischen `Palette`-Farben schalten dadurch mit
//  Hell/Dunkel um (geprüft in `PaletteContrastTests.colorsResolveAgainstEnvironment` und in der Galerie).

import SwiftUI

extension GraphicsContext {
    /// Fläche aus SVG-Pfaddaten.
    mutating func fill(svg: String, _ color: Color) {
        fill(Path(svg: svg), with: .color(color))
    }

    /// Linie aus SVG-Pfaddaten; Enden und Ecken standardmäßig rund.
    mutating func stroke(svg: String, _ color: Color, width: CGFloat, dash: [CGFloat] = [],
                         cap: CGLineCap = .round, join: CGLineJoin = .round) {
        stroke(Path(svg: svg), with: .color(color),
               style: StrokeStyle(lineWidth: width, lineCap: cap, lineJoin: join, dash: dash))
    }

    /// Gefüllter Kreis um (cx, cy) mit Radius r.
    mutating func circle(_ cx: CGFloat, _ cy: CGFloat, _ r: CGFloat, _ color: Color) {
        fill(Path(ellipseIn: CGRect(x: cx - r, y: cy - r, width: 2 * r, height: 2 * r)), with: .color(color))
    }

    /// Kreislinie um (cx, cy) mit Radius r (Linienmitte auf dem Radius, wie in SVG). Gestrichelt mit geraden
    /// Strichenden wie in den Mockups (`stroke-dasharray` ohne `linecap`), sonst wären die Lücken zu klein.
    mutating func ring(_ cx: CGFloat, _ cy: CGFloat, _ r: CGFloat, _ color: Color, width: CGFloat,
                       dash: [CGFloat] = []) {
        stroke(Path(ellipseIn: CGRect(x: cx - r, y: cy - r, width: 2 * r, height: 2 * r)), with: .color(color),
               style: StrokeStyle(lineWidth: width, lineCap: dash.isEmpty ? .round : .butt, dash: dash))
    }

    /// Gefülltes (Rund-)Rechteck wie SVG `rect x y width height rx`.
    mutating func rect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, rx: CGFloat = 0, _ color: Color) {
        fill(Self.rectPath(x, y, w, h, rx: rx), with: .color(color))
    }

    /// Umriss eines (Rund-)Rechtecks wie SVG `rect … stroke` (Linienmitte auf der Kante).
    mutating func strokeRect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, rx: CGFloat = 0, _ color: Color,
                             width: CGFloat, dash: [CGFloat] = []) {
        stroke(Self.rectPath(x, y, w, h, rx: rx), with: .color(color),
               style: StrokeStyle(lineWidth: width, lineCap: dash.isEmpty ? .round : .butt, lineJoin: .round,
                                  dash: dash))
    }

    /// Gruppe mit gemeinsamer Deckkraft wie SVG `<g opacity>`: Überlappungen innerhalb der Gruppe verdichten sich
    /// nicht (z. B. die Kreise einer Wolke).
    mutating func group(opacity: Double, _ content: (inout GraphicsContext) -> Void) {
        var layer = self
        layer.opacity = opacity
        layer.drawLayer { content(&$0) }
    }

    /// Deckkraft der Wolken in der Umgebung dieses Canvas: hell 1, dunkel 0,18 (`Palette.Illustration.cloudOpacity`).
    var cloudOpacity: Double {
        Palette.Illustration.cloudOpacity(environment.colorScheme)
    }

    private static func rectPath(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, rx: CGFloat) -> Path {
        let rect = CGRect(x: x, y: y, width: w, height: h)
        return rx > 0 ? Path(roundedRect: rect, cornerRadius: rx, style: .circular) : Path(rect)
    }
}

/// Canvas mit festem Seitenverhältnis: skaliert die Zeichnung (in Viewbox-Koordinaten) per aspect-fit in den
/// verfügbaren Platz, zentriert sie und schneidet optional auf ein Rundrechteck (Radius in Viewbox-Einheiten) zu.
/// Dekorativ: für VoiceOver ausgeblendet.
struct ViewBoxCanvas: View {
    let width: CGFloat
    let height: CGFloat
    let clipRadius: CGFloat?
    let draw: (inout GraphicsContext) -> Void

    init(width: CGFloat, height: CGFloat, clipRadius: CGFloat? = nil, draw: @escaping (inout GraphicsContext) -> Void) {
        self.width = width
        self.height = height
        self.clipRadius = clipRadius
        self.draw = draw
    }

    var body: some View {
        Canvas { context, size in
            guard width > 0, height > 0 else { return }
            let scale = min(size.width / width, size.height / height)
            context.translateBy(x: (size.width - width * scale) / 2, y: (size.height - height * scale) / 2)
            context.scaleBy(x: scale, y: scale)
            if let clipRadius {
                context.clip(to: Path(roundedRect: CGRect(x: 0, y: 0, width: width, height: height),
                                      cornerRadius: clipRadius, style: .circular))
            }
            draw(&context)
        }
        .aspectRatio(width / height, contentMode: .fit)
        .accessibilityHidden(true)
    }
}
