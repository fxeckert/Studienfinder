//  LockedRowButtonStyle.swift
//  Studienfinder
//
//  Knopfstil für gesperrte Listenzeilen (`ListRowLabel(isLocked: true)`, Bauplan 6.7, 6.8; Entscheidung E3), z. B.
//  „Liste teilen oder drucken“ im Beispielmodus. Stand früher als Features/Saved/LockedRowLabel.swift.
//
//  Warum ein eigener Stil: `.buttonStyle(.plain)` blendet einen deaktivierten Knopf zusätzlich ab (rund 50 %
//  Deckkraft). Über `disabledFill` sinkt der Kontrast von `disabledLabel` dann von 7,18:1 (hell) bzw. 6,20:1 (dunkel)
//  auf etwa 2,1–2,4:1, und die Begründung („Mit eigenem Profil verfügbar“) ist kaum noch lesbar. Ein eigener
//  `ButtonStyle` wird von SwiftUI nicht automatisch abgeblendet: `makeBody` gibt nur das Label zurück, die Zeile zeigt
//  ihre gesperrte Form (Fläche `disabledFill`, Text `disabledLabel`, Schloss statt Chevron) selbst.
//  `.disabled(true)` bleibt am Knopf: Er löst nichts aus, und VoiceOver meldet weiter „abgeblendet“.
//
//  Einbau:
//      Button {} label: {
//          ListRowLabel(title: …, subtitle: …, systemImage: …, isLocked: true)
//      }
//      .buttonStyle(.lockedRow)
//      .disabled(true)

import SwiftUI

struct LockedRowButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
    }
}

extension ButtonStyle where Self == LockedRowButtonStyle {
    /// Gesperrte Listenzeile ohne zusätzliches Abblenden (siehe oben).
    static var lockedRow: Self { LockedRowButtonStyle() }
}
