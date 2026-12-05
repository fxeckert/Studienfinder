//  CenterClarifiesView.swift
//  Studienfinder
//
//  „Klärt das Studienzentrum“ (Bauplan 6.6): offene Kriterien, die die App nicht automatisch abgleichen kann und die
//  keine Frage an die Person haben. Je Zeile Zusammenfassung und Grund (nicht automatisch prüfbar mit deutschem Grund,
//  „Prüfbarer Teil erfüllt …“ oder „Regel noch nicht fachlich geprüft“). Tippen öffnet das Kriterium. Kein Versprechen
//  für Dritte. ID `centerClarifies.view`.

import SwiftUI

struct CenterClarifiesView: View {
    let model: AppModel
    let nctId: String

    var body: some View {
        TrialPage(model: model, nctId: nctId, title: ResultsWording.centerClarifiesTitle,
                  viewID: "centerClarifies.view") { _, match in
            let split = TrialCriteriaSplit(criteria: match.results.map(CriterionPresentation.init))
            ResultsNote(text: ResultsWording.centerClarifiesIntro)
            if split.centerCriteria.isEmpty {
                EmptyStateView(title: ResultsWording.centerClarifiesEmpty, text: nil) {
                    EmptyScene(.discover)
                }
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("centerClarifies.empty")
            } else {
                VStack(spacing: Theme.Spacing.s) {
                    ForEach(split.centerCriteria) { criterion in
                        NavigationLink {
                            CriterionDetailView(model: model, nctId: nctId, criterionId: criterion.id)
                        } label: {
                            CriterionRowLabel(criterion: criterion, showsBadge: false)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("centerClarifies.row.\(criterion.id)")
                    }
                }
            }
        }
    }
}
