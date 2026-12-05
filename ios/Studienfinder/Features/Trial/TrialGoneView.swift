//  TrialGoneView.swift
//  Studienfinder
//
//  Gemeinsamer Zustand jeder Studienseite, wenn die Studie oder ihre Auswertung fehlt (Bauplan 6.4, 6.6), z. B. nach
//  einem Katalog-Update oder wenn eine neue Angabe die Studie aus der Auswertung nimmt. ID `trial.gone`.

import SwiftUI

struct TrialGoneView: View {
    var title: String = ResultsWording.trialGoneTitle
    var text: String = ResultsWording.trialGoneText

    var body: some View {
        EmptyStateView(title: title, text: text) {
            EmptyScene(.discover)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("trial.gone")
    }
}
