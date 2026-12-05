//  SVGPath.swift
//  Studienfinder
//
//  SVG-Pfaddaten → SwiftUI `Path` (Bauplan 3.2). Damit werden die Pfade der Mockups wörtlich übernommen.
//  Befehle M L H V C S Q T A Z, jeweils groß (absolut) und klein (relativ); Wiederholung ohne Befehlsbuchstaben wie in
//  SVG (nach M/m folgen L/l). Trenner sind Kommas und Leerzeichen; Zahlen auch als „-1.5e-3“, „.5“ oder „1.5.5“.
//  Bögen (A) werden nach SVG 1.1 Anhang F.6.5 in die Mittelpunktform umgerechnet und in Bézier-Segmente bis 90°
//  zerlegt. Ungültige Eingabe ergibt einen leeren Pfad (in DEBUG zusätzlich `assertionFailure`).

import SwiftUI

extension Path {
    /// Pfad aus SVG-Pfaddaten (`d`-Attribut). Ungültige Eingabe → leerer Pfad, in DEBUG mit `assertionFailure`.
    init(svg: String) {
        self = SVGPath.path(svg)
    }
}

enum SVGPath {
    /// Wie `Path(svg:)`. `reportsInvalid: false` unterdrückt die DEBUG-Assertion (für Tests der Fehlerfälle).
    static func path(_ svg: String, reportsInvalid: Bool = true) -> Path {
        if let path = parse(svg) {
            return path
        }
        #if DEBUG
        if reportsInvalid {
            assertionFailure("Ungültige SVG-Pfaddaten: \(svg)")
        }
        #endif
        return Path()
    }

    /// Parst SVG-Pfaddaten; nil bei ungültiger Eingabe.
    static func parse(_ svg: String) -> Path? {
        var scanner = Scanner(Array(svg.utf8))
        var builder = Builder()
        var command: UInt8?

        while true {
            scanner.skipSeparators()
            guard let byte = scanner.peek else { break }
            if Scanner.isCommand(byte) {
                command = byte
                scanner.advance()
                if byte == UInt8(ascii: "Z") || byte == UInt8(ascii: "z") {
                    builder.close()
                    continue
                }
            } else if command == nil || !Scanner.startsNumber(byte) {
                return nil
            } else if command == UInt8(ascii: "Z") || command == UInt8(ascii: "z") {
                // Zahlen nach Z ohne neuen Befehl sind ungültig.
                return nil
            }
            guard let current = command else { return nil }
            guard builder.apply(current, scanner: &scanner) else { return nil }
            // Nach dem ersten Paar eines M/m gelten weitere Paare als L/l.
            if current == UInt8(ascii: "M") { command = UInt8(ascii: "L") }
            if current == UInt8(ascii: "m") { command = UInt8(ascii: "l") }
        }
        // Leere Pfaddaten sind gültig und ergeben einen leeren Pfad.
        return builder.path
    }

    // MARK: Zerlegung in Zahlen

    fileprivate struct Scanner {
        let bytes: [UInt8]
        var index = 0

        init(_ bytes: [UInt8]) {
            self.bytes = bytes
        }

        var peek: UInt8? { index < bytes.count ? bytes[index] : nil }

        mutating func advance() { index += 1 }

        static func isCommand(_ byte: UInt8) -> Bool {
            "MLHVCSQTAZmlhvcsqtaz".utf8.contains(byte)
        }

        static func startsNumber(_ byte: UInt8) -> Bool {
            (byte >= UInt8(ascii: "0") && byte <= UInt8(ascii: "9"))
                || byte == UInt8(ascii: "-") || byte == UInt8(ascii: "+") || byte == UInt8(ascii: ".")
        }

        mutating func skipSeparators() {
            while let byte = peek, byte == 0x20 || byte == 0x09 || byte == 0x0A || byte == 0x0D || byte == 0x0C
                || byte == UInt8(ascii: ",") {
                advance()
            }
        }

        /// Liest eine Zahl nach SVG-Grammatik (Vorzeichen, Ziffern, Punkt, Exponent).
        mutating func number() -> CGFloat? {
            skipSeparators()
            let start = index
            if let byte = peek, byte == UInt8(ascii: "-") || byte == UInt8(ascii: "+") { advance() }
            var digits = 0
            while let byte = peek, byte >= UInt8(ascii: "0") && byte <= UInt8(ascii: "9") { advance(); digits += 1 }
            if peek == UInt8(ascii: ".") {
                advance()
                while let byte = peek, byte >= UInt8(ascii: "0") && byte <= UInt8(ascii: "9") { advance(); digits += 1 }
            }
            guard digits > 0 else {
                index = start
                return nil
            }
            if let byte = peek, byte == UInt8(ascii: "e") || byte == UInt8(ascii: "E") {
                let exponentStart = index
                advance()
                if let sign = peek, sign == UInt8(ascii: "-") || sign == UInt8(ascii: "+") { advance() }
                var exponentDigits = 0
                while let byte = peek, byte >= UInt8(ascii: "0") && byte <= UInt8(ascii: "9") {
                    advance()
                    exponentDigits += 1
                }
                if exponentDigits == 0 { index = exponentStart }
            }
            guard let text = String(bytes: bytes[start..<index], encoding: .ascii), let value = Double(text) else {
                return nil
            }
            return CGFloat(value)
        }

        /// Bogen-Flag: genau eine Ziffer 0 oder 1 (darf ohne Trenner an der nächsten Zahl hängen).
        mutating func flag() -> Bool? {
            skipSeparators()
            guard let byte = peek else { return nil }
            if byte == UInt8(ascii: "0") { advance(); return false }
            if byte == UInt8(ascii: "1") { advance(); return true }
            return nil
        }

        mutating func numbers(_ count: Int) -> [CGFloat]? {
            var values: [CGFloat] = []
            values.reserveCapacity(count)
            for _ in 0..<count {
                guard let value = number() else { return nil }
                values.append(value)
            }
            return values
        }
    }

    // MARK: Aufbau des Pfads

    fileprivate struct Builder {
        var path = Path()
        var current = CGPoint.zero
        var subpathStart = CGPoint.zero
        /// Zweiter Kontrollpunkt des letzten C/S (für S) bzw. Kontrollpunkt des letzten Q/T (für T).
        var lastCubicControl: CGPoint?
        var lastQuadControl: CGPoint?
        var hasCurrentPoint = false

        mutating func close() {
            guard hasCurrentPoint else { return }
            path.closeSubpath()
            current = subpathStart
            lastCubicControl = nil
            lastQuadControl = nil
        }

        mutating func apply(_ command: UInt8, scanner: inout Scanner) -> Bool {
            let relative = command >= UInt8(ascii: "a")
            let upper = relative ? command - 32 : command
            let origin = relative ? current : .zero
            func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: origin.x + x, y: origin.y + y) }

            switch upper {
            case UInt8(ascii: "M"):
                guard let v = scanner.numbers(2) else { return false }
                // Ein relatives m am Anfang gilt wie ein absolutes (Ursprung 0,0).
                let p = point(v[0], v[1])
                path.move(to: p)
                current = p
                subpathStart = p
                hasCurrentPoint = true
                lastCubicControl = nil
                lastQuadControl = nil
            case UInt8(ascii: "L"):
                guard hasCurrentPoint, let v = scanner.numbers(2) else { return false }
                let p = point(v[0], v[1])
                path.addLine(to: p)
                current = p
                lastCubicControl = nil
                lastQuadControl = nil
            case UInt8(ascii: "H"):
                guard hasCurrentPoint, let x = scanner.number() else { return false }
                let p = CGPoint(x: relative ? current.x + x : x, y: current.y)
                path.addLine(to: p)
                current = p
                lastCubicControl = nil
                lastQuadControl = nil
            case UInt8(ascii: "V"):
                guard hasCurrentPoint, let y = scanner.number() else { return false }
                let p = CGPoint(x: current.x, y: relative ? current.y + y : y)
                path.addLine(to: p)
                current = p
                lastCubicControl = nil
                lastQuadControl = nil
            case UInt8(ascii: "C"):
                guard hasCurrentPoint, let v = scanner.numbers(6) else { return false }
                let c1 = point(v[0], v[1]), c2 = point(v[2], v[3]), p = point(v[4], v[5])
                path.addCurve(to: p, control1: c1, control2: c2)
                current = p
                lastCubicControl = c2
                lastQuadControl = nil
            case UInt8(ascii: "S"):
                guard hasCurrentPoint, let v = scanner.numbers(4) else { return false }
                let c1 = lastCubicControl.map { CGPoint(x: 2 * current.x - $0.x, y: 2 * current.y - $0.y) } ?? current
                let c2 = point(v[0], v[1]), p = point(v[2], v[3])
                path.addCurve(to: p, control1: c1, control2: c2)
                current = p
                lastCubicControl = c2
                lastQuadControl = nil
            case UInt8(ascii: "Q"):
                guard hasCurrentPoint, let v = scanner.numbers(4) else { return false }
                let c = point(v[0], v[1]), p = point(v[2], v[3])
                path.addQuadCurve(to: p, control: c)
                current = p
                lastQuadControl = c
                lastCubicControl = nil
            case UInt8(ascii: "T"):
                guard hasCurrentPoint, let v = scanner.numbers(2) else { return false }
                let c = lastQuadControl.map { CGPoint(x: 2 * current.x - $0.x, y: 2 * current.y - $0.y) } ?? current
                let p = point(v[0], v[1])
                path.addQuadCurve(to: p, control: c)
                current = p
                lastQuadControl = c
                lastCubicControl = nil
            case UInt8(ascii: "A"):
                guard hasCurrentPoint,
                      let r = scanner.numbers(3),
                      let largeArc = scanner.flag(),
                      let sweep = scanner.flag(),
                      let end = scanner.numbers(2)
                else { return false }
                let p = point(end[0], end[1])
                SVGPath.addArc(to: &path, from: current, to: p, rx: r[0], ry: r[1], rotation: r[2],
                               largeArc: largeArc, sweep: sweep)
                current = p
                lastCubicControl = nil
                lastQuadControl = nil
            default:
                return false
            }
            return true
        }
    }

    // MARK: Bögen (SVG 1.1, Anhang F.6.5 und F.6.6)

    /// Hängt einen elliptischen Bogen als kubische Bézier-Segmente (je höchstens 90°) an.
    static func addArc(to path: inout Path, from start: CGPoint, to end: CGPoint, rx: CGFloat, ry: CGFloat,
                       rotation: CGFloat, largeArc: Bool, sweep: Bool) {
        // F.6.2: gleiche Endpunkte → kein Bogen; Radius 0 → Gerade.
        guard start != end else { return }
        var rx = abs(rx), ry = abs(ry)
        guard rx > 0, ry > 0 else {
            path.addLine(to: end)
            return
        }
        let phi = rotation * .pi / 180
        let cosPhi = cos(phi), sinPhi = sin(phi)

        // F.6.5.1: (x1', y1')
        let dx = (start.x - end.x) / 2, dy = (start.y - end.y) / 2
        let x1p = cosPhi * dx + sinPhi * dy
        let y1p = -sinPhi * dx + cosPhi * dy

        // F.6.6: zu kleine Radien vergrößern.
        let lambda = (x1p * x1p) / (rx * rx) + (y1p * y1p) / (ry * ry)
        if lambda > 1 {
            let scale = sqrt(lambda)
            rx *= scale
            ry *= scale
        }

        // F.6.5.2: (cx', cy')
        let rx2 = rx * rx, ry2 = ry * ry
        let numerator = rx2 * ry2 - rx2 * y1p * y1p - ry2 * x1p * x1p
        let denominator = rx2 * y1p * y1p + ry2 * x1p * x1p
        var coefficient = denominator == 0 ? 0 : sqrt(max(0, numerator / denominator))
        if largeArc == sweep { coefficient = -coefficient }
        let cxp = coefficient * (rx * y1p / ry)
        let cyp = coefficient * -(ry * x1p / rx)

        // F.6.5.3: (cx, cy)
        let cx = cosPhi * cxp - sinPhi * cyp + (start.x + end.x) / 2
        let cy = sinPhi * cxp + cosPhi * cyp + (start.y + end.y) / 2

        // F.6.5.5/6: Startwinkel und Winkelweite.
        func angle(_ ux: CGFloat, _ uy: CGFloat, _ vx: CGFloat, _ vy: CGFloat) -> CGFloat {
            let dot = ux * vx + uy * vy
            let length = sqrt(ux * ux + uy * uy) * sqrt(vx * vx + vy * vy)
            var value = acos(max(-1, min(1, dot / length)))
            if ux * vy - uy * vx < 0 { value = -value }
            return value
        }
        let theta1 = angle(1, 0, (x1p - cxp) / rx, (y1p - cyp) / ry)
        var delta = angle((x1p - cxp) / rx, (y1p - cyp) / ry, (-x1p - cxp) / rx, (-y1p - cyp) / ry)
        if !sweep && delta > 0 { delta -= 2 * .pi }
        if sweep && delta < 0 { delta += 2 * .pi }

        // Zerlegung in Segmente ≤ 90°, je eine kubische Näherung mit k = 4/3 · tan(Δ/4).
        let segments = max(1, Int(ceil(abs(delta) / (.pi / 2) - 1e-9)))
        let step = delta / CGFloat(segments)
        let k = 4.0 / 3.0 * tan(step / 4)

        func pointOnEllipse(_ theta: CGFloat) -> CGPoint {
            let x = rx * cos(theta), y = ry * sin(theta)
            return CGPoint(x: cosPhi * x - sinPhi * y + cx, y: sinPhi * x + cosPhi * y + cy)
        }
        func derivative(_ theta: CGFloat) -> CGPoint {
            let x = -rx * sin(theta), y = ry * cos(theta)
            return CGPoint(x: cosPhi * x - sinPhi * y, y: sinPhi * x + cosPhi * y)
        }

        var theta = theta1
        for index in 0..<segments {
            let next = theta + step
            let p1 = pointOnEllipse(theta)
            let p2 = index == segments - 1 ? end : pointOnEllipse(next)
            let d1 = derivative(theta), d2 = derivative(next)
            let control1 = CGPoint(x: p1.x + k * d1.x, y: p1.y + k * d1.y)
            let control2 = CGPoint(x: p2.x - k * d2.x, y: p2.y - k * d2.y)
            path.addCurve(to: p2, control1: control1, control2: control2)
            theta = next
        }
    }
}
