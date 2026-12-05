//  ViewBoxShape.swift
//  Studienfinder
//
//  Einzelne SVG-Glyphe als `Shape` (Bauplan 3.2), skaliert per aspect-fit in das Rechteck und darin zentriert.
//  Für Glyphen, die mit `.fill`/`.stroke` gebraucht werden.

import SwiftUI

struct ViewBoxShape: Shape {
    let viewBox: CGRect
    let svg: String

    func path(in rect: CGRect) -> Path {
        Path(svg: svg).applying(Self.transform(viewBox: viewBox, into: rect))
    }

    /// Aspect-fit-Abbildung der Viewbox auf `rect`, zentriert.
    static func transform(viewBox: CGRect, into rect: CGRect) -> CGAffineTransform {
        guard viewBox.width > 0, viewBox.height > 0 else { return .identity }
        let scale = min(rect.width / viewBox.width, rect.height / viewBox.height)
        let x = rect.minX + (rect.width - viewBox.width * scale) / 2 - viewBox.minX * scale
        let y = rect.minY + (rect.height - viewBox.height * scale) / 2 - viewBox.minY * scale
        return CGAffineTransform(translationX: x, y: y).scaledBy(x: scale, y: scale)
    }
}
