//  Palette.swift
//  Studienfinder
//
//  Farb-Tokens der Richtung „Weg“ (Bauplan docs/ui-weg-bauplan.md, Abschnitt 2.1). Jedes Token schaltet selbst
//  zwischen Hell und Dunkel um. Kontraste nach WCAG 2.x prüft `PaletteContrastTests`.
//
//  Farbregeln:
//  • Textfarben sind nur ink, inkSecondary, accent, doneText, onAccent, onSun, onTeal und disabledLabel.
//    teal, tealLight, ring, track, pathOpen und border sind nie Textfarbe.
//  • Status ist neutral: Abschnittsköpfe, Status-Chip und Kacheln nutzen ink, inkSecondary und accent. Es gibt keine
//    Grün/Orange/Rot-Paare für Studien (Leitplanken).
//  • `warning` nur für Systemwarnungen (Datenstand, Gerätecode), nie für einen Studienstatus.
//  • „Kontrast erhöhen“ (`colorSchemeContrast == .increased`) ist hier zentral abgebildet: `border` wird zu
//    `Illustration.strokeInk`, `inkSecondary` zu `ink` (Bauplan 11.1). Die Farben lesen dafür die Kontrast-Eigenschaft
//    der Umgebung selbst, Komponenten brauchen keine eigene Fallunterscheidung.

import SwiftUI
import UIKit

enum Palette {
    static let ink            = Color(light: 0x102A3A, dark: 0xEAF2F5)
    static let inkSecondary   = Color(light: 0x3F5767, dark: 0xA8BEC8, increasedContrastLight: 0x102A3A, increasedContrastDark: 0xEAF2F5)
    static let accent         = Color(light: 0x0A5C86, dark: 0x7CC4F0)
    static let accentPressed  = Color(light: 0x084A6C, dark: 0xA3D6F5)
    static let onAccent       = Color(light: 0xFFFFFF, dark: 0x0B1F26)
    static let teal           = Color(light: 0x1F8A87, dark: 0x3FB5AF)
    static let onTeal         = Color(light: 0xFFFFFF, dark: 0x0D1B24)
    static let tealLight      = Color(light: 0x4FB3A6, dark: 0x6FCDC2)
    static let doneText       = Color(light: 0x0B5F63, dark: 0x72D8CB)
    static let sun            = Color(light: 0xFFC94A, dark: 0xFFC94A)
    static let onSun          = Color(light: 0x102A3A, dark: 0x102A3A)
    static let sunHalo        = Color(light: 0xFFE6A0, dark: 0x4A4122)
    static let sand           = Color(light: 0xFFF4D6, dark: 0x3A3015)
    static let page           = Color(light: 0xF4F9FA, dark: 0x0D1B24)
    static let pageGradientTop = Color(light: 0xE6F4F7, dark: 0x10242F)
    static let card           = Color(light: 0xFFFFFF, dark: 0x152833)
    static let tile           = Color(light: 0xE3F0F7, dark: 0x1B3442)
    static let pictoTile      = Color(light: 0xE6F4F7, dark: 0x1B3442)
    static let sky            = Color(light: 0xD9EFF6, dark: 0x16303D)
    static let border         = Color(light: 0xD5E6EB, dark: 0x2C4654, increasedContrastLight: 0x102A3A, increasedContrastDark: 0xEAF2F5)
    static let ring           = Color(light: 0x5E8794, dark: 0x86A9B5)
    static let track          = Color(light: 0xB9D3DB, dark: 0x35505E)
    /// Offene Wegstücke (gestrichelt). Hell bewusst zart (1,96:1, Zustand steht zusätzlich als Text); dunkel heller als
    /// im Plan (#5F7F8C), weil die kurzen Striche auf page/card sonst kaum zu sehen waren (K-ds-13): 6,97:1 / 6,04:1.
    static let pathOpen       = Color(light: 0x9DB8C2, dark: 0x86A9B5)
    static let disabledFill   = Color(light: 0xC9DCE3, dark: 0x22394A)
    static let disabledLabel  = Color(light: 0x2E4452, dark: 0xA8BEC8)
    static let warning        = Color(light: 0x9A4D00, dark: 0xFFB36B) // nur Systemwarnungen, nie Studienstatus

    /// Einzige Farbquelle der Szenen und Piktogramme (Bauplan 3.2).
    ///
    /// Linien auf hellen Flächen (sun, sunHalo hell, paper, cloud, Weiß): `inkOnLight` statt `strokeInk` und
    /// `strokeOnLight` statt `stroke`, damit sie im Dunkelmodus nicht hell auf hell stehen.
    enum Illustration {
        static let lung       = Color(light: 0x9CCBE3, dark: 0x9CCBE3)
        static let path       = Color(light: 0xF7E7B8, dark: 0x5E5435)
        static let pathDash   = Color(light: 0xFFFFFF, dark: 0xCFC3A0)
        static let hillBack   = Color(light: 0xBFE6DC, dark: 0x1E4A45)
        static let hillMid    = Color(light: 0x8FD3C6, dark: 0x25625A)
        static let hillFront  = Color(light: 0x4FB3A6, dark: 0x2F7E73)
        static let treeA      = Color(light: 0x2E8F8A, dark: 0x3FA39C)
        static let treeB      = Color(light: 0x3BA597, dark: 0x5BBFB2)
        static let brown      = Color(light: 0x6B4F3A, dark: 0x8A6A50)
        static let skin       = Color(light: 0xA86B4C, dark: 0xA86B4C)
        static let hairGrey   = Color(light: 0xE3E8EC, dark: 0xE3E8EC)
        static let clothesBlue = Color(light: 0x0A5C86, dark: 0x3D8DBF)
        static let paper      = Color(light: 0xFFFFFF, dark: 0xDCE8ED) // Gesicht des Begleiters, Papier
        static let cloud      = Color(light: 0xFFFFFF, dark: 0xFFFFFF) // Deckkraft dunkel 0,18 über `cloudOpacity`
        static let stroke     = Color(light: 0x0A5C86, dark: 0x7CC4F0) // Linien in Icons auf sky/page/card/tile
        static let strokeInk  = Color(light: 0x102A3A, dark: 0xEAF2F5) // Linien auf sky/page/card/tile/Hügeln
        static let inkOnLight = Color(light: 0x102A3A, dark: 0x102A3A) // Linien/Punkte auf hellen Flächen (Regel 3.2)
        static let strokeOnLight = Color(light: 0x0A5C86, dark: 0x0A5C86) // Icon-Linien auf hellen Flächen
        static let docLine    = Color(light: 0x9DB8C2, dark: 0x5F7F8C)

        /// Deckkraft der Wolken: hell 1, dunkel 0,18 (Bauplan 2.1, `cloud`).
        static func cloudOpacity(_ colorScheme: ColorScheme) -> Double {
            colorScheme == .dark ? 0.18 : 1
        }
    }
}

extension Color {
    /// Dynamische Farbe mit eigenem Wert für „Kontrast erhöhen“ (Bedienungshilfen). Ohne erhöhten Kontrast gelten
    /// `light`/`dark` wie bei `Color(light:dark:)`.
    init(light: UInt32, dark: UInt32, increasedContrastLight: UInt32, increasedContrastDark: UInt32) {
        self.init(uiColor: UIColor { traits in
            let isDark = traits.userInterfaceStyle == .dark
            if traits.accessibilityContrast == .high {
                return UIColor(hex: isDark ? increasedContrastDark : increasedContrastLight)
            }
            return UIColor(hex: isDark ? dark : light)
        })
    }
}
