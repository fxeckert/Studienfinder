//  AITag.swift
//  Studienfinder
//
//  Kleines „KI“-Merkmal neben der Kennungszeile (Bauplan 2.4). Für VoiceOver ausgeblendet: „Kurztext von KI erstellt“
//  steht im Label der Karte bzw. der Studie.

import SwiftUI

struct AITag: View {
    init() {}

    var body: some View {
        Text(Wording.Components.aiTag)
            .font(Typo.aiTag)
            .foregroundStyle(Palette.inkSecondary)
            .padding(.horizontal, 5)
            .overlay {
                RoundedRectangle(cornerRadius: Theme.Radius.aiTag)
                    .strokeBorder(Palette.inkSecondary, lineWidth: Theme.Stroke.hairline)
            }
            .accessibilityHidden(true)
    }
}
