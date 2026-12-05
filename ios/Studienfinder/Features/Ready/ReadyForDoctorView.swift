//  ReadyForDoctorView.swift
//  Studienfinder
//
//  Zielknoten „Bereit fürs Arztgespräch“ (Bauplan 6.8), gepusht von „Mein Weg“ (`path.goal`). Signatur
//  `ReadyForDoctorView(model:)` eingefroren (13.4); P3 ersetzt den Rumpf durch die Checkliste.
//
//  P0-Platzhalter: Symbol, Titel und Satz (ID `ready.view`), FIKTIV-Leiste bei Beispiel oder DEBUG-Fixture (4.5).

import SwiftUI

struct ReadyForDoctorView: View {
    let model: AppModel

    @ScaledMetric(relativeTo: .title) private var iconSize: CGFloat = 72

    var body: some View {
        ScrollView {
            VStack(spacing: Theme.Spacing.l) {
                StationIcon(.goal, state: .open)
                    .frame(width: min(iconSize, 96), height: min(iconSize, 96))
                Text(Strings.title)
                    .font(Typo.display)
                    .tracking(Typo.displayTracking)
                    .foregroundStyle(Palette.ink)
                    .accessibilityAddTraits(.isHeader)
                Text(Strings.text)
                    .font(Typo.body)
                    .lineSpacing(Typo.bodyLineSpacing)
                    .foregroundStyle(Palette.inkSecondary)
            }
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(Theme.Spacing.l)
            .padding(.top, Theme.Spacing.l)
            .readableContentWidth()
        }
        .background(Palette.page)
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("ready.view")
        .exampleProfileMarker(model.showsFictionalMarker)
    }

    /// Texte des Platzhalters (die endgültigen Texte schreibt P3).
    private enum Strings {
        static let title = "Bereit fürs Arztgespräch"
        static let text = "Eine Checkliste fürs Gespräch. Nichts davon ist Pflicht."
    }
}
