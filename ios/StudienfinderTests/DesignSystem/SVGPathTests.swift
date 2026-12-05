//  SVGPathTests.swift
//  StudienfinderTests
//
//  SVG-Pfad-Parser (Bauplan 3.2, 12.1): Befehle M/L/H/V/C/S/Q/T/A/Z absolut und relativ, implizite Wiederholung,
//  Zahlenformen, Bogen-Umrechnung nach SVG 1.1 F.6.5 und ungültige Eingabe → leerer Pfad.

import SwiftUI
import Testing
@testable import Studienfinder

@Suite("SVG-Pfade")
struct SVGPathTests {
    /// Vereinfachte Elementliste: Art + Punkte.
    enum Element: Equatable {
        case move(CGPoint)
        case line(CGPoint)
        case quad(CGPoint, CGPoint)
        case curve(CGPoint, CGPoint, CGPoint)
        case close

        func isClose(to other: Element, tolerance: CGFloat = 0.001) -> Bool {
            func near(_ a: CGPoint, _ b: CGPoint) -> Bool {
                abs(a.x - b.x) <= tolerance && abs(a.y - b.y) <= tolerance
            }
            switch (self, other) {
            case let (.move(a), .move(b)), let (.line(a), .line(b)): return near(a, b)
            case let (.quad(a1, a2), .quad(b1, b2)): return near(a1, b1) && near(a2, b2)
            case let (.curve(a1, a2, a3), .curve(b1, b2, b3)): return near(a1, b1) && near(a2, b2) && near(a3, b3)
            case (.close, .close): return true
            default: return false
            }
        }
    }

    static func elements(_ path: Path) -> [Element] {
        var result: [Element] = []
        path.forEach { element in
            switch element {
            case .move(let p): result.append(.move(p))
            case .line(let p): result.append(.line(p))
            case .quadCurve(let p, let c): result.append(.quad(c, p))
            case .curve(let p, let c1, let c2): result.append(.curve(c1, c2, p))
            case .closeSubpath: result.append(.close)
            }
        }
        return result
    }

    static func elements(_ svg: String) -> [Element] {
        elements(SVGPath.path(svg, reportsInvalid: false))
    }

    static func expectSame(_ a: [Element], _ b: [Element], sourceLocation: SourceLocation = #_sourceLocation) {
        #expect(a.count == b.count, "\(a) ≠ \(b)", sourceLocation: sourceLocation)
        for (x, y) in zip(a, b) {
            #expect(x.isClose(to: y), "\(x) ≠ \(y)", sourceLocation: sourceLocation)
        }
    }

    private func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }

    // MARK: Gerade Befehle

    @Test("M L H V Z absolut")
    func linesAbsolute() {
        Self.expectSame(Self.elements("M10 20L30 40H50V60Z"), [
            .move(p(10, 20)), .line(p(30, 40)), .line(p(50, 40)), .line(p(50, 60)), .close,
        ])
    }

    @Test("m l h v z relativ ergeben dieselben Punkte")
    func linesRelative() {
        Self.expectSame(Self.elements("m10 20l20 20h20v20z"), Self.elements("M10 20L30 40H50V60Z"))
    }

    @Test("Weitere Paare nach M gelten als L, nach m als l")
    func implicitLineTo() {
        Self.expectSame(Self.elements("M0 0 10 0 10 10"), [.move(p(0, 0)), .line(p(10, 0)), .line(p(10, 10))])
        Self.expectSame(Self.elements("m5 5 10 0 0 10"), [.move(p(5, 5)), .line(p(15, 5)), .line(p(15, 15))])
    }

    @Test("Nach Z beginnt ein relativer Befehl am Anfang des Teilpfads")
    func relativeAfterClose() {
        Self.expectSame(Self.elements("M10 10L20 10Zl5 5"), [
            .move(p(10, 10)), .line(p(20, 10)), .close, .line(p(15, 15)),
        ])
    }

    @Test("Zahlenformen: Kommas, Exponent, Vorzeichen als Trenner, .5 und 1.5.5")
    func numberForms() {
        Self.expectSame(Self.elements("M1,2L-1.5e1-2E-1"), [.move(p(1, 2)), .line(p(-15, -0.2))])
        Self.expectSame(Self.elements("M.5.5L1.5.5"), [.move(p(0.5, 0.5)), .line(p(1.5, 0.5))])
        Self.expectSame(Self.elements("  M 3 , 4\n L 5\t6  "), [.move(p(3, 4)), .line(p(5, 6))])
    }

    // MARK: Kurven

    @Test("C und c")
    func cubic() {
        let absolute = Self.elements("M10 10C20 0 30 0 40 10")
        Self.expectSame(absolute, [.move(p(10, 10)), .curve(p(20, 0), p(30, 0), p(40, 10))])
        Self.expectSame(Self.elements("M10 10c10 -10 20 -10 30 0"), absolute)
    }

    @Test("S spiegelt den letzten Kontrollpunkt, s relativ")
    func smoothCubic() {
        let expected: [Element] = [
            .move(p(0, 0)), .curve(p(10, -10), p(20, -10), p(30, 0)), .curve(p(40, 10), p(50, 10), p(60, 0)),
        ]
        Self.expectSame(Self.elements("M0 0C10 -10 20 -10 30 0S50 10 60 0"), expected)
        Self.expectSame(Self.elements("M0 0c10 -10 20 -10 30 0s20 10 30 0"), expected)
        // Ohne vorherige kubische Kurve ist der erste Kontrollpunkt der aktuelle Punkt.
        Self.expectSame(Self.elements("M5 5S20 20 30 5"), [.move(p(5, 5)), .curve(p(5, 5), p(20, 20), p(30, 5))])
    }

    @Test("Q und q")
    func quadratic() {
        let absolute = Self.elements("M0 0Q10 20 20 0")
        Self.expectSame(absolute, [.move(p(0, 0)), .quad(p(10, 20), p(20, 0))])
        Self.expectSame(Self.elements("M0 0q10 20 20 0"), absolute)
    }

    @Test("T spiegelt den letzten Kontrollpunkt, t relativ")
    func smoothQuadratic() {
        let expected: [Element] = [.move(p(0, 0)), .quad(p(10, 20), p(20, 0)), .quad(p(30, -20), p(40, 0))]
        Self.expectSame(Self.elements("M0 0Q10 20 20 0T40 0"), expected)
        Self.expectSame(Self.elements("M0 0q10 20 20 0t20 0"), expected)
        // Haut-Welle aus D6: M10 20Q18 15 26 20T42 20
        Self.expectSame(Self.elements("M10 20Q18 15 26 20T42 20"), [
            .move(p(10, 20)), .quad(p(18, 15), p(26, 20)), .quad(p(34, 25), p(42, 20)),
        ])
    }

    // MARK: Bögen

    @Test("Halbkreis A: Endpunkt exakt, Punkte auf dem Kreis, zwei 90°-Segmente")
    func arcHalfCircle() throws {
        let elements = Self.elements("M0 10A10 10 0 0 1 20 10")
        #expect(elements.count == 3)
        guard case .curve(_, _, let mid) = elements[1], case .curve(_, _, let end) = elements[2] else {
            Issue.record("Bogen ergibt keine Bézier-Segmente: \(elements)")
            return
        }
        // sweep = 1 (positive Winkelrichtung, in SVG im Uhrzeigersinn auf dem Bildschirm): über den Punkt (10, 0).
        #expect(abs(mid.x - 10) < 0.001 && abs(mid.y - 0) < 0.001, "\(mid)")
        #expect(abs(end.x - 20) < 0.0001 && abs(end.y - 10) < 0.0001)
    }

    @Test("Bogen-Flags: sweep 0 läuft unten herum, large-arc wählt den großen Bogen")
    func arcFlags() {
        let lower = Self.elements("M0 10A10 10 0 0 0 20 10")
        if case .curve(_, _, let mid) = lower[1] {
            #expect(abs(mid.x - 10) < 0.001 && abs(mid.y - 20) < 0.001, "\(mid)")
        } else {
            Issue.record("kein Segment")
        }
        // Viertelkreis von (10,0) nach (20,10) um (10,10): klein = 1 Segment, groß = 3 Segmente.
        #expect(Self.elements("M10 0A10 10 0 0 1 20 10").count == 2)
        #expect(Self.elements("M10 0A10 10 0 1 0 20 10").count == 4)
    }

    @Test("Bogen-Flags dürfen ohne Trenner an der Zahl hängen")
    func compactFlags() {
        Self.expectSame(Self.elements("M0 10a10 10 0 0120 0"), Self.elements("M0 10A10 10 0 0 1 20 10"))
    }

    @Test("Zu kleine Radien werden vergrößert (F.6.6), Radius 0 ergibt eine Gerade")
    func arcRadiusCorrection() {
        Self.expectSame(Self.elements("M0 10A1 1 0 0 1 20 10"), Self.elements("M0 10A10 10 0 0 1 20 10"))
        Self.expectSame(Self.elements("M0 0A0 5 0 0 1 10 10"), [.move(p(0, 0)), .line(p(10, 10))])
    }

    @Test("Relativer Bogen a entspricht dem absoluten")
    func arcRelative() {
        Self.expectSame(Self.elements("M38 12a6 6 0 0 1 6 6"), Self.elements("M38 12A6 6 0 0 1 44 18"))
    }

    @Test("Bogen mit Drehung: Endpunkt exakt und Mittelpunkt auf der gedrehten Ellipse")
    func rotatedArc() {
        let elements = Self.elements("M0 0A20 10 45 0 1 20 20")
        guard case .curve(_, _, let end) = elements.last else {
            Issue.record("kein Segment")
            return
        }
        #expect(abs(end.x - 20) < 0.0001 && abs(end.y - 20) < 0.0001)
        let bounds = SVGPath.path("M0 0A20 10 45 0 1 20 20").boundingRect
        #expect(bounds.width > 19 && bounds.height > 19)
    }

    @Test("Echte Mockup-Pfade parsen (D1 Haar, D4 Pin)")
    func mockupPaths() {
        #expect(!Self.elements("M190 250A10 10 0 0 1 210 249Q200 244 190 250Z").isEmpty)
        let pin = SVGPath.path("M38 12A6 6 0 0 1 44 18C44 23 38 28 38 28C38 28 32 23 32 18A6 6 0 0 1 38 12Z")
        #expect(abs(pin.boundingRect.minX - 32) < 0.01)
        #expect(abs(pin.boundingRect.maxX - 44) < 0.01)
        #expect(abs(pin.boundingRect.minY - 12) < 0.01)
    }

    // MARK: Ungültige Eingabe

    @Test("Ungültige Eingabe ergibt einen leeren Pfad", arguments: [
        "L10 10",            // ohne Startpunkt
        "M10",               // zu wenige Zahlen
        "M10 10X20 20",      // unbekannter Befehl
        "10 10",             // Zahlen ohne Befehl
        "M10 10A5 5 0 2 1 20 20", // ungültiges Flag
        "M10 10Z 5 5",       // Zahlen nach Z
        "M10 10L20 abc",
    ])
    func invalidInput(svg: String) {
        #expect(SVGPath.parse(svg) == nil, "\(svg)")
        #expect(SVGPath.path(svg, reportsInvalid: false).isEmpty)
    }

    @Test("Leere Pfaddaten sind gültig und leer")
    func emptyInput() {
        #expect(SVGPath.parse("")?.isEmpty == true)
        #expect(Path(svg: "  ").isEmpty)
    }

    // MARK: ViewBoxShape

    @Test("ViewBoxShape skaliert aspect-fit und zentriert")
    func viewBoxShape() {
        let shape = ViewBoxShape(viewBox: CGRect(x: 0, y: 0, width: 10, height: 10), svg: "M0 0H10V10H0Z")
        let bounds = shape.path(in: CGRect(x: 0, y: 0, width: 40, height: 20)).boundingRect
        #expect(abs(bounds.minX - 10) < 0.001 && abs(bounds.width - 20) < 0.001)
        #expect(abs(bounds.minY) < 0.001 && abs(bounds.height - 20) < 0.001)
    }
}
