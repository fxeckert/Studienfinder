//  CriteriaListView.swift
//  Studienfinder
//
//  Kriterien einer Studie (Bauplan 6.6): Gruppen in der Reihenfolge nicht erfüllt / offen / erfüllt, jede Zeile mit
//  Ergebnis, Ein-/Ausschluss, Zusammenfassung und Begründung. Aus einer Kachel geöffnet zeigt die Seite nur deren
//  Gruppe und den Textlink „Alle Kriterien“. Ersetzt die bisherigen Kriteriengruppen der Detailansicht. ID
//  `criteria.view`.

import StudienfinderCore
import SwiftUI

struct CriteriaListView: View {
    let model: AppModel
    let nctId: String

    @State private var filter: CriterionTileKind?

    init(model: AppModel, nctId: String, filter: CriterionTileKind?) {
        self.model = model
        self.nctId = nctId
        _filter = State(initialValue: filter)
    }

    var body: some View {
        TrialPage(model: model, nctId: nctId, title: ResultsWording.criteriaTitle, viewID: "criteria.view") { _, match in
            let criteria = match.results.map(CriterionPresentation.init)
            ResultsNote(text: ResultsWording.criteriaSubtitle(criteria.count))
            if criteria.isEmpty {
                EmptyStateView(title: ResultsWording.noCriteria, text: ResultsWording.noCriteriaText) {
                    EmptyScene(.discover)
                }
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("criteria.empty")
            } else {
                if filter != nil {
                    Button(ResultsWording.allCriteria) {
                        filter = nil
                    }
                    .buttonStyle(.textLink)
                    .accessibilityIdentifier("criteria.all")
                }
                ForEach(groups, id: \.self) { met in
                    group(met, criteria: criteria.filter { $0.met == met })
                }
            }
        }
    }

    /// Alle Gruppen in fester Reihenfolge oder nur die gewählte.
    private var groups: [TV] {
        guard let filter else { return CriterionGroup.order }
        return [Self.met(for: filter)]
    }

    @ViewBuilder
    private func group(_ met: TV, criteria: [CriterionPresentation]) -> some View {
        // Ohne Filter erscheinen leere Gruppen nicht; mit Filter sagt die Seite, dass die Gruppe leer ist.
        if !criteria.isEmpty || filter != nil {
            VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                CriterionGroupHeader(met: met, count: criteria.count)
                if criteria.isEmpty {
                    ResultsNote(text: ResultsWording.emptyGroup)
                }
                ForEach(criteria) { criterion in
                    NavigationLink {
                        CriterionDetailView(model: model, nctId: nctId, criterionId: criterion.id)
                    } label: {
                        CriterionRowLabel(criterion: criterion)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("criteria.row.\(criterion.id)")
                }
            }
            .padding(.top, Theme.Spacing.xs)
        }
    }

    static func met(for kind: CriterionTileKind) -> TV {
        switch kind {
        case .open: .unknown
        case .met: .true
        case .notMet: .false
        }
    }
}
