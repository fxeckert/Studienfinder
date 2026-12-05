//  TrialPage.swift
//  Studienfinder
//
//  Gemeinsamer Rahmen der Unterseiten einer Studie (Bauplan 6.0, 6.6): Seite `Palette.page`, Seitenrand 16, oben das
//  volle Pflicht-Banner (ID `notice.mandatory`), FIKTIV-Leiste bei Beispiel oder Fixture (4.5), Navigationstitel
//  inline und die View-ID der Seite. Fehlt Studie oder Auswertung, zeigt die Seite `TrialGoneView`.

import StudienfinderCore
import SwiftUI

struct TrialPage<Content: View>: View {
    let model: AppModel
    let nctId: String
    let title: String
    let viewID: String
    private let content: (TrialEntry, TrialMatch) -> Content

    init(model: AppModel, nctId: String, title: String, viewID: String,
         @ViewBuilder content: @escaping (TrialEntry, TrialMatch) -> Content) {
        self.model = model
        self.nctId = nctId
        self.title = title
        self.viewID = viewID
        self.content = content
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.s14) {
                MandatoryNoticeBanner(dataAsOf: model.dataAsOf)
                if let trial = model.trial(for: nctId), let match = model.match(for: nctId) {
                    content(trial, match)
                } else {
                    TrialGoneView()
                }
            }
            .padding(.horizontal, Theme.Spacing.l)
            .padding(.vertical, Theme.Spacing.m)
            .readableContentWidth()
        }
        .accessibilityIdentifier(viewID)
        .background(Palette.page)
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .exampleProfileMarker(model.showsFictionalMarker)
    }
}
