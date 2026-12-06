//  Typography.swift
//  Studienfinder
//
//  Schriftstile der Richtung „Weg“ (Bauplan 2.2). Nur Text-Styles, damit Dynamic Type bis AX5 immer gilt.
//  Die Schriftart (SF Pro Rounded) setzt `.fontDesign(.rounded)` an der Wurzel; hier stehen nur Größe und Gewicht.
//  Gewichte: Mock 800 → `.bold`, 700 → `.semibold`, 600 → `.medium`. Nie `.heavy`.

import SwiftUI

enum Typo {
    static let display      = Font.title.bold()                 // „Mein Weg“, „Studien entdecken“, Start-H1 (+ .tracking(-0.3))
    static let question     = Font.title2.bold()                // Fragetitel
    static let trialTitle   = Font.title2.bold()                // Studientitel
    static let tileNumber   = Font.title2.bold()                // Zahl in Kachel
    static let answerTitle  = Font.title3.bold()                // Antwortkarte, „2 von 5 Stationen“
    static let button       = Font.headline.bold()              // Primärbutton, Stationstitel, Markenname, CTA
    static let body         = Font.body                         // Fließtext (+ .lineSpacing(2))
    static let cardTitle    = Font.callout.bold()               // Kartentitel, Abschnittstitel, Listenzeile, Leistenknöpfe
    static let link         = Font.callout.weight(.semibold)    // Textlink
    static let secondary    = Font.subheadline                  // Sprechblase, Unterzeilen, Einzeiler, Hinweise
    static let bannerTitle  = Font.subheadline.bold()
    static let meta         = Font.subheadline.weight(.semibold) // „6 Kriterien offen“, Ort, Stationsstatus, Chips
    static let metaCompact  = Font.footnote.weight(.semibold)   // Status und Ort im Kopf der Studie (eine Zeile)
    static let chip         = Font.subheadline.weight(.medium)
    static let badge        = Font.subheadline.bold()           // Zahl-Badge, „Originaltext“
    static let footnote     = Font.footnote                     // Kennungszeile, Banner-Unterzeile
    static let hereChip     = Font.footnote.bold()              // „Sie sind hier“
    static let fictional    = Font.caption.bold()               // FIKTIV (+ .tracking(0.6))
    static let aiTag        = Font.caption.bold()

    /// Laufweite des großen Titels (`display`).
    static let displayTracking: CGFloat = -0.3
    /// Laufweite von „FIKTIV“ (`fictional`).
    static let fictionalTracking: CGFloat = 0.6
    /// Zusätzlicher Zeilenabstand im Fließtext (`body`).
    static let bodyLineSpacing: CGFloat = 2
}
