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

    /// Kreislinie um (cx, cy) mit Radius r (Linienmitte auf dem Radius, wie in SVG).
    mutating func ring(_ cx: CGFloat, _ cy: CGFloat, _ r: CGFloat, _ color: Color, width: CGFloat,
                       dash: [CGFloat] = []) {
        stroke(Path(ellipseIn: CGRect(x: cx - r, y: cy - r, width: 2 * r, height: 2 * r)), with: .color(color),
               style: StrokeStyle(lineWidth: width, lineCap: .round, dash: dash))
    }

    /// Gefülltes (Rund-)Rechteck wie SVG `rect x y width height rx`.
    mutating func rect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, rx: CGFloat = 0, _ color: Color) {
        let rect = CGRect(x: x, y: y, width: w, height: h)
        let path = rx > 0 ? Path(roundedRect: rect, cornerRadius: rx, style: .circular) : Path(rect)
        fill(path, with: .color(color))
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
