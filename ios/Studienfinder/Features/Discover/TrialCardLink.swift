//  TrialCardLink.swift
//  Studienfinder
//
//  Studienkarte als Link zur Studie mit Merken-Knopf (Bauplan 2.4, 6.2 Nr. 7, 6.7 Nr. 5), gemeinsam für „Entdecken“
//  und die Merkliste. Die Karte liegt in `NavigationLink(value: TrialRoute)` mit `.buttonStyle(.plain)`; der
//  Merken-Knopf liegt oben rechts **über** dem Link und nicht in seinem Label, damit er eine eigene Tippfläche und
//  ein eigenes VoiceOver-Element bleibt (ID `trialCard.save.<NCT>`, Label „{Kennung} merken“ bzw. „{Kennung} von der
//  Merkliste entfernen“, Zustand über `.isSelected`, Haptik „Merken an/aus“ im `RoundIconButton`).
//  IDs: am Link `linkIdentifier` (auf „Entdecken“ `results.row`), am umschließenden Container `containerIdentifier`
//  (`trialCard.<NCT>` bzw. `saved.card.<NCT>`).

import SwiftUI

struct TrialCardLink: View {
    let model: AppModel
    let card: TrialCardModel
    var showsStatusChip = false
    let linkIdentifier: String
    let containerIdentifier: String

    var body: some View {
        let nctId = card.nctId
        NavigationLink(value: TrialRoute(nctId: nctId)) {
            TrialCard(model: card, showsStatusChip: showsStatusChip, save: nil)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(linkIdentifier)
        .overlay(alignment: .topTrailing) {
            TrialCardSaveButton(
                nctId: nctId,
                identifier: card.identifier,
                save: TrialCard.SaveControl(isSaved: model.isSaved(nctId)) {
                    Task { await model.toggleSaved(nctId) }
                }
            )
            .padding(.top, Theme.Spacing.xs)
            .padding(.trailing, Theme.Spacing.xs)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(containerIdentifier)
    }
}
