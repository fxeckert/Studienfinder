//  MeinWegView.swift
//  Studienfinder
//
//  Tab „Mein Weg“ (Bauplan 5.1). Signatur `MeinWegView(model:)` eingefroren (13.4); RootView setzt den
//  `NavigationStack` und das Zahnrad. P2 ersetzt den Rumpf durch den Weg mit fünf Stationen; IDs und Ziele bleiben.
//
//  P0-Platzhalter, damit P1 und P3 ihre UI-Tests ohne P2 bestehen:
//  • hüllt die Profilübersicht `ProfileOverviewView` ein (ID `path.view`)
//  • eigenes Profil: Zeile „Bereit fürs Arztgespräch“ (ID `path.goal`) → `ReadyForDoctorView` und Knopf
//    „Weg starten“ (ID `path.continue`) → `openPath(.resume)`
//  • Beispielprofil: kein Zielknoten, kein Fragenfluss; statt „Weg starten“ `StartOwnProfileButton` in der Leiste
//  • FIKTIV-Leiste bei Beispiel oder DEBUG-Fixture (4.5)
//  Der Seitentitel bleibt bis P2 der der eingehüllten Übersicht („Profil“): Ein äußerer `.navigationTitle` setzt sich
//  gegen den inneren nicht durch, und `ProfileOverviewView` gehört P2.

import SwiftUI

struct MeinWegView: View {
    let model: AppModel

    @State private var isReadyPresented = false

    var body: some View {
        ProfileOverviewView(model: model)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("path.view")
            // Über der FIKTIV-Leiste zeichnet iOS 26 keinen großen Titel (4.5), deshalb dann der kleine.
            .navigationBarTitleDisplayMode(model.showsFictionalMarker ? .inline : .automatic)
            .bottomActionBar {
                VStack(spacing: Theme.Spacing.s10) {
                    if model.isExampleProfile {
                        StartOwnProfileButton(model: model, style: .primaryBar)
                    } else {
                        Button {
                            isReadyPresented = true
                        } label: {
                            ListRowLabel(title: Strings.goalTitle, subtitle: Strings.goalDetail, symbol: .clipboard)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("path.goal")

                        Button(Strings.start) {
                            model.openPath(.resume)
                        }
                        .buttonStyle(.primaryBar)
                        .accessibilityIdentifier("path.continue")
                    }
                }
            }
            .navigationDestination(isPresented: $isReadyPresented) {
                ReadyForDoctorView(model: model)
            }
            .exampleProfileMarker(model.showsFictionalMarker)
    }

    /// Texte des Platzhalters (die endgültigen Texte schreibt P2).
    private enum Strings {
        static let start = "Weg starten"
        static let goalTitle = "Bereit fürs Arztgespräch"
        static let goalDetail = "Checkliste fürs Gespräch"
    }
}
