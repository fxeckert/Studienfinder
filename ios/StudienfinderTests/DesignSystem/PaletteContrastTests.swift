//  PaletteContrastTests.swift
//  StudienfinderTests
//
//  WCAG-2.x-Kontraste der Farb-Tokens (Bauplan 2.1, 12.1): alle Text-Paare ≥ 4,5:1, alle Nicht-Text-Paare ≥ 3:1,
//  jeweils hell und dunkel. Die Werte stammen aus den Tokens selbst (aufgelöst gegen eine Trait-Collection), nicht
//  aus einer Kopie der Hex-Werte. Dazu: „Kontrast erhöhen“ und die Auflösung gegen die SwiftUI-Umgebung (Canvas).

import SwiftUI
import Testing
import UIKit
@testable import Studienfinder

@MainActor
@Suite("Palette: Kontraste hell und dunkel")
struct PaletteContrastTests {
    enum Mode: String, CaseIterable, CustomTestStringConvertible {
        case light, dark
        var testDescription: String { rawValue }
        var style: UIUserInterfaceStyle { self == .dark ? .dark : .light }
    }

    struct Pair: CustomTestStringConvertible, Sendable {
        let name: String
        let foreground: Color
        let background: Color
        let modes: [Mode]
        var testDescription: String { name }

        init(_ name: String, _ foreground: Color, on background: Color, modes: [Mode] = Mode.allCases) {
            self.name = name
            self.foreground = foreground
            self.background = background
            self.modes = modes
        }
    }

    // MARK: Text (≥ 4,5:1), Tabelle „Kontraste Text“ in 2.1

    nonisolated static let textPairs: [Pair] = [
        Pair("ink auf page", Palette.ink, on: Palette.page),
        Pair("ink auf card", Palette.ink, on: Palette.card),
        Pair("ink auf sand", Palette.ink, on: Palette.sand),
        Pair("ink auf tile", Palette.ink, on: Palette.tile),
        Pair("ink auf pictoTile", Palette.ink, on: Palette.pictoTile),
        Pair("ink auf sky", Palette.ink, on: Palette.sky),
        Pair("ink auf sun (nur hell; dunkel steht auf sun onSun)", Palette.ink, on: Palette.sun, modes: [.light]),
        Pair("inkSecondary auf page", Palette.inkSecondary, on: Palette.page),
        Pair("inkSecondary auf card", Palette.inkSecondary, on: Palette.card),
        Pair("inkSecondary auf sand", Palette.inkSecondary, on: Palette.sand),
        Pair("inkSecondary auf tile", Palette.inkSecondary, on: Palette.tile),
        Pair("inkSecondary auf sky", Palette.inkSecondary, on: Palette.sky),
        Pair("accent auf page", Palette.accent, on: Palette.page),
        Pair("accent auf card", Palette.accent, on: Palette.card),
        Pair("accent auf tile", Palette.accent, on: Palette.tile),
        Pair("accent auf pictoTile", Palette.accent, on: Palette.pictoTile),
        Pair("onAccent auf accent", Palette.onAccent, on: Palette.accent),
        Pair("onAccent auf accentPressed", Palette.onAccent, on: Palette.accentPressed),
        Pair("doneText auf page", Palette.doneText, on: Palette.page),
        Pair("doneText auf card", Palette.doneText, on: Palette.card),
        Pair("disabledLabel auf disabledFill", Palette.disabledLabel, on: Palette.disabledFill),
        Pair("onSun auf sun", Palette.onSun, on: Palette.sun),
        Pair("warning auf page", Palette.warning, on: Palette.page),
        Pair("warning auf card", Palette.warning, on: Palette.card),
        Pair("warning auf sand", Palette.warning, on: Palette.sand),
        Pair("inkOnLight auf sun", Palette.Illustration.inkOnLight, on: Palette.sun),
        Pair("inkOnLight auf paper", Palette.Illustration.inkOnLight, on: Palette.Illustration.paper),
        Pair("inkOnLight auf cloud", Palette.Illustration.inkOnLight, on: Palette.Illustration.cloud),
        // sunHalo ist nur hell eine helle Fläche (dunkel #4A4122). Keine Szene zeichnet Linien auf sunHalo
        // (D1: nur die Sonnenscheibe); deshalb gilt die Regel „Linien auf hellen Flächen“ dort nur hell.
        Pair("inkOnLight auf sunHalo (hell)", Palette.Illustration.inkOnLight, on: Palette.sunHalo, modes: [.light]),
    ]

    // MARK: Nicht-Text (≥ 3:1)

    nonisolated static let nonTextPairs: [Pair] = [
        Pair("teal auf page", Palette.teal, on: Palette.page),
        Pair("teal auf card", Palette.teal, on: Palette.card),
        Pair("ring auf page", Palette.ring, on: Palette.page),
        Pair("ring auf card", Palette.ring, on: Palette.card),
        Pair("onTeal auf teal", Palette.onTeal, on: Palette.teal),
        Pair("strokeOnLight auf sun", Palette.Illustration.strokeOnLight, on: Palette.sun),
        Pair("strokeOnLight auf paper", Palette.Illustration.strokeOnLight, on: Palette.Illustration.paper),
        Pair("strokeOnLight auf cloud", Palette.Illustration.strokeOnLight, on: Palette.Illustration.cloud),
        Pair("strokeOnLight auf sunHalo (hell)", Palette.Illustration.strokeOnLight, on: Palette.sunHalo, modes: [.light]),
        Pair("stroke auf sky", Palette.Illustration.stroke, on: Palette.sky),
        Pair("stroke auf card", Palette.Illustration.stroke, on: Palette.card),
        Pair("stroke auf tile", Palette.Illustration.stroke, on: Palette.tile),
        Pair("stroke auf pictoTile", Palette.Illustration.stroke, on: Palette.pictoTile),
        Pair("strokeInk auf sky", Palette.Illustration.strokeInk, on: Palette.sky),
        Pair("strokeInk auf card", Palette.Illustration.strokeInk, on: Palette.card),
        Pair("strokeInk auf tile", Palette.Illustration.strokeInk, on: Palette.tile),
        Pair("inkSecondary-Symbol auf tile", Palette.inkSecondary, on: Palette.tile),
        Pair("warning-Symbol auf sand", Palette.warning, on: Palette.sand),
        Pair("accent-Symbol auf pictoTile", Palette.accent, on: Palette.pictoTile),
        // Korrekturrunde Design-System (K-ds-13, K-ds-14)
        Pair("pathOpen auf page (dunkel)", Palette.pathOpen, on: Palette.page, modes: [.dark]),
        Pair("pathOpen auf card (dunkel)", Palette.pathOpen, on: Palette.card, modes: [.dark]),
        Pair("Pin-Umriss strokeInk auf card (D4 open)", Palette.Illustration.strokeInk, on: Palette.card),
        Pair("Zeichen ink auf card (D9)", Palette.ink, on: Palette.card),
        Pair("warning-Symbol auf tile (Katalog-Banner)", Palette.warning, on: Palette.tile),
        Pair("accent-Symbol auf tile (Katalog-Banner)", Palette.accent, on: Palette.tile),
        Pair("onTeal-Markierung auf teal (D6 brust)", Palette.onTeal, on: Palette.teal),
    ]

    @Test("Text-Paare ≥ 4,5:1", arguments: textPairs)
    func textContrast(pair: Pair) {
        for mode in pair.modes {
            let ratio = Self.contrast(pair.foreground, pair.background, mode: mode)
            #expect(ratio >= 4.5, "\(pair.name) (\(mode.rawValue)): \(ratio)")
        }
    }

    @Test("Nicht-Text-Paare ≥ 3:1", arguments: nonTextPairs)
    func nonTextContrast(pair: Pair) {
        for mode in pair.modes {
            let ratio = Self.contrast(pair.foreground, pair.background, mode: mode)
            #expect(ratio >= 3, "\(pair.name) (\(mode.rawValue)): \(ratio)")
        }
    }

    @Test("Werte aus 2.1 werden getroffen (Stichproben)")
    func knownRatios() {
        #expect(abs(Self.contrast(Palette.ink, Palette.page, mode: .light) - 13.98) < 0.05)
        #expect(abs(Self.contrast(Palette.onAccent, Palette.accent, mode: .light) - 7.27) < 0.05)
        #expect(abs(Self.contrast(Palette.onAccent, Palette.accent, mode: .dark) - 8.89) < 0.05)
        #expect(abs(Self.contrast(Palette.teal, Palette.page, mode: .light) - 3.92) < 0.05)
    }

    @Test("Hex-Werte hell und dunkel wie in 2.1")
    func hexValues() {
        #expect(Self.hex(Palette.ink, mode: .light) == 0x102A3A)
        #expect(Self.hex(Palette.ink, mode: .dark) == 0xEAF2F5)
        #expect(Self.hex(Palette.accent, mode: .light) == 0x0A5C86)
        #expect(Self.hex(Palette.accent, mode: .dark) == 0x7CC4F0)
        #expect(Self.hex(Palette.Illustration.inkOnLight, mode: .dark) == 0x102A3A)
        #expect(Self.hex(Palette.Illustration.strokeOnLight, mode: .dark) == 0x0A5C86)
        #expect(Self.hex(Theme.Colors.possible, mode: .light) == Self.hex(Palette.ink, mode: .light))
        #expect(Self.hex(Theme.Colors.unlikely, mode: .dark) == Self.hex(Palette.ink, mode: .dark))
        #expect(Self.hex(Theme.Colors.groupedBackground, mode: .light) == 0xF4F9FA)
    }

    @Test("Kontrast erhöhen: border → strokeInk, inkSecondary → ink", arguments: Mode.allCases)
    func increasedContrast(mode: Mode) {
        #expect(Self.hex(Palette.border, mode: mode, increased: true)
            == Self.hex(Palette.Illustration.strokeInk, mode: mode))
        #expect(Self.hex(Palette.inkSecondary, mode: mode, increased: true) == Self.hex(Palette.ink, mode: mode))
        #expect(Self.hex(Palette.border, mode: mode) != Self.hex(Palette.Illustration.strokeInk, mode: mode))
    }

    @Test("Farben lösen gegen die SwiftUI-Umgebung auf (Canvas, Hell/Dunkel)")
    func colorsResolveAgainstEnvironment() {
        var light = EnvironmentValues()
        light.colorScheme = .light
        var dark = EnvironmentValues()
        dark.colorScheme = .dark
        let inkLight = Palette.ink.resolve(in: light)
        let inkDark = Palette.ink.resolve(in: dark)
        #expect(abs(Double(inkLight.red) - Double(0x10) / 255) < 0.01)
        #expect(abs(Double(inkDark.red) - Double(0xEA) / 255) < 0.01)
        let cardDark = Palette.card.resolve(in: dark)
        #expect(abs(Double(cardDark.green) - Double(0x28) / 255) < 0.01)
    }

    // MARK: WCAG 2.x

    static func components(_ color: Color, mode: Mode, increased: Bool = false) -> (r: Double, g: Double, b: Double) {
        let traits = UITraitCollection { traits in
            traits.userInterfaceStyle = mode.style
            traits.accessibilityContrast = increased ? .high : .normal
        }
        let resolved = UIColor(color).resolvedColor(with: traits)
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        resolved.getRed(&r, green: &g, blue: &b, alpha: &a)
        return (Double(r), Double(g), Double(b))
    }

    static func hex(_ color: Color, mode: Mode, increased: Bool = false) -> UInt32 {
        let c = components(color, mode: mode, increased: increased)
        func byte(_ v: Double) -> UInt32 { UInt32((min(max(v, 0), 1) * 255).rounded()) }
        return byte(c.r) << 16 | byte(c.g) << 8 | byte(c.b)
    }

    static func luminance(_ color: Color, mode: Mode) -> Double {
        let c = components(color, mode: mode)
        func linear(_ v: Double) -> Double { v <= 0.03928 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4) }
        return 0.2126 * linear(c.r) + 0.7152 * linear(c.g) + 0.0722 * linear(c.b)
    }

    static func contrast(_ foreground: Color, _ background: Color, mode: Mode) -> Double {
        let a = luminance(foreground, mode: mode), b = luminance(background, mode: mode)
        return (max(a, b) + 0.05) / (min(a, b) + 0.05)
    }
}
